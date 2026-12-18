import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foresight/app/theme/semantic_colors.dart';
import 'package:get/get.dart';

/// Dialogs and short messages for view models, which have no BuildContext.
/// Every text is a translation key.
abstract interface class DialogService {
  /// Asks a yes-or-no question. True only when the user confirms; closing the
  /// dialog any other way is a no. [messageParams] fill the message's `@`
  /// placeholders.
  Future<bool> confirm({
    required String titleKey,
    required String messageKey,
    required String confirmKey,
    String cancelKey = 'common.cancel',
    bool destructive = false,
    Map<String, String> messageParams = const <String, String>{},
  });

  /// Asks for one line of text, starting from [initial]. The text as typed
  /// when the user confirms; null when the dialog is closed any other way.
  Future<String?> prompt({
    required String titleKey,
    required String labelKey,
    required String confirmKey,
    String initial = '',
    int? maxLength,
    String cancelKey = 'common.cancel',
  });

  /// Asks for one of [options] (value and translation key), as radio
  /// buttons with [selected] marked. The value picked; null when the dialog
  /// is closed without picking.
  Future<T?> choose<T>({
    required String titleKey,
    required List<(T, String)> options,
    required T selected,
  });

  /// A short message at the bottom of the screen.
  void showMessage(String messageKey);

  /// A short message with one action, such as View.
  void showMessageWithAction(
    String messageKey, {
    required String actionKey,
    required VoidCallback onAction,
  });
}

final class GetDialogService implements DialogService {
  const GetDialogService();

  static const messageDuration = Duration(seconds: 4);

  @override
  Future<bool> confirm({
    required String titleKey,
    required String messageKey,
    required String confirmKey,
    String cancelKey = 'common.cancel',
    bool destructive = false,
    Map<String, String> messageParams = const <String, String>{},
  }) async {
    final confirmed = await Get.dialog<bool>(
      Builder(
        builder: (context) => AlertDialog(
          title: Text(titleKey.tr),
          content: Text(messageKey.trParams(messageParams)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(cancelKey.tr),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: destructive
                  ? TextButton.styleFrom(
                      foregroundColor: SemanticColors.of(context).warning,
                    )
                  : null,
              child: Text(confirmKey.tr),
            ),
          ],
        ),
      ),
    );
    return confirmed ?? false;
  }

  @override
  Future<String?> prompt({
    required String titleKey,
    required String labelKey,
    required String confirmKey,
    String initial = '',
    int? maxLength,
    String cancelKey = 'common.cancel',
  }) => Get.dialog<String>(
    _PromptDialog(
      titleKey: titleKey,
      labelKey: labelKey,
      confirmKey: confirmKey,
      cancelKey: cancelKey,
      initial: initial,
      maxLength: maxLength,
    ),
  );

  @override
  Future<T?> choose<T>({
    required String titleKey,
    required List<(T, String)> options,
    required T selected,
  }) => Get.dialog<T>(
    Builder(
      builder: (context) => SimpleDialog(
        title: Text(titleKey.tr),
        children: <Widget>[
          RadioGroup<T>(
            groupValue: selected,
            // Picking closes the dialog with the choice.
            onChanged: (value) => Navigator.of(context).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final (value, labelKey) in options)
                  RadioListTile<T>(value: value, title: Text(labelKey.tr)),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  void showMessageWithAction(
    String messageKey, {
    required String actionKey,
    required VoidCallback onAction,
  }) {
    Get.showSnackbar(
      GetSnackBar(
        message: messageKey.tr,
        duration: messageDuration,
        mainButton: TextButton(
          onPressed: () {
            unawaited(Get.closeCurrentSnackbar());
            onAction();
          },
          child: Text(actionKey.tr),
        ),
      ),
    );
  }

  @override
  void showMessage(String messageKey) {
    Get.showSnackbar(
      GetSnackBar(message: messageKey.tr, duration: messageDuration),
    );
  }
}

/// Owns its text controller, so the text survives rebuilds and is disposed
/// with the dialog.
class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.titleKey,
    required this.labelKey,
    required this.confirmKey,
    required this.cancelKey,
    required this.initial,
    required this.maxLength,
  });

  final String titleKey;
  final String labelKey;
  final String confirmKey;
  final String cancelKey;
  final String initial;
  final int? maxLength;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _confirm() => Navigator.of(context).pop(_text.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.titleKey.tr),
    content: TextField(
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      controller: _text,
      autofocus: true,
      maxLength: widget.maxLength,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _confirm(),
      decoration: InputDecoration(labelText: widget.labelKey.tr),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.cancelKey.tr),
      ),
      TextButton(onPressed: _confirm, child: Text(widget.confirmKey.tr)),
    ],
  );
}
