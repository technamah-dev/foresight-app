import 'package:foresight/core/services/dialog_service.dart';

/// A [DialogService] that records what was asked and shown, and answers
/// every confirmation with [confirmAnswer].
class FakeDialogService implements DialogService {
  FakeDialogService({this.confirmAnswer = true});

  bool confirmAnswer;
  final List<
    ({
      String titleKey,
      String messageKey,
      String confirmKey,
      String cancelKey,
      bool destructive,
      Map<String, String> messageParams,
    })
  >
  confirms = [];
  final List<String> messages = <String>[];

  @override
  Future<bool> confirm({
    required String titleKey,
    required String messageKey,
    required String confirmKey,
    String cancelKey = 'common.cancel',
    bool destructive = false,
    Map<String, String> messageParams = const <String, String>{},
  }) async {
    confirms.add((
      titleKey: titleKey,
      messageKey: messageKey,
      confirmKey: confirmKey,
      cancelKey: cancelKey,
      destructive: destructive,
      messageParams: messageParams,
    ));
    return confirmAnswer;
  }

  @override
  void showMessage(String messageKey) => messages.add(messageKey);
}
