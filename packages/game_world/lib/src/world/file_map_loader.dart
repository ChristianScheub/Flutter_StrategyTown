import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// A [MapBytesLoader] that reads the map files from a folder: for tools, tests and a backend (the app passes `rootBundle`
/// instead). It sits behind its own entry point, `package:game_world/io.dart`, because a `dart:io` import reachable from the
/// main entry breaks the web build.
///
/// The folder is the one the app bundles, `flutter_app/assets/maps` of the repository. It is found, in this order, from the
/// environment variable `GAME_MAP_DIR` and from where the package `game_world` lives (not from the working directory, which
/// a tool may have changed).
final class FileMapLoader {
  FileMapLoader(this.folder);

  /// The loader of the folder of the repository (see the class comment); throws a [StateError] if there is none.
  static Future<FileMapLoader> inRepository() async {
    final env = Platform.environment['GAME_MAP_DIR'];
    if (env != null && env.isNotEmpty) return FileMapLoader(env);
    final uri = await Isolate.resolvePackageUri(Uri.parse('package:game_world/game_world.dart'));
    if (uri == null) throw StateError('The package game_world cannot be found: set GAME_MAP_DIR to the folder of the map files');
    // <repo>/packages/game_world/lib/game_world.dart
    final repo = File.fromUri(uri).parent.parent.parent.parent;
    final folder = '${repo.path}/flutter_app/assets/maps';
    if (!Directory(folder).existsSync()) throw StateError('The map folder $folder does not exist: set GAME_MAP_DIR to the folder of the map files');
    return FileMapLoader(folder);
  }

  final String folder;

  Future<Uint8List> call(String assetKey) async {
    final file = File('$folder/$assetKey');
    if (!await file.exists()) throw StateError('The map file "$assetKey" is not in $folder');
    return file.readAsBytes();
  }
}
