// lib/core/shared/utils/integer_text_input_formatter.dart

import 'package:flutter/services.dart';

/// Restricts a text field to digits only, optionally capping the length.
class IntegerInputFormatter extends TextInputFormatter {
  IntegerInputFormatter({this.maxDigits});

  final int? maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!RegExp(r'^\d*$').hasMatch(text)) return oldValue;
    if (maxDigits != null && text.length > maxDigits!) return oldValue;
    return newValue;
  }
}
