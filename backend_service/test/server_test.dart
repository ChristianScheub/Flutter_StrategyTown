/// The server as a program: a game is started over the API and a round is ended, so that a computer player moves. A
/// start-up line that is forgotten in `bin/server.dart` (computer players) shows here and nowhere else.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';

void main() {
  late Process server;
  late Uri api;
  final output = StringBuffer();

  setUp(() async {
    server = await Process.start(Platform.resolvedExecutable, ['run', 'bin/server.dart'], environment: {'PORT': '0'});
    final port = Completer<int>();
    server.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      output.writeln(line);
      final started = RegExp(r'Game Backend Server started at: .*:(\d+)$').firstMatch(line);
      if (started != null && !port.isCompleted) port.complete(int.parse(started[1]!));
    });
    server.stderr.transform(utf8.decoder).listen(output.write);
    unawaited(server.exitCode.then((code) {
      if (!port.isCompleted) port.completeError('the server ended with $code:\n$output');
    }));
    api = Uri.parse('http://127.0.0.1:${await port.future}/api/');
  });

  tearDown(() async {
    server.kill();
    await server.exitCode;
  });

  Future<Map<String, dynamic>> call(String path, {bool post = false}) async {
    final response = await (post ? http.post(api.resolve(path)) : http.get(api.resolve(path)));
    expect(response.statusCode, 200, reason: '$path: ${response.body}\n$output');
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  test('a game is started over the API and a round with a computer player ends', () async {
    await call('start-new-game', post: true);
    await call('players/add-human/Ada', post: true);
    await call('players/add-ai/Bot', post: true);
    await call('give-starting-units', post: true);
    final before = await call('v1/state');
    await call('end-turn', post: true);
    final after = await call('v1/state');
    expect(after.toString(), isNot(before.toString()), reason: output.toString());
    expect(output.toString(), isNot(contains('No computer players installed')));
    expect(output.toString(), matches(RegExp(r'\[AI\] turn \d+ ')), reason: 'no computer player moved');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
