import 'package:foresight/core/services/dialog_service.dart';

/// A [DialogService] that records what was asked and shown, and answers
/// every confirmation with [confirmAnswer].
class FakeDialogService implements DialogService {
  FakeDialogService({this.confirmAnswer = true, this.promptAnswer});

  bool confirmAnswer;

  /// What every prompt answers: the typed text, or null for a cancel.
  String? promptAnswer;
  final List<
    ({
      String titleKey,
      String labelKey,
      String confirmKey,
      String initial,
      int? maxLength,
    })
  >
  prompts = [];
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

  /// What every choice answers: one of the options, or null for a cancel.
  Object? chooseAnswer;
  final List<({String titleKey, List<Object?> options, Object? selected})>
  choices = [];
  final List<String> messages = <String>[];
  final List<({String messageKey, String actionKey, void Function() onAction})>
  actions = [];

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
  Future<String?> prompt({
    required String titleKey,
    required String labelKey,
    required String confirmKey,
    String initial = '',
    int? maxLength,
    String cancelKey = 'common.cancel',
  }) async {
    prompts.add((
      titleKey: titleKey,
      labelKey: labelKey,
      confirmKey: confirmKey,
      initial: initial,
      maxLength: maxLength,
    ));
    return promptAnswer;
  }

  @override
  Future<T?> choose<T>({
    required String titleKey,
    required List<(T, String)> options,
    required T selected,
  }) async {
    choices.add((
      titleKey: titleKey,
      options: <Object?>[for (final (value, _) in options) value],
      selected: selected,
    ));
    return chooseAnswer as T?;
  }

  @override
  void showMessage(String messageKey) => messages.add(messageKey);

  @override
  void showMessageWithAction(
    String messageKey, {
    required String actionKey,
    required void Function() onAction,
  }) => actions.add((
    messageKey: messageKey,
    actionKey: actionKey,
    onAction: onAction,
  ));
}
