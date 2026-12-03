import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

abstract final class AppFormat {
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String rupees(int amount) => _inr.format(amount);

  static String date(BuildContext context, DateTime value) =>
      MaterialLocalizations.of(context).formatMediumDate(value);
}
