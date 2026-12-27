import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shown copy does not say meridian, detox, or immunity', () {
    final banned = RegExp(r'meridian|detox|immunity', caseSensitive: false);
    final single = RegExp(r"'([^'\\]|\\.)*'");
    final doubleQ = RegExp("\"([^\"\\\\]|\\\\.)*\"");
    final id = RegExp(r'^[A-Za-z0-9_./${}-]+$');
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final found = <RegExpMatch>[
          ...single.allMatches(lines[i]),
          ...doubleQ.allMatches(lines[i]),
        ];
        for (final match in found) {
          final raw = match.group(0)!;
          final inner = raw.substring(1, raw.length - 1);
          if (!banned.hasMatch(inner)) continue;
          if (id.hasMatch(inner)) continue;
          hits.add('${entity.path}:${i + 1}:$inner');
        }
      }
    }
    expect(hits, isEmpty);
  });
}
