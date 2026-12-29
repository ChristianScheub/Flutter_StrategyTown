
import 'dart:convert';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/scripted/scripted_agents.dart' show scriptTrial, scriptPosts;
import 'package:game_scenarios/game_scenarios.dart';
import 'support/blunt.dart';
import 'support/bot.dart';
import 'support/solutions.dart';

int? hp0, hpLast, firstHit;
var seed = 5;
Set<String>? only;
void main(List<String> args) {
  Campaign.install();
  TurnOrchestrator.verbose = false;
  final name = args[0];
  for (final p in name.split('+')) {
    if (p.startsWith('release')) TurnOrchestrator.releaseRound = int.parse(p.substring(7));
    if (p == 'assault') TurnOrchestrator.keepAssault = true;
    if (p.startsWith('style_')) TurnOrchestrator.releaseProfile = TurnOrchestrator.releaseProfile.copyWith(fixedDoctrine: p.substring(6));
    if (p.startsWith('level_')) TurnOrchestrator.releaseProfile = AiDifficulty.byName(p.substring(6))!.profile;
    if (p.startsWith('low') && p != 'low') AiView.trialLow = int.parse(p.substring(3));
    if (p == 'home') AiView.trialHome = true;
    if (p == 'guardstays') TurnOrchestrator.guardStays = true;
    if (p == 'leash') scriptTrial.add('leash');
    if (p.startsWith('seed')) seed = int.parse(p.substring(4));
    if (p == 'finales') only = const {'alexander_10', 'hannibal_10', 'caesar_10', 'genghis_10', 'frederick_10', 'napoleon_10', 'foch_10', 'ike_10'};
    if (p == 'assaultwaits') TurnOrchestrator.assaultWaits = true;
    if (p == 'closer') TurnOrchestrator.nearCloser = true;
    if (p == 'focus' || p == 'engage') scriptTrial.add(p);
    if (p == 'noearly') AiView.trialNoEarly = true;
    if (p == 'weigh') AiView.trialWeigh = true;
    if (p.startsWith('grace')) TurnOrchestrator.graceRound = int.parse(p.substring(5));
    if (p == 'field') AiView.trialField = true;
    if (p == 'forget') TurnOrchestrator.releaseForget = true;
    if (p == 'orders') TurnOrchestrator.releaseKeepsOrders = true;
    if (p == 'hard') TurnOrchestrator.releaseProfile = AiDifficulty.byName('mediumEnhanced')!.profile;
  }
  for (final m in Campaign.missions) {
    if (only != null && !only!.contains(m.id)) continue;
    for (final (who, make) in <(String, void Function(Bot) Function())>[
      ('solution', () => solutions[m.id]!()),
      ('blunt', () => blunt),
      ('idle', () => (Bot b) { final h = b.mine().fold(0, (s, u) => s + u.currentHealth); if (hp0 == null) { hp0 = h; hpLast = h; } if (firstHit == null && h < hpLast!) firstHit = b.state.turn; hpLast = h; }),
    ]) {
      GameRng.seed(seed);
      TurnOrchestrator.agentErrors = 0;
      TurnOrchestrator.errorTexts.clear();
      TurnOrchestrator.releaseLog.clear(); TurnOrchestrator.diag.clear();
      TurnOrchestrator.woken.clear(); scriptPosts.clear(); TurnOrchestrator.startNear.clear(); TurnOrchestrator.startCount.clear(); TurnOrchestrator.wokenBy.clear(); hp0 = null; hpLast = null; firstHit = null;
      final bot = Bot(m.id);
      final w = Stopwatch()..start();
      final v = bot.play(make(), rounds: who == 'idle' ? 60 : 90);
      print(jsonEncode({'v': name, 'm': m.id, 'who': who, 'won': v?.won, 'round': v?.round ?? bot.state.turn, 'stars': v?.stars ?? 0, 'ms': w.elapsedMilliseconds, 'err': TurnOrchestrator.agentErrors, 'errs': TurnOrchestrator.errorTexts.toSet().take(3).toList(), 'log': TurnOrchestrator.releaseLog, 'hit': firstHit, 'start': 1, 'woken': TurnOrchestrator.wokenBy, 'beside': [TurnOrchestrator.diag.where((d) => d['near'] == 'd0-2').length, TurnOrchestrator.diag.where((d) => d['near'] == 'd0-2' && d['att'] == 0).length]}));
    }
  }
}
