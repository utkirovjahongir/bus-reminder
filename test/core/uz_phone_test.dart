import 'package:flutter_test/flutter_test.dart';
import 'package:vaqtida/core/text/uz_phone.dart';

void main() {
  test('keeps the 9 digits after +998', () {
    expect(UzPhone.digits('90 123 45 67'), '901234567');
    expect(UzPhone.digits('+998 (90) 123-45-67'), '901234567');
    expect(UzPhone.digits('998901234567'), '901234567');
    expect(UzPhone.digits('9012345678999'), '901234567');
    expect(UzPhone.digits('99'), '99'); // a 99 operator code is not a prefix
    expect(UzPhone.digits(''), '');
  });

  test('groups as 90 123 45 67, partially too', () {
    expect(UzPhone.format('901234567'), '90 123 45 67');
    expect(UzPhone.format('9012'), '90 12');
    expect(UzPhone.format('90'), '90');
    expect(UzPhone.display('901234567'), '+998 90 123 45 67');
  });

  test('complete means exactly nine digits', () {
    expect(UzPhone.isComplete('901234567'), isTrue);
    expect(UzPhone.isComplete('90123456'), isFalse);
    expect(UzPhone.isComplete('90123456x'), isFalse);
  });

  test('the formatter rewrites as you type, cursor at the end', () {
    final f = UzPhoneInputFormatter();
    final out = f.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '901234'),
    );
    expect(out.text, '90 123 4');
    expect(out.selection.baseOffset, out.text.length);
  });
}
