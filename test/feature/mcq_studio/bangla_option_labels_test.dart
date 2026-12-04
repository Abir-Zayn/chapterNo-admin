// Tests for Bangla option badges: letter keys from the studio, legacy numeric
// keys from imports, and the position-number fallback beyond six options.
import 'package:chapterno_admin/feature/mcq_studio/utils/bangla_option_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BanglaOptionLabels.forIndex', () {
    test('maps the first six indices to ক খ গ ঘ ঙ চ', () {
      const expected = ['ক', 'খ', 'গ', 'ঘ', 'ঙ', 'চ'];
      for (var i = 0; i < expected.length; i++) {
        expect(BanglaOptionLabels.forIndex(i), expected[i]);
      }
    });

    test('falls back to the 1-based position beyond six options', () {
      expect(BanglaOptionLabels.forIndex(6), '7');
      expect(BanglaOptionLabels.forIndex(9), '10');
    });
  });

  group('BanglaOptionLabels.forKey', () {
    test('maps the letter keys used by the studio', () {
      expect(BanglaOptionLabels.forKey('A'), 'ক');
      expect(BanglaOptionLabels.forKey('d'), 'ঘ');
    });

    test('maps legacy numeric keys from imported questions by index', () {
      expect(BanglaOptionLabels.forKey('1'), 'ক');
      expect(BanglaOptionLabels.forKey('4'), 'ঘ');
    });

    test('returns unknown keys unchanged', () {
      expect(BanglaOptionLabels.forKey('i'), 'i');
      expect(BanglaOptionLabels.forKey('true'), 'true');
    });
  });
}
