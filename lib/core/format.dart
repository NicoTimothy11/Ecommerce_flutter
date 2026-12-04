const String currencySymbol = '\$';

String formatMoney(double amount) =>
    '$currencySymbol${amount.toStringAsFixed(2)}';
