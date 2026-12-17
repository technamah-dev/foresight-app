import 'package:flutter/material.dart';
import 'package:foresight/app/theme/app_colors.dart';

/// Semantic colour pairs that have no Material [ColorScheme] role.
///
/// Each pair is a foreground colour and the container it sits on. Read it
/// with `SemanticColors.of(context)`. Yes and No must never be told apart by
/// colour alone: always pair them with a label.
@immutable
class SemanticColors extends ThemeExtension<SemanticColors> {
  const SemanticColors({
    required this.yes,
    required this.yesContainer,
    required this.no,
    required this.noContainer,
    required this.pro,
    required this.proContainer,
    required this.proContainerSubtle,
    required this.warning,
    required this.warningContainer,
  });

  static const SemanticColors light = SemanticColors(
    yes: AppColors.yes,
    yesContainer: AppColors.yesContainer,
    no: AppColors.no,
    noContainer: AppColors.noContainer,
    pro: AppColors.pro,
    proContainer: AppColors.proContainer,
    proContainerSubtle: AppColors.proContainerSubtle,
    warning: AppColors.warning,
    warningContainer: AppColors.warningContainer,
  );

  /// The approved dark partners (Sprint 22 spec D0).
  static const SemanticColors dark = SemanticColors(
    yes: AppDarkColors.yes,
    yesContainer: AppDarkColors.yesContainer,
    no: AppDarkColors.no,
    noContainer: AppDarkColors.noContainer,
    pro: AppDarkColors.pro,
    proContainer: AppDarkColors.proContainer,
    proContainerSubtle: AppDarkColors.proContainerSubtle,
    warning: AppDarkColors.warning,
    warningContainer: AppDarkColors.warningContainer,
  );

  final Color yes;
  final Color yesContainer;
  final Color no;
  final Color noContainer;
  final Color pro;
  final Color proContainer;

  /// The lighter Pro background (`#F6F2FF`) used for large Pro panels.
  final Color proContainerSubtle;
  final Color warning;
  final Color warningContainer;

  /// Throws if the extension is not registered on the ambient theme: that is
  /// a programming error, not a runtime condition.
  static SemanticColors of(BuildContext context) =>
      Theme.of(context).extension<SemanticColors>()!;

  @override
  SemanticColors copyWith({
    Color? yes,
    Color? yesContainer,
    Color? no,
    Color? noContainer,
    Color? pro,
    Color? proContainer,
    Color? proContainerSubtle,
    Color? warning,
    Color? warningContainer,
  }) {
    return SemanticColors(
      yes: yes ?? this.yes,
      yesContainer: yesContainer ?? this.yesContainer,
      no: no ?? this.no,
      noContainer: noContainer ?? this.noContainer,
      pro: pro ?? this.pro,
      proContainer: proContainer ?? this.proContainer,
      proContainerSubtle: proContainerSubtle ?? this.proContainerSubtle,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
    );
  }

  @override
  SemanticColors lerp(SemanticColors? other, double t) {
    if (other == null) {
      return this;
    }
    return SemanticColors(
      yes: Color.lerp(yes, other.yes, t)!,
      yesContainer: Color.lerp(yesContainer, other.yesContainer, t)!,
      no: Color.lerp(no, other.no, t)!,
      noContainer: Color.lerp(noContainer, other.noContainer, t)!,
      pro: Color.lerp(pro, other.pro, t)!,
      proContainer: Color.lerp(proContainer, other.proContainer, t)!,
      proContainerSubtle: Color.lerp(
        proContainerSubtle,
        other.proContainerSubtle,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is SemanticColors &&
        other.yes == yes &&
        other.yesContainer == yesContainer &&
        other.no == no &&
        other.noContainer == noContainer &&
        other.pro == pro &&
        other.proContainer == proContainer &&
        other.proContainerSubtle == proContainerSubtle &&
        other.warning == warning &&
        other.warningContainer == warningContainer;
  }

  @override
  int get hashCode => Object.hash(
    yes,
    yesContainer,
    no,
    noContainer,
    pro,
    proContainer,
    proContainerSubtle,
    warning,
    warningContainer,
  );
}
