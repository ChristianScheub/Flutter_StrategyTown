/// The pure Dart packages of the repository (and the app's `lib/`) as the rules see them: their files with the `import`, `export` and `part`
/// directives and the tokens of the code, and their `pubspec.yaml`.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The pure Dart packages: name -> folder, relative to the repository root.
const packages = {
  'game_world': 'packages/game_world',
  'game_core': 'packages/game_core',
  'game_scenarios': 'packages/game_scenarios',
  'game_ai': 'packages/game_ai',
  'backend_service': 'backend_service',
};

/// The `lib/` of the Flutter app. It is no pure package: only the rules about who may import what look at it.
const appLib = 'flutter_app/lib';

/// The folders of a package that hold Dart code.
const codeFolders = ['lib', 'bin', 'test', 'tool', 'hook'];

/// One `import`, `export`, `part` or `part of` directive.
class Directive {
  const Directive(this.uri, [this.alternatives = const []]);

  /// The URI as written.
  final String uri;

  /// The URIs of a conditional import: (condition such as `dart.library.io`, URI).
  final List<(String, String)> alternatives;

  /// The URI and the alternatives.
  Iterable<String> get uris => [uri, for (final (_, u) in alternatives) u];
}

/// One Dart file of a package.
class SourceFile {
  SourceFile._(this.path, this.package, this.directives, this.tokens, this.syntaxErrors, this.mutableStatics);

  factory SourceFile(String path, String package, String source) {
    final result = parseString(content: source, path: null, throwIfDiagnostics: false);
    final directives = [
      for (final d in result.unit.directives)
        if (d is UriBasedDirective)
          Directive(d.uri.stringValue ?? '', [
            if (d is NamespaceDirective)
              for (final c in d.configurations)
                (c.name.tokens.map((t) => t.lexeme).where((l) => l != '.').join('.'), c.uri.stringValue ?? ''),
          ])
        // A part belongs to its library: what that library may not be reached from here either.
        else if (d is PartOfDirective && d.uri != null)
          Directive(d.uri!.stringValue ?? ''),
    ];
    final tokens = <String>[];
    for (Token t = result.unit.beginToken; !t.isEof; t = t.next!) {
      tokens.add(t.lexeme);
    }
    final errors = [for (final e in result.errors) e.message];
    return SourceFile._(path, package, directives, tokens, errors, _mutableStatics(result.unit));
  }

  /// Relative to the repository root, `/` separated.
  final String path;

  /// The variables that live as long as the program and can be assigned again: static fields of a class, mixin, enum
  /// or extension (`Class.field`) and top-level variables (`name`) that are neither `final` nor `const`.
  final List<String> mutableStatics;
  final String package;
  final List<Directive> directives;

  /// The tokens of the code, without comments. A string is one token; the code inside `${...}` is tokens of its own.
  final List<String> tokens;
  final List<String> syntaxErrors;

  /// `lib`, `bin`, `test`, `tool` or `hook`.
  String get area => p.posix.split(p.posix.relative(path, from: packages[package]!)).first;

  /// The path below `lib/src` as a list of its parts (`['rules', 'era_rules.dart']`), empty outside `lib/src`.
  List<String> get underSrc {
    final src = '${packages[package]}/lib/src/';
    return path.startsWith(src) ? path.substring(src.length).split('/') : const [];
  }

  /// Every URI this file names, alternatives included.
  Iterable<String> get uris => [for (final d in directives) ...d.uris];
}

class Repo {
  Repo(this.files, this.pubspecs, this.packageFolders, [this.appFiles = const {}]);

  /// Reads the repository at [root].
  factory Repo.read(String root) {
    final files = <String, SourceFile>{};
    final pubspecs = <String, YamlMap>{};
    for (final MapEntry(key: name, value: folder) in packages.entries) {
      final pubspec = File(p.join(root, folder, 'pubspec.yaml'));
      if (!pubspec.existsSync()) {
        throw StateError('${pubspec.path} not found: run the tests from tool/arch.');
      }
      pubspecs[name] = loadYaml(pubspec.readAsStringSync()) as YamlMap;
      for (final area in codeFolders) {
        final dir = Directory(p.join(root, folder, area));
        if (!dir.existsSync()) continue;
        for (final file in dir.listSync(recursive: true).whereType<File>()) {
          if (!file.path.endsWith('.dart')) continue;
          final path = p.posix.joinAll(p.split(p.relative(file.path, from: root)));
          files[path] = SourceFile(path, name, file.readAsStringSync());
        }
      }
    }
    final packageFolders = {
      for (final dir in Directory(p.join(root, 'packages')).listSync().whereType<Directory>())
        if (File(p.join(dir.path, 'pubspec.yaml')).existsSync()) 'packages/${p.basename(dir.path)}',
    };
    final appFiles = <String, SourceFile>{};
    for (final file in Directory(p.join(root, appLib)).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final path = p.posix.joinAll(p.split(p.relative(file.path, from: root)));
      appFiles[path] = SourceFile(path, 'app', file.readAsStringSync());
    }
    return Repo(files, pubspecs, packageFolders, appFiles);
  }

  /// A repository made of the given sources (path from the root -> content), for the tests of the rules.
  factory Repo.of(Map<String, String> sources) {
    final files = <String, SourceFile>{};
    final pubspecs = <String, YamlMap>{};
    final packageFolders = <String>{};
    final appFiles = <String, SourceFile>{};
    for (final MapEntry(key: path, value: source) in sources.entries) {
      if (path.startsWith('$appLib/')) {
        appFiles[path] = SourceFile(path, 'app', source);
        continue;
      }
      final parts = path.split('/');
      if (parts.length == 3 && parts.first == 'packages' && parts.last == 'pubspec.yaml') {
        packageFolders.add('${parts[0]}/${parts[1]}');
      }
      final known = packages.entries.where((e) => path.startsWith('${e.value}/'));
      if (known.isEmpty) continue;
      if (path.endsWith('pubspec.yaml')) {
        pubspecs[known.first.key] = loadYaml(source) as YamlMap;
      } else {
        files[path] = SourceFile(path, known.first.key, source);
      }
    }
    return Repo(files, pubspecs, packageFolders, appFiles);
  }

  /// Path from the root -> file.
  final Map<String, SourceFile> files;

  /// The files of [appLib].
  final Map<String, SourceFile> appFiles;

  /// Package name -> its `pubspec.yaml`.
  final Map<String, YamlMap> pubspecs;

  /// Every folder under `packages/` with a `pubspec.yaml`, whether the rules know it or not.
  final Set<String> packageFolders;

  /// The files of [package] in one of [areas].
  Iterable<SourceFile> filesOf(String package, [List<String> areas = const ['lib']]) =>
      files.values.where((f) => f.package == package && areas.contains(f.area));

  /// The path from the root of what [uri] in [from] points to, or null for `dart:` and external packages.
  String? resolve(SourceFile from, String uri) {
    if (uri.startsWith('dart:')) return null;
    if (uri.startsWith('package:')) {
      final parts = uri.substring('package:'.length).split('/');
      final folder = packages[parts.first];
      return folder == null ? null : p.posix.join(folder, 'lib', p.posix.joinAll(parts.skip(1)));
    }
    return p.posix.normalize(p.posix.join(p.posix.dirname(from.path), uri));
  }
}

/// The package name of a `package:` URI, or null.
String? packageOf(String uri) => uri.startsWith('package:') ? uri.substring('package:'.length).split('/').first : null;

List<String> _mutableStatics(CompilationUnit unit) {
  final found = <String>[];
  bool open(VariableDeclarationList list) => !list.isFinal && !list.isConst;
  void fields(String owner, Iterable<ClassMember> members) {
    for (final member in members) {
      if (member is FieldDeclaration && member.isStatic && open(member.fields)) {
        found.addAll([for (final v in member.fields.variables) '$owner.${v.name.lexeme}']);
      }
    }
  }

  for (final declaration in unit.declarations) {
    switch (declaration) {
      case TopLevelVariableDeclaration(:final variables) when open(variables):
        found.addAll([for (final v in variables.variables) v.name.lexeme]);
      case ClassDeclaration(:final namePart, :final body):
        if (body case BlockClassBody(:final members)) fields(namePart.typeName.lexeme, members);
      case MixinDeclaration(:final name, :final body):
        fields(name.lexeme, body.members);
      case EnumDeclaration(:final namePart, :final body):
        fields(namePart.typeName.lexeme, body.members);
      case ExtensionDeclaration(:final name, :final body):
        fields(name?.lexeme ?? '', body.members);
      default:
    }
  }
  return found;
}
