/// Validation for Android TV Remote v2 pairing codes.
///
/// The negotiated HEXADECIMAL encoding uses six characters from 0-9 and A-F.
/// Spaces and hyphens are tolerated when users paste a visually separated code.
class PairingCode {
  PairingCode._();

  static const int length = 6;
  static final RegExp _separators = RegExp(r'[\s:-]');
  static final RegExp _valid = RegExp(r'^[0-9A-F]{6}$');

  static String normalize(String input) =>
      input.toUpperCase().replaceAll(_separators, '');

  static bool isValid(String input) => _valid.hasMatch(normalize(input));
}
