import 'dart:async';
import 'dart:io';

import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';

/// A sampling profile of one scenario: where the Dart VM spends its time,
/// function by function (self time and with everything below it), and who
/// calls a hot function.
///
/// ```
///   dart run tool/bench/cpuprof.dart <scenario> [--top 40] [--filter text]
///       [--callers name] [--inclusive] [--blame] [--period 500]
/// ```
///
/// `--blame` charges every sample to the nearest function of the game's own
/// code on its stack: what that function costs including the maps, sets and
/// lists it calls into (the library functions are no use to look at on their own).
///
/// It starts the scenario in a child VM with the VM service on, lets the game
/// run to its end (the child waits there), reads the samples and lets it go.
/// The numbers are the JIT's (the VM, not the compiled program), good for
/// finding what is hot, not for timing: time a change with the benchmark.
Future<void> main(List<String> args) async {
  if (args.isEmpty || args.first.startsWith('--')) {
    stderr.writeln('usage: cpuprof.dart <scenario> [--top N] [--filter text] [--callers name] [--inclusive] [--period us]');
    exit(64);
  }
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final scenario = args.first;
  final top = int.parse(opt('top', '40'));
  final filter = opt('filter', '');
  final callersOf = opt('callers', '');
  final period = opt('period', '500');
  final out = '${Directory.systemTemp.path}/cpuprof_$pid.json';

  final proc = await Process.start(Platform.resolvedExecutable, [
    '--enable-vm-service=0',
    '--disable-service-auth-codes',
    '--pause-isolates-on-exit',
    '--profiler',
    '--profile-period=$period',
    'tool/bench/bench.dart',
    'child',
    'timing',
    scenario,
    '--out',
    out,
  ]);
  final uri = Completer<String>();
  void watch(Stream<List<int>> s) => s.transform(const SystemEncoding().decoder).listen((text) {
        final m = RegExp(r'listening on (http://\S+?)/?\s').firstMatch('$text ');
        if (m != null && !uri.isCompleted) uri.complete(m.group(1)!);
      });
  watch(proc.stdout);
  watch(proc.stderr);
  final http = await uri.future.timeout(const Duration(seconds: 60));
  final ws = '${http.replaceFirst('http://', 'ws://')}/ws';
  final service = await vmServiceConnectUri(ws);
  final vm = await service.getVM();
  final isolateId = vm.isolates!.first.id!;

  // The game runs; wait until the program has reached its end.
  while (true) {
    final iso = await service.getIsolate(isolateId);
    if (iso.pauseEvent?.kind == EventKind.kPauseExit) break;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  final samples = await service.getCpuSamples(isolateId, 0, 9007199254740991);
  await service.resume(isolateId);
  await proc.exitCode;
  try {
    File(out).deleteSync();
  } catch (_) {}

  final fns = samples.functions!;
  // Samples taken while the program only waits (at its end, where it is held for
  // this very read-out) have nothing but one native frame: they are not the game's time.
  var idle = 0;
  for (final sm in samples.samples!) {
    final st = sm.stack ?? const <int>[];
    if (st.length <= 1 && (st.isEmpty || '${fns[st.first].function}'.contains('Native') || (fns[st.first].resolvedUrl ?? '').isEmpty)) idle++;
  }
  final total = samples.sampleCount! - idle;
  String label(ProfileFunction f) {
    final fn = f.function;
    if (fn is FuncRef) {
      final owner = fn.owner;
      final o = owner is ClassRef ? '${owner.name}.' : owner is FuncRef ? '${owner.name}/' : '';
      return '$o${fn.name}';
    }
    if (fn is NativeFunction) return '[native] ${fn.name}';
    return '$fn';
  }

  String file(ProfileFunction f) {
    final u = f.resolvedUrl ?? '';
    final i = u.lastIndexOf('/');
    return i >= 0 ? u.substring(i + 1) : u;
  }

  if (callersOf.isNotEmpty) {
    final target = {
      for (var i = 0; i < fns.length; i++)
        if (label(fns[i]).contains(callersOf)) i,
    };
    final callers = <String, int>{};
    var hits = 0;
    for (final s in samples.samples!) {
      final st = s.stack ?? const <int>[];
      for (var d = 0; d < st.length; d++) {
        if (target.contains(st[d])) {
          hits++;
          if (d + 1 < st.length) {
            final c = fns[st[d + 1]];
            callers['${label(c)} (${file(c)})'] = (callers['${label(c)} (${file(c)})'] ?? 0) + 1;
          }
          break;
        }
      }
    }
    print('callers of "$callersOf": $hits of $total samples on the stack');
    for (final e in (callers.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(top)) {
      print('${(e.value / total * 100).toStringAsFixed(1).padLeft(6)} %  ${e.key}');
    }
    return;
  }

  if (args.contains('--blame')) {
    final own = <int, int>{};
    for (final sm in samples.samples!) {
      final st = sm.stack ?? const <int>[];
      for (final i in st) {
        final u = fns[i].resolvedUrl ?? '';
        if (u.startsWith('package:game_core/') || u.contains('/game_core/lib/')) {
          own[i] = (own[i] ?? 0) + 1;
          break;
        }
      }
    }
    final rows = own.entries.where((e) => filter.isEmpty || label(fns[e.key]).contains(filter)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    print('profile of $scenario: $total samples; time of each own function including the library calls below it');
    for (final e in rows.take(top)) {
      print('${(e.value / total * 100).toStringAsFixed(1).padLeft(6)} %  ${label(fns[e.key])}  (${file(fns[e.key])})');
    }
    return;
  }

  final inclusive = args.contains('--inclusive');
  final rows = [
    for (final f in fns)
      if (filter.isEmpty || label(f).contains(filter) || file(f).contains(filter)) f,
  ]..sort((a, b) => (inclusive ? b.inclusiveTicks! - a.inclusiveTicks! : b.exclusiveTicks! - a.exclusiveTicks!));
  print('profile of $scenario: $total samples of work (${samples.sampleCount} taken, $idle idle), ${samples.samplePeriod} us apart (JIT)');
  print('${'self %'.padLeft(7)} ${'total %'.padLeft(8)}  function');
  for (final f in rows.take(top)) {
    print('${(f.exclusiveTicks! / total * 100).toStringAsFixed(1).padLeft(7)} '
        '${(f.inclusiveTicks! / total * 100).toStringAsFixed(1).padLeft(8)}  ${label(f)}  (${file(f)})');
  }
}
