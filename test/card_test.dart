import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_flutter/core/card.dart';

void main() {
  final now = DateTime(2026, 12, 4);

  test('card number needs 16 digits, spaces allowed', () {
    expect(cardNumberError('4242 4242 4242 4242'), isNull);
    expect(cardNumberError('4242'), isNotNull);
    expect(cardNumberError('4242 4242 4242 424a'), isNotNull);
  });

  test('expiry is valid through the end of its month', () {
    expect(expiryError('12/26', now: now), isNull);
    expect(expiryError('11/26', now: now), isNotNull);
    expect(expiryError('13/30', now: now), isNotNull);
    expect(expiryError('1230', now: now), isNotNull);
  });

  test('cvv needs 3 digits', () {
    expect(cvvError('123'), isNull);
    expect(cvvError('12'), isNotNull);
  });

  test('brand and last 4', () {
    expect(cardBrand('4242424242424242'), 'Visa');
    expect(cardBrand('5555555555554444'), 'Mastercard');
    expect(cardBrand('6011000000000000'), 'Card');
    expect(cardLast4('4242 4242 4242 1234'), '1234');
  });
}
