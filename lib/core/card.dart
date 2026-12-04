// Format checks only. The card is never charged (see PRD).
String _digits(String s) => s.replaceAll(' ', '');

String? cardNumberError(String input) =>
    RegExp(r'^\d{16}$').hasMatch(_digits(input)) ? null : 'Enter the 16-digit card number';

String? expiryError(String input, {DateTime? now}) {
  final m = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(input.trim());
  if (m == null) return 'Use MM/YY';
  final month = int.parse(m.group(1)!);
  final year = 2000 + int.parse(m.group(2)!);
  if (month < 1 || month > 12) return 'Invalid month';
  // Valid through the last day of the expiry month.
  final firstDayAfter = DateTime(year, month + 1);
  return firstDayAfter.isAfter(now ?? DateTime.now()) ? null : 'Card has expired';
}

String? cvvError(String input) =>
    RegExp(r'^\d{3}$').hasMatch(input.trim()) ? null : 'Enter the 3-digit CVV';

String cardBrand(String number) {
  final d = _digits(number);
  if (d.startsWith('4')) return 'Visa';
  final firstTwo = d.length >= 2 ? int.tryParse(d.substring(0, 2)) : null;
  if (firstTwo != null && firstTwo >= 51 && firstTwo <= 55) return 'Mastercard';
  return 'Card';
}

String cardLast4(String number) {
  final d = _digits(number);
  return d.length >= 4 ? d.substring(d.length - 4) : d;
}
