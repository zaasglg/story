import 'package:flutter/services.dart';

/// Shared +7 numbering plan. Country selection is presentation-only.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  static String normalized(String value) =>
      '+${value.replaceAll(RegExp(r'[^0-9]'), '')}';

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final hasPrefix =
        newValue.text.trimLeft().startsWith('+') ||
        (digits.length == 11 &&
            (digits.startsWith('7') || digits.startsWith('8'))) ||
        digits == '7';
    if (hasPrefix) {
      if (digits.isNotEmpty &&
          !digits.startsWith('7') &&
          !digits.startsWith('8')) {
        return oldValue;
      }
      digits = digits.isEmpty ? '' : digits.substring(1);
    }
    if (digits.length > 10) return oldValue;
    final selection = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );
    var digitsBeforeCursor =
        newValue.text
            .substring(0, selection)
            .replaceAll(RegExp(r'[^0-9]'), '')
            .length -
        (hasPrefix ? 1 : 0);
    // Backspace over a separator deletes the preceding digit, not just the mask.
    if (newValue.text.length < oldValue.text.length &&
        oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        normalized(newValue.text) == normalized(oldValue.text) &&
        digitsBeforeCursor > 0) {
      final index = (digitsBeforeCursor - 1).clamp(0, digits.length - 1);
      digits = digits.replaceRange(index, index + 1, '');
      digitsBeforeCursor--;
    }
    final buffer = StringBuffer('+7');
    for (var i = 0; i < digits.length; i++) {
      if (i == 0) buffer.write(' (');
      if (i == 3) buffer.write(') ');
      if (i == 6 || i == 8) buffer.write('-');
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    var cursor = 2;
    var count = 0;
    for (var i = 2; i < text.length; i++) {
      if (RegExp(r'[0-9]').hasMatch(text[i])) {
        count++;
        if (count <= digitsBeforeCursor) cursor = i + 1;
      }
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
