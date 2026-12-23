import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_aura/utils/input_validators.dart';

void main() {
  test('name accepts letters and spaces but rejects digits and punctuation', () {
    expect(InputValidators.name('Ayesha Khan'), isNull);
    expect(InputValidators.name('Sara Ali 2'), isNotNull);
    expect(InputValidators.name("Sara O'Neil"), isNotNull);
  });

  test('email requires a recognized address and domain format', () {
    expect(InputValidators.email('person@example.com'), isNull);
    expect(InputValidators.email('person@localhost'), isNotNull);
    expect(InputValidators.email('person @example.com'), isNotNull);
    expect(InputValidators.email('person@example..com'), isNotNull);
  });

  test('new password requires only the Supabase minimum length', () {
    expect(InputValidators.password('Password123!'), isNull);
    expect(InputValidators.password('simple1'), isNull);
    expect(InputValidators.password('Pw!'), contains('6 characters'));
  });
}
