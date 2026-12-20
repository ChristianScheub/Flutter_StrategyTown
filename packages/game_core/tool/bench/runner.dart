import 'dart:convert';
import 'dart:io';

/// Every measured game runs in a process of its own: the JIT's warm-up, the
/// heap and the caches of one scenario must not leak into the next one.
class Target {
  final String label;

  /// The program and its leading arguments (`dart script.dart`, or a compiled exe).
  final List<String> command;

  /// Where it runs (the package folder: the saves are looked for from there).
  final String? cwd;

  const Target(this.label, this.command, {this.cwd});

  /// `jit` when the target is run through the Dart VM, `aot` for a compiled exe.
  String get mode => command.length > 1 ? 'jit' : 'aot';
}

/// This very program, however it was started.
Target selfTarget() {
  final script = Platform.script.toFilePath();
  final isScript = script.endsWith('.dart') || script.endsWith('.dill');
  return Target('this', [
    Platform.resolvedExecutable,
    if (isScript) ...Platform.executableArguments,
    if (isScript) script,
  ]);
}

/// `label=path` or `label=path@cwd`; `path` is a compiled exe or a `.dart` file.
Target parseTarget(String text) {
  final eq = text.indexOf('=');
  if (eq < 0) throw FormatException('--exe wants label=path[@cwd], got "$text"');
  final label = text.substring(0, eq);
  var rest = text.substring(eq + 1);
  String? cwd;
  final at = rest.lastIndexOf('@');
  if (at >= 0) {
    cwd = rest.substring(at + 1);
    rest = rest.substring(0, at);
  }
  final isScript = rest.endsWith('.dart') || rest.endsWith('.dill');
  return Target(label, isScript ? [Platform.resolvedExecutable, rest] : [rest], cwd: cwd);
}

final Directory _tmp = Directory.systemTemp.createTempSync('game_bench_');
var _counter = 0;

void cleanUp() {
  try {
    _tmp.deleteSync(recursive: true);
  } catch (_) {}
}

/// Runs `child <mode> <name>` in [target] and returns the JSON it wrote.
Future<Map<String, dynamic>> runChild(Target target, String mode, String name) async {
  final out = '${_tmp.path}/r${_counter++}.json';
  final r = await Process.run(
    target.command.first,
    [...target.command.skip(1), 'child', mode, name, '--out', out],
    workingDirectory: target.cwd,
  );
  if (r.exitCode != 0 || !File(out).existsSync()) {
    throw StateError('child "$mode $name" on ${target.label} failed (exit ${r.exitCode})\n'
        '${(r.stderr as String).trim()}\n${_tail(r.stdout as String)}');
  }
  return jsonDecode(File(out).readAsStringSync()) as Map<String, dynamic>;
}

String _tail(String s) {
  final lines = s.trim().split('\n');
  return lines.skip(lines.length > 8 ? lines.length - 8 : 0).join('\n');
}

/// The processor's name (Linux and macOS), so a result says what it was made on.
String cpuModel() {
  try {
    if (Platform.isLinux) {
      final m = RegExp(r'model name\s*:\s*(.+)').firstMatch(File('/proc/cpuinfo').readAsStringSync());
      return m?.group(1)?.trim() ?? '';
    }
    if (Platform.isMacOS) {
      final r = Process.runSync('sysctl', ['-n', 'machdep.cpu.brand_string']);
      return r.exitCode == 0 ? (r.stdout as String).trim() : '';
    }
  } catch (_) {}
  return '';
}

/// What the result files say about where they were made.
Map<String, dynamic> machineMeta(Target t, {required String suite, required int reps}) {
  String git(List<String> a) {
    try {
      final r = Process.runSync('git', a, workingDirectory: t.cwd);
      return r.exitCode == 0 ? (r.stdout as String).trim() : '';
    } catch (_) {
      return '';
    }
  }

  return {
    'suite': suite,
    'reps': reps,
    'mode': t.mode,
    'dart': Platform.version.split(' ').first,
    'os': Platform.operatingSystem,
    'cpus': Platform.numberOfProcessors,
    'cpu': cpuModel(),
    'commit': git(['rev-parse', '--short', 'HEAD']),
    'dirty': git(['status', '--porcelain', '--', '.']).isNotEmpty,
    'time': DateTime.now().toUtc().toIso8601String(),
  };
}
