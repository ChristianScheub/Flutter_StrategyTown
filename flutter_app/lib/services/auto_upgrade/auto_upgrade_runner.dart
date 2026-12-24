import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/auto_harvest_service.dart';
import '../autopilot/savings.dart';
import 'auto_upgrade_settings.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// Raises the farms, mines and lumber camps of the human player by itself at
/// the start of each of the player's turns, as far as it pays back soon
/// enough (a standing order, like the auto-harvest orders; app only).
///
/// It gives the ordinary [UpgradeBuilding] command through [dispatch], the
/// path of the buttons, so the rules, the costs and the recording see what a
/// click would give. It acts only for a human player at their turn, and
/// never changes a rule or a formula.
///
/// Choice (deterministic): the upgrades of the chosen types, the quickest
/// payback first (see [UpgradePayback]; ties by building id), only those that
/// pay back within [AutoUpgradeSettings.maxPayback] rounds and that the
/// player can pay while a quarter of each resource (counted at the start of
/// the round) stays in the store, and at most [AutoUpgradeSettings.perRound]
/// of them, each building once.
class AutoUpgradeRunner extends ChangeNotifier {
  AutoUpgradeRunner({
    required this.read,
    required this.dispatch,
    void Function(void Function())? schedule,
  }) : _schedule = schedule ?? scheduleMicrotask;

  /// The current game state.
  final GameState Function() read;

  /// Gives a command to the game (the game controller's dispatch).
  final ActionResult Function(GameCommand command) dispatch;

  /// Messages for the player (set by the screen): at most one a round.
  void Function(List<AutoNotice> notices)? onNotices;

  final void Function(void Function()) _schedule;

  AutoUpgradeSettings _settings = AutoUpgradeSettings.off;

  AutoUpgradeSettings get settings => _settings;

  /// "Stop all" of the hub: nothing is upgraded while it is set.
  bool paused = false;

  /// What saving areas above keep from the upgrades (set by the hub).
  Map<ResourceType, int> Function(GameState state, String me)? held;

  /// The upgrade that pays back soonest, for saving up.
  SavingTarget? savingTarget(GameState state, String me) {
    if (!_settings.isOn) return null;
    Building? best;
    UpgradePayback? price;
    for (final b in state.buildings) {
      if (b.ownerID != me || !_settings.types.contains(b.type)) continue;
      final p = UpgradePayback.of(state, me, b);
      if (p == null || !p.paysBack || p.rounds > _settings.maxPayback) continue;
      if (price == null || p.rounds < price.rounds || (p.rounds == price.rounds && b.id.compareTo(best!.id) < 0)) {
        best = b;
        price = p;
      }
    }
    if (best == null) return null;
    return SavingTarget(tr('savings:upgrade', args: {'name': best.type.nameIn(null), 'level': best.level + 1}), price!.cost);
  }

  /// The autopilot conductor starts the turn (see the hub's money order).
  bool deferTurn = false;

  void startTurn(String playerId) {
    final state = read();
    if (_settings.isOn && _done.add((state.turn, playerId))) _run(playerId);
  }

  /// The (turn, player) pairs the upgrades were already done for.
  final Set<(int, String)> _done = {};

  bool _running = false;

  /// Takes over [next] (the player changed it). When it is on and this turn
  /// has not been done yet, the upgrades are done at once.
  void update(AutoUpgradeSettings next) {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    if (!next.isOn) return;
    final state = read();
    if (_done.add((state.turn, state.currentPlayerId))) _run(state.currentPlayerId);
  }

  /// Back to the default (off): a new game.
  void clearAll() {
    _done.clear();
    if (_settings == AutoUpgradeSettings.off) return;
    _settings = AutoUpgradeSettings.off;
    notifyListeners();
  }

  /// Takes over [settings] (a loaded game) without doing anything now.
  void restore(AutoUpgradeSettings settings) {
    _done.clear();
    _settings = settings;
    notifyListeners();
  }

  /// To be called on every change of the game state: when a new turn of a
  /// human player begins, the upgrades are done.
  void observe(GameState? before, GameState next) {
    if (before == null || _running || deferTurn || !_settings.isOn) return;
    final player = next.currentPlayerId;
    final newTurn = next.turn != before.turn || player != before.currentPlayerId;
    if (newTurn && next.isHumanPlayer(player) && !next.isGameOver) {
      if (_done.add((next.turn, player))) _schedule(() => _run(player));
    }
  }

  /// What one run did, for tests.
  AutoUpgradeResult? last;

  void _run(String playerId) {
    if (_running || paused || !_settings.isOn) return;
    final start = read();
    if (start.currentPlayerId != playerId || !start.isHumanPlayer(playerId) || start.isGameOver) return;
    _running = true;
    try {
      last = AutoUpgradeResult.run(start, playerId, _settings,
          read: read, dispatch: dispatch, held: held?.call(start, playerId) ?? const {});
    } finally {
      _running = false;
    }
    final text = last!.message;
    if (text != null) {
      onNotices?.call([
        AutoNotice('', last!.upgrades.isEmpty ? AutoNoticeKind.upgradeIdle : AutoNoticeKind.upgraded, text),
      ]);
    }
  }
}

/// What the auto-upgrade of one round did and why it stopped.
class AutoUpgradeResult {
  /// The upgrades done: the building's type and the level it reached.
  final List<(BuildingType, int)> upgrades;

  /// How many candidates there were: all upgrades of the chosen types, those
  /// within the payback limit, those the player could not pay, those that
  /// would have used up the reserve.
  final int eligible, withinLimit, tooDear, reserved;

  /// Whether the cap per round stopped it while more were waiting.
  final bool capped;

  final int limit, cap;

  const AutoUpgradeResult({
    required this.upgrades,
    required this.eligible,
    required this.withinLimit,
    required this.tooDear,
    required this.reserved,
    required this.capped,
    required this.limit,
    required this.cap,
  });

  static String _name(BuildingType t, int n) => switch (t) {
        BuildingType.farm => n == 1 ? 'farm' : 'farms',
        BuildingType.mine => n == 1 ? 'mine' : 'mines',
        _ => n == 1 ? 'lumber camp' : 'lumber camps',
      };

  /// One line for the round report: "Auto-upgrade: 3 mines to level 12, 2
  /// lumber camps to level 9", or why nothing happened. Null when there was
  /// nothing it could have raised (no such buildings).
  String? get message {
    if (upgrades.isNotEmpty) {
      final parts = <String>[];
      for (final t in AutoUpgradeSettings.kinds) {
        final levels = [for (final u in upgrades) if (u.$1 == t) u.$2];
        if (levels.isEmpty) continue;
        levels.sort();
        final to = levels.first == levels.last
            ? tr('autoUpgradeNotes:msgToLevel', args: {'level': levels.last})
            : tr('autoUpgradeNotes:msgToLevels', args: {'from': levels.first, 'to': levels.last});
        parts.add(tr('autoUpgradeNotes:msgPartTo', args: {'count': levels.length, 'what': _name(t, levels.length), 'to': to}));
      }
      return tr('autoUpgradeNotes:msgDone',
          args: {'parts': parts.join(', ')}) + (capped ? tr('autoUpgradeNotes:msgCapped', args: {'cap': cap}) : '');
    }
    if (eligible == 0) return null;
    if (withinLimit == 0) return tr('autoUpgradeNotes:msgPayback', args: {'limit': limit});
    if (reserved > 0) return tr('autoUpgradeNotes:msgReserve');
    return tr('autoUpgradeNotes:msgNothingAffordable');
  }

  /// The building [id] of [buildings], or null. An upgrade keeps the place of
  /// its building, so it is nearly always still at [place]; the search is for
  /// the rest (ids are unique).
  static Building? _find(List<Building> buildings, String id, int place) {
    if (place < buildings.length && buildings[place].id == id) return buildings[place];
    for (final b in buildings) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Does the round of [playerId] on the state [start]: reads the state
  /// anew after every command.
  static AutoUpgradeResult run(
    GameState start,
    String playerId,
    AutoUpgradeSettings settings, {
    required GameState Function() read,
    required ActionResult Function(GameCommand) dispatch,
    Map<ResourceType, int> held = const {},
  }) {
    final stock = start.getPlayerResources(playerId);
    // The reserve, and what saving areas above keep back.
    final keep = {
      for (final t in ResourceType.values)
        t: (stock.getAmount(t) * AutoUpgradeSettings.reserveShare).floor() + (held[t] ?? 0),
    };
    var eligible = 0;
    final picks = <(double, String, int, int)>[]; // payback, building id, level, place in the list
    final all = start.buildings;
    for (var i = 0; i < all.length; i++) {
      final b = all[i];
      if (b.ownerID != playerId || !settings.types.contains(b.type)) continue;
      final p = UpgradePayback.of(start, playerId, b);
      if (p == null || !p.paysBack) continue;
      eligible++;
      if (p.rounds <= settings.maxPayback) picks.add((p.rounds, b.id, b.level, i));
    }
    picks.sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    final done = <(BuildingType, int)>[];
    var dear = 0, reserved = 0, capped = false;
    for (final (_, id, level, place) in picks) {
      if (done.length >= settings.perRound) {
        capped = true;
        break;
      }
      final now = read();
      final b = _find(now.buildings, id, place);
      // Gone, or raised by hand in the meantime: leave it.
      if (b == null || b.level != level || b.ownerID != playerId) continue;
      final p = UpgradePayback.of(now, playerId, b);
      if (p == null || p.rounds > settings.maxPayback) continue;
      final have = now.getPlayerResources(playerId);
      if (!have.hasEnoughMultiple(p.cost)) {
        dear++;
        continue;
      }
      if (!p.cost.entries.every((e) => have.getAmount(e.key) - e.value >= (keep[e.key] ?? 0))) {
        reserved++;
        continue;
      }
      if (dispatch(UpgradeBuilding(playerId, id)).ok) done.add((b.type, level + 1));
    }
    return AutoUpgradeResult(
      upgrades: done,
      eligible: eligible,
      withinLimit: picks.length,
      tooDear: dear,
      reserved: reserved,
      capped: capped,
      limit: settings.maxPayback,
      cap: settings.perRound,
    );
  }
}
