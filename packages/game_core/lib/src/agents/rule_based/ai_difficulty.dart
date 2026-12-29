import '../../models/ai/ai_difficulty.dart';
import '../../models/ai/ai_setting.dart';
import 'ai_levels.dart';
import 'ai_profile.dart';

export '../../models/ai/ai_difficulty.dart';

/// The dials behind the level names.
extension AiDials on AiDifficulty {
  /// The settings of the rule AI for this level (only meaningful when [available]).
  AiProfile get profile => switch (this) {
        AiDifficulty.veryEasy => AiLevels.veryEasy,
        AiDifficulty.easy => AiLevels.easy,
        AiDifficulty.medium => AiLevels.medium,
        AiDifficulty.hardRules => AiLevels.hard,
        AiDifficulty.mediumEnhanced => AiLevels.veryHard,
        AiDifficulty.hard => AiLevels.adaptive,
        AiDifficulty.mediumNext => AiLevels.hardNext,
        AiDifficulty.veryHard => AiLevels.hard,
      };
}

extension AiProfileLevel on AiProfile {
  /// The level whose dials match these (used to show the current one); Easy for dials that are no level.
  AiDifficulty get level {
    for (final d in AiDifficulty.values) {
      if (d != AiDifficulty.veryHard && d.profile.sameDials(this)) return d;
    }
    return AiDifficulty.easy;
  }

  /// The names that stand for these dials. Hand-made dials are not kept in it.
  AiSetting get setting => AiSetting(level, style: fixedDoctrine);
}

extension AiSettingDials on AiSetting {
  /// The dials of the level, with the fixed play style when there is one.
  AiProfile get profile => style == null ? level.profile : level.profile.copyWith(fixedDoctrine: style);
}
