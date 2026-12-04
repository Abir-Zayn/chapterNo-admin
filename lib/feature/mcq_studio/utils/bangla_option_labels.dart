// Bangla option badges (ক, খ, গ, ঘ, ঙ, চ) mapped from letter keys ('A'..'F'),
// legacy numeric keys ('1'..'6'), or plain option list indices.
abstract final class BanglaOptionLabels {
  static const List<String> _labels = ['ক', 'খ', 'গ', 'ঘ', 'ঙ', 'চ'];

  /// Badge for the option at [index] (0-based). Falls back to the 1-based
  /// position number beyond the six Bangla labels.
  static String forIndex(int index) =>
      index >= 0 && index < _labels.length ? _labels[index] : '${index + 1}';

  /// Badge for an option [key]: 'A' -> ক, 'B' -> খ, '1' -> ক, '2' -> খ.
  /// Only 'A'..'F' and positive integers are option keys; anything else
  /// (e.g. statement numerals like 'i') is returned unchanged.
  static String forKey(String key) {
    final trimmed = key.trim().toUpperCase();
    final numeric = int.tryParse(trimmed);
    if (numeric != null && numeric >= 1) return forIndex(numeric - 1);
    if (trimmed.length == 1) {
      final index = trimmed.codeUnitAt(0) - 65;
      if (index >= 0 && index < _labels.length) return forIndex(index);
    }
    return key;
  }
}
