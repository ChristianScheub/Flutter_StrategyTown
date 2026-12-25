// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import 'start_backdrop.dart';

/// What the screens of the campaign share. Their own texts are all in the section `campaignScreens`.

/// The smallest size of anything one taps here.
const double campaignTarget = 48;

/// From this text scale on a screen has less room: the road is a straight line, bars are stacked.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) >= 1.35;

/// A route to a screen of the campaign; with reduced motion it appears without gliding in.
Route<T> campaignRoute<T>(BuildContext context, WidgetBuilder builder) => MediaQuery.disableAnimationsOf(context)
    ? PageRouteBuilder<T>(
        pageBuilder: (context, _, _) => builder(context), transitionDuration: Duration.zero, reverseTransitionDuration: Duration.zero)
    : MaterialPageRoute<T>(builder: builder);

/// How far a chapter is: by the stars of its missions.
enum ChapterState {
  open(Icons.radio_button_unchecked, 'campaignScreens:open'),
  inProgress(Icons.play_arrow, 'campaignScreens:inProgress'),
  done(Icons.check_circle, 'campaignScreens:done');

  const ChapterState(this.icon, this.textKey);
  final IconData icon;
  final String textKey;

  static ChapterState of(Chapter chapter, Map<String, int> stars) {
    final won = chapter.missions.where((m) => (stars[m.id] ?? 0) > 0).length;
    return won == 0 ? open : (won == chapter.missions.length ? done : inProgress);
  }
}

int starsWon(Chapter chapter, Map<String, int> stars) => chapter.missions.fold(0, (a, m) => a + (stars[m.id] ?? 0));

/// A sign and its word in one line of text, so that they wrap together. The text scales the sign with it.
InlineSpan signAndWord(IconData icon, String word, {bool signLast = false, Color color = HudStyle.muted, double size = 14}) {
  final sign = WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: EdgeInsets.only(left: signLast ? 4 : 0, right: signLast ? 0 : 4),
        child: Icon(icon, size: size, color: color),
      ));
  final text = TextSpan(text: word);
  return TextSpan(children: signLast ? [text, sign] : [sign, text]);
}

final ButtonStyle campaignButton = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(campaignTarget, campaignTarget)),
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
);

/// A screen of the campaign: the backdrop, Back and the title above [body].
class CampaignScaffold extends StatelessWidget {
  final String title;
  final Widget body;

  const CampaignScaffold({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final low = size.height < 480;
    // With large text on an upright phone the title has a line of its own, else it has no room beside Back.
    final stacked = largeText(context) && size.width < size.height;
    final back = OutlinedButton(
        key: const ValueKey('back'),
        style: campaignButton,
        // (through maybePop, so that the screen may first go one step back itself)
        onPressed: () => Navigator.maybePop(context),
        child: Text(context.t('common:back')));
    final heading = Semantics(
      header: true,
      child: Text(title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
          style: const TextStyle(color: HudStyle.text, fontSize: 22, height: 1.15, fontWeight: FontWeight.w600)),
    );
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF101826),
        body: Stack(children: [
          const Positioned.fill(child: StartBackdrop()),
          Positioned.fill(child: Container(color: const Color(0xD9080C13))),
          SafeArea(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12, low ? 6 : 12, 12, low ? 4 : 8),
                child: stacked
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [back, const SizedBox(height: 4), heading])
                    : Row(children: [back, const SizedBox(width: 12), Expanded(child: heading)]),
              ),
              Expanded(child: body),
            ]),
          ),
        ]),
      ),
    );
  }
}
