import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// UTF-8 text that was opened as Windows-1252 and saved again: a UTF-8 lead byte
/// (U+00C2..U+00F4) followed by what Windows-1252 shows for a continuation byte.
/// Written with escapes so this file never contains the damage it looks for.
final _damaged = RegExp('[\u00C2-\u00F4]'
    '[\u0080-\u00BF\u0152\u0153\u0160\u0161\u0178\u017D\u017E\u0192\u02C6\u02DC'
    '\u2013\u2014\u2018-\u201A\u201C-\u201E\u2020-\u2022\u2026\u2030\u2039\u203A\u20AC\u2122]'
    '|\uFFFD');

/// Repeats the mistake: UTF-8 bytes shown one character per byte.
String _misread(String s) => latin1.decode(utf8.encode(s));

void main() {
  test('UT-ENC-01 the pattern finds damaged text and leaves good text alone', () {
    expect(_damaged.hasMatch('\u00E2\u201A\u00B9 '), isTrue); // rupee sign, as seen in the rent field
    for (final s in ['\u20B9', '\u00B7', '\u2019', '\u0CA8', '\u{1F600}']) {
      expect(_damaged.hasMatch(_misread(s)), isTrue);
      expect(_damaged.hasMatch(s), isFalse);
    }
  });

  test('UT-ENC-02 no Dart file under lib has damaged characters', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = const LineSplitter().convert(utf8.decode(f.readAsBytesSync(), allowMalformed: true));
      for (var i = 0; i < lines.length; i++) {
        if (_damaged.hasMatch(lines[i])) bad.add('${f.path}:${i + 1} ${lines[i].trim()}');
      }
    }
    expect(bad, isEmpty);
  });
}
