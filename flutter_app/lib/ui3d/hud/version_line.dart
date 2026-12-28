import 'package:flutter/widgets.dart';

import '../../l10n/app_texts.dart';
import '../../services/app_info.dart';

/// "Version 1.0.0 (Build 512)", without the brackets for a build without a number. [key] and [buildKey] name the two
/// texts, for a place that words it differently.
String versionLine(BuildContext context, {String key = 'about:version', String buildKey = 'about:versionBuild'}) {
  final build = buildNumber;
  return build == null
      ? context.t(key, args: {'version': appVersion})
      : context.t(buildKey, args: {'version': appVersion, 'build': build});
}
