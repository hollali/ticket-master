import 'package:intl/intl.dart';

// Ghana uses the cedi (GH₵) with comma thousands and dot decimals, which
// matches en_US grouping. We pin the locale so output is deterministic.
final NumberFormat _money = NumberFormat.currency(
  locale: 'en_US',
  symbol: 'GH₵ ',
  decimalDigits: 2,
);

/// Formats an amount in Ghana cedis, e.g. `GH₵ 1,250.00`.
String formatMoney(num amount) => _money.format(amount);

final DateFormat _monthYear = DateFormat('MMM y');

/// Formats a date as `Mar 2026`.
String formatMonthYear(DateTime d) => _monthYear.format(d);
