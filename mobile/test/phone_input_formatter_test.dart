import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m1917/features/auth/presentation/phone_input_formatter.dart';

void main() {
  const formatter = PhoneInputFormatter();
  TextEditingValue value(String text, [int? cursor]) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: cursor ?? text.length),
  );

  test('formats national, international and domestic pasted numbers', () {
    for (final input in [
      '7071234567',
      '+77071234567',
      '87071234567',
      '+7 (707) 123-45-67',
    ]) {
      final result = formatter.formatEditUpdate(value('+7'), value(input));
      expect(result.text, '+7 (707) 123-45-67');
      expect(result.selection.extentOffset, result.text.length);
      expect(PhoneInputFormatter.normalized(result.text), '+77071234567');
    }
    expect(
      formatter.formatEditUpdate(value('+7'), value('+79991234567')).text,
      '+7 (999) 123-45-67',
    );
  });

  test('keeps the prefix on clear and rejects extra digits', () {
    expect(formatter.formatEditUpdate(value('+7 (707)'), value('')).text, '+7');
    final full = value('+7 (707) 123-45-67');
    expect(formatter.formatEditUpdate(full, value('${full.text}8')), full);
    expect(formatter.formatEditUpdate(full, value('+447911123456')), full);
  });

  test('backspace across separator removes a digit and restores caret', () {
    final result = formatter.formatEditUpdate(
      value('+7 (707) 123-45-67', 13),
      value('+7 (707) 12345-67', 12),
    );
    expect(result.text, '+7 (707) 124-56-7');
    expect(result.selection.extentOffset, 11);
  });

  test('middle insertion preserves caret instead of jumping to end', () {
    final result = formatter.formatEditUpdate(
      value('+7 (707) 123-45-6', 10),
      value('+7 (707) 1923-45-6', 11),
    );
    expect(result.text, '+7 (707) 192-34-56');
    expect(result.selection.extentOffset, 11);
  });
}
