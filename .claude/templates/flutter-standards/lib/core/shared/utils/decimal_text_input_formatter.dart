// lib/core/shared/utils/decimal_text_input_formatter.dart

import 'package:flutter/services.dart';

/// Restricts a text field to a decimal number, optionally capping the total
/// number of digits (separators excluded). Accepts `.` or `,` as separator.
class DecimalInputFormatter extends TextInputFormatter {
  DecimalInputFormatter({this.maxDigits});

  final int? maxDigits;

  static final RegExp _decimalRegex = RegExp(r'^\d*[.,]?\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!_decimalRegex.hasMatch(text)) return oldValue;
    if (maxDigits != null) {
      final digitCount = text.replaceAll(RegExp(r'[.,]'), '').length;
      if (digitCount > maxDigits!) return oldValue;
    }
    return newValue;
  }
}
