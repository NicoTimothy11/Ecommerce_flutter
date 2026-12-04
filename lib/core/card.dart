String? cardNumberError(String input) {
  final digits = input.replaceAll(' ', '');
  if (!RegExp(r'^\d{16}$').hasMatch(digits)) {
    return 'Enter a 16-digit card number';
  }
  return null;
}

String? expiryError(String input, {DateTime? now}) {
  final match = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(input);
  if (match == null) return 'Use MM/YY';
  final month = int.parse(match.group(1)!);
  if (month < 1 || month > 12) return 'Invalid month';
  final expiryStart = DateTime(2000 + int.parse(match.group(2)!), month + 1);
  if (!expiryStart.isAfter(now ?? DateTime.now())) return 'Card expired';
  return null;
}

String? cvvError(String input) {
  if (!RegExp(r'^\d{3}$').hasMatch(input)) return 'Enter 3 digits';
  return null;
}

String cardBrand(String number) {
  final digits = number.replaceAll(' ', '');
  if (digits.startsWith('4')) return 'Visa';
  final firstTwo = digits.length >= 2
      ? int.tryParse(digits.substring(0, 2))
      : null;
  if (firstTwo != null && firstTwo >= 51 && firstTwo <= 55) return 'Mastercard';
  return 'Card';
}

String cardLast4(String number) {
  final digits = number.replaceAll(' ', '');
  return digits.length > 4 ? digits.substring(digits.length - 4) : digits;
}
