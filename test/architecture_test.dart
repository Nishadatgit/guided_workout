import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Import rules the compiler cannot enforce.
void main() {
  Iterable<(String, String)> importsUnder(
    String root,
    bool Function(String) of,
  ) sync* {
    for (final file in Directory(root).listSync(recursive: true)) {
      final path = file.path.replaceAll(r'\', '/');
      if (file is! File || !path.endsWith('.dart') || !of(path)) continue;
      for (final match in RegExp(
        "^(?:import|export) '([^']+)'",
        multiLine: true,
      ).allMatches(file.readAsStringSync())) {
        yield (path, match[1]!);
      }
    }
  }

  test('domain code is pure Dart', () {
    final imports = importsUnder('lib', (p) => p.contains('/domain/')).toList();
    expect(imports, isNotEmpty);
    for (final (file, target) in imports) {
      expect(target, isNot(startsWith('package:')), reason: file);
      expect(target, isNot(contains('/data/')), reason: file);
      expect(target, isNot(contains('/presentation/')), reason: file);
    }
  });

  test('screens do not reach into storage or audio', () {
    for (final (file, target) in importsUnder(
      'lib',
      (p) => p.contains('/presentation/'),
    )) {
      expect(target, isNot(contains('/data/')), reason: file);
    }
  });
}
