/// A minimal edit that transforms the text last injected into the TV into the
/// text currently present in the phone's keyboard field.
///
/// Android TV Remote v2 exposes Backspace and text-injection operations rather
/// than a full text-field synchronization API. We therefore preserve the
/// shared prefix, delete the old suffix, and append the new suffix.
class KeyboardTextPatch {
  const KeyboardTextPatch({
    required this.backspaces,
    required this.insertText,
  });

  final int backspaces;
  final String insertText;

  bool get isEmpty => backspaces == 0 && insertText.isEmpty;

  factory KeyboardTextPatch.between(String previous, String next) {
    final previousRunes = previous.runes.toList(growable: false);
    final nextRunes = next.runes.toList(growable: false);

    var commonPrefixLength = 0;
    while (commonPrefixLength < previousRunes.length &&
        commonPrefixLength < nextRunes.length &&
        previousRunes[commonPrefixLength] == nextRunes[commonPrefixLength]) {
      commonPrefixLength++;
    }

    return KeyboardTextPatch(
      backspaces: previousRunes.length - commonPrefixLength,
      insertText: String.fromCharCodes(nextRunes.skip(commonPrefixLength)),
    );
  }
}
