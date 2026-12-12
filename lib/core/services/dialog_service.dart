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

  /// A short message at the bottom of the screen.
  void showMessage(String messageKey);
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
  void showMessage(String messageKey) {
    Get.showSnackbar(
      GetSnackBar(message: messageKey.tr, duration: messageDuration),
    );
  }
}
