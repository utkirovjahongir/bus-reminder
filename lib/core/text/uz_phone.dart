import 'package:flutter/services.dart';

/// Uzbek mobile numbers as the Kirish field takes them: "+998" is fixed and
/// always shown; the user types the 9 digits after it.
abstract final class UzPhone {
  static const prefix = '+998';
  static const length = 9;

  /// The local digits in [input]: everything but digits dropped, and a
  /// leading 998 dropped when a full +998… number was pasted.
  static String digits(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.length > length && d.startsWith('998')) d = d.substring(3);
    return d.length > length ? d.substring(0, length) : d;
  }

  /// "901234567" → "90 123 45 67"; partial input formats as far as it goes.
  static String format(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 5 || i == 7) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static bool isComplete(String digits) =>
      digits.length == length && RegExp(r'^\d+$').hasMatch(digits);

  /// "+998 90 123 45 67", for showing a saved number.
  static String display(String digits) => '$prefix ${format(digits)}';
}

/// Keeps the field to [UzPhone.length] digits, grouped "90 123 45 67", with
/// the cursor at the end.
class UzPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = UzPhone.format(UzPhone.digits(newValue.text));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
