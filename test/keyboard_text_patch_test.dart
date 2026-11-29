import 'package:flutter_test/flutter_test.dart';
import 'package:paduka_rezz_tv_remote/src/keyboard_text_patch.dart';

void main() {
  group('KeyboardTextPatch.between', () {
    test('does nothing when text is unchanged', () {
      final patch = KeyboardTextPatch.between('hello', 'hello');
      expect(patch.backspaces, 0);
      expect(patch.insertText, isEmpty);
      expect(patch.isEmpty, isTrue);
    });

    test('appends text without deleting the shared prefix', () {
      final patch = KeyboardTextPatch.between('hello', 'hello tv');
      expect(patch.backspaces, 0);
      expect(patch.insertText, ' tv');
    });

    test('replaces the suffix when editing in the middle', () {
      final patch = KeyboardTextPatch.between('hello world', 'hello there');
      expect(patch.backspaces, 5);
      expect(patch.insertText, 'there');
    });

    test('counts Unicode code points rather than UTF-16 code units', () {
      final patch = KeyboardTextPatch.between('A😀B', 'A😎C');
      expect(patch.backspaces, 2);
      expect(patch.insertText, '😎C');
    });

    test('deletes all previous text when next text is empty', () {
      final patch = KeyboardTextPatch.between('hapus saya', '');
      expect(patch.backspaces, 10);
      expect(patch.insertText, isEmpty);
    });
  });
}
