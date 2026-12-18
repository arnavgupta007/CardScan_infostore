import 'package:flutter_test/flutter_test.dart';
import 'package:card_scan/features/review/review_validation.dart';

void main() {
  group('ReviewValidation', () {
    test('accepts an empty email and rejects malformed email', () {
      expect(ReviewValidation.validateEmail(''), isNull);
      expect(ReviewValidation.validateEmail('not-an-email'), isNotNull);
    });

    test('accepts a correctly formatted email', () {
      expect(ReviewValidation.validateEmail('person@example.com'), isNull);
    });

    test('phone digit count ignores plus spaces and dashes', () {
      expect(ReviewValidation.validatePhone('+1 234-5678'), isNull);
      expect(ReviewValidation.validatePhone('123-4567'), isNotNull);
    });

    test('masked phone is a warning instead of a validation error', () {
      expect(ReviewValidation.validatePhone('1234-XX-890'), isNull);
      expect(ReviewValidation.phoneWarning('1234-XX-890'), isNotNull);
    });

    test('company can satisfy the required identity field', () {
      expect(ReviewValidation.validateIdentity('', 'Acme Ltd'), isNull);
      expect(ReviewValidation.validateIdentity('', ''), isNotNull);
    });
  });
}
