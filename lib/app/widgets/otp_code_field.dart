import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foresight/core/utils/validators.dart';

/// One field for the six-digit sign-in code: digits only, offered by the
/// keyboard's one-time-code autofill, and [onCompleted] once all six are in.
class OtpCodeField extends StatelessWidget {
  const OtpCodeField({
    required this.controller,
    required this.label,
    required this.onCompleted,
    this.errorText,
    this.enabled = true,
    super.key,
  });

  static const int length = 6;
  static const double _letterSpacing = 12;

  final TextEditingController controller;

  /// Already translated.
  final String label;
  final ValueChanged<String> onCompleted;
  final String? errorText;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineSmall;
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autofillHints: const <String>[AutofillHints.oneTimeCode],
      autocorrect: false,
      enableSuggestions: false,
      enableInteractiveSelection: false,
      enableIMEPersonalizedLearning: false,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(length),
      ],
      textAlign: TextAlign.center,
      style: style?.copyWith(letterSpacing: _letterSpacing),
      decoration: InputDecoration(labelText: label, errorText: errorText),
      onChanged: (value) {
        if (Validators.isOtpCode(value)) onCompleted(value);
      },
    );
  }
}
