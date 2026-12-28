part of 'game_screen.dart';

/// The units gathered over several tiles or kinds (see [Gather]). Only the
/// interface knows of it: its orders are single-unit commands, as a troop's.
class _Group {
  final Set<String> ids;

  /// The units selected before the first one was added: back to exactly these, it is an ordinary selection again.
  final Set<String> first;

  /// Where that selection stood and, when it was a troop, its kind.
  final Position anchor;
  final UnitType? firstKind;

  /// How many of that troop were chosen (null: all of them).
  final int? firstCount;

  /// The tiles that stand together, found at the first tap; they stay while units are added and taken out.
  final Set<Position> tiles;

  /// Ships or units on land: a group is of one of the two.
  final bool naval;

  /// The tile of the units tapped last (null after "Add all").
  final Position? last;

  /// The unit that is the game's selection while the group is gathered.
  final String leadId;
  final int turn;
  final String player;

  const _Group({
    required this.ids,
    required this.first,
    required this.anchor,
    required this.firstKind,
    required this.firstCount,
    required this.tiles,
    required this.naval,
    required this.last,
    required this.leadId,
    required this.turn,
    required this.player,
  });
}

/// What the marks on the map are about: the group, or else the selected unit or troop.
typedef _GatherBase = ({
  /// What an order would go to now.
  Set<String> ids,

  /// What counts as in (for the troop, also its units that stay behind).
  Set<String> covered,
  Set<Position> tiles,
  Position anchor,
  bool naval,
});

/// Gathering units from several tiles and giving them one order.
extension _GatherCommand on _GameScreenState {
  /// Whether a unit has an order of its own that runs on by itself: "Add all" leaves it where it is.
  bool _hasRunningOrder(String id) =>
      ref.read(autoHarvestProvider).hasOrder(id) || ref.read(blueprintProvider).plans.containsKey(id);

  /// The group, while it is the selection: any other selection, a new turn or another player ends it.
  _Group? _activeGroup(GameState state, ResolvedSelection selection) {
    final group = _group;
    if (group == null) return null;
    if (group.turn != state.turn ||
        group.player != state.currentPlayerId ||
        selection.selectedUnitId != group.leadId ||
        _groupUnits(state, group).isEmpty) {
      // (read first in build, so the fields can be cleared here directly)
      _dropGroup();
      return null;
    }
    return group;
  }

  /// The units of [group] that can still do something, in a fixed order.
  List<Unit> _groupUnits(GameState state, _Group group) => [
        for (final id in group.ids.toList()..sort())
          if (GameState.unitById(state.units, id) case final u? when Gather.canJoin(state, u, group.player)) u,
      ];

  _GatherBase? _gatherBase(GameState state, ResolvedSelection selection) {
    if (!state.isCurrentPlayerHuman || state.isGameOver || ref.read(turnRunningProvider)) return null;
    // While a card asks something or a place is being chosen, the map is for that.
    if (_troopAttack != null ||
        _troopMove != null ||
        _march != null ||
        _marchPick != null ||
        _waterPick != null ||
        _verdictAt.value != null ||
        _blueprint.planning ||
        ref.read(travelPickProvider) != null ||
        ref.read(sendBuildDraftProvider) != null ||
        ref.read(rallyPickProvider) != null ||
        ref.read(planSitePickProvider) != null ||
        ref.read(airDraftProvider) != null) {
      return null;
    }
    final me = state.currentPlayerId;
    if (_activeGroup(state, selection) case final group?) {
      return (ids: group.ids, covered: group.ids, tiles: group.tiles, anchor: group.anchor, naval: group.naval);
    }
    final troop = _activeTroop(state, selection);
    final focus = _troop;
    final Set<String> ids, covered;
    final Position anchor;
    final bool naval;
    if (troop != null && focus != null) {
      // (a troop on a march or under an order shows that order: nothing is gathered from there)
      if (troop.units.any((u) => _hasRunningOrder(u.id))) return null;
      ids = {for (final u in troop.walkers(focus.count)) if (Gather.canJoin(state, u, me)) u.id};
      covered = {for (final u in troop.units) u.id};
      anchor = troop.at;
      naval = troop.lead?.isNaval ?? false;
    } else {
      final unit = selection.selectedUnit;
      if (unit == null || !Gather.canJoin(state, unit, me) || _hasRunningOrder(unit.id)) return null;
      ids = {unit.id};
      covered = ids;
      anchor = unit.position;
      naval = unit.isNaval;
    }
    if (ids.isEmpty) return null;
    return (ids: ids, covered: covered, tiles: Gather.together(state, anchor, me, naval: naval), anchor: anchor, naval: naval);
  }

  /// The "+" and ticks on the map (see [MapDescription.gather]).
  Map<Position, bool> _gatherMarks(GameState state, ResolvedSelection selection) {
    final base = _gatherBase(state, selection);
    if (base == null) return const {};
    final grouped = _group != null;
    final out = <Position, bool>{};
    for (final p in base.tiles) {
      final here = Gather.at(state, p, state.currentPlayerId, naval: base.naval);
      if (here.isEmpty) continue;
      if (!here.every((u) => base.covered.contains(u.id))) {
        out[p] = false;
      } else if (grouped) {
        out[p] = true;
      }
    }
    // With something to add, the tile the selection stands on says that it is in.
    if (!grouped && out.isNotEmpty) out.putIfAbsent(base.anchor, () => true);
    return out;
  }

  /// What a tap on [position] would change: the units of that tile, and whether all of them are in already. Null when
  /// the tap is something else.
  ({_GatherBase base, List<String> here, bool all})? _gatherStep(GameState state, Position position) {
    final base = _gatherBase(state, ref.read(resolvedSelectionProvider));
    if (base == null || !base.tiles.contains(position)) return null;
    final here = [for (final u in Gather.at(state, position, state.currentPlayerId, naval: base.naval)) u.id];
    if (here.isEmpty) return null;
    final all = here.every(base.covered.contains);
    // (the tile of the selection itself, with nothing to add: an ordinary tap)
    if (all && _group == null) return null;
    return (base: base, here: here, all: all);
  }

  /// Whether [_gatherTap] would take a tap on [position]: then the map asks nothing about the things there.
  bool _gathers(Position position) => _gatherStep(ref.read(gameStateProvider), position) != null;

  /// A tap on a tile with a mark: its units join the group, or leave it. False when the tap is something else.
  bool _gatherTap(Position position) {
    final state = ref.read(gameStateProvider);
    final step = _gatherStep(state, position);
    if (step == null) return false;
    final (:base, :here, :all) = step;
    final group = _group;
    final ids = {...base.ids};
    all ? ids.removeAll(here) : ids.addAll(here);
    _setGroup(state, base, ids, last: !all ? position : (group?.last == position ? null : group?.last));
    return true;
  }

  /// "Add all": everyone who stands together and has nothing else to do.
  void _addAll() {
    final state = ref.read(gameStateProvider);
    final base = _gatherBase(state, ref.read(resolvedSelectionProvider));
    if (base == null) return;
    final more = _addable(state, base);
    if (more.isEmpty) return;
    _setGroup(state, base, {...base.ids, ...more}, last: null);
  }

  /// Whom "Add all" would add to [base].
  List<String> _addable(GameState state, _GatherBase base) => [
        for (final u in Gather.all(state, base.tiles, state.currentPlayerId, _hasRunningOrder, naval: base.naval))
          if (!base.covered.contains(u.id)) u.id,
      ];

  /// How many "Add all" would add to the selection now (0: no button).
  int _addAllCount(GameState state, ResolvedSelection selection) {
    final base = _gatherBase(state, selection);
    return base == null ? 0 : _addable(state, base).length;
  }

  void _setGroup(GameState state, _GatherBase base, Set<String> ids, {required Position? last}) {
    final controller = ref.read(gameControllerProvider);
    final old = _group;
    if (ids.isEmpty) {
      _update(_dropGroup);
      controller.clearSelection();
      return;
    }
    final first = old?.first ?? base.ids;
    final firstKind = old != null ? old.firstKind : _troop?.type;
    final firstCount = old != null ? old.firstCount : _troop?.count;
    final selected = ref.read(resolvedSelectionProvider).selectedUnit?.id;
    // Back to what was selected before anything was added: that selection again, as it was.
    if (ids.length == first.length && ids.containsAll(first)) {
      _update(_dropGroup);
      if (firstKind != null) {
        _selectTroop(base.anchor, firstKind);
        if (firstCount != null) _update(() => _troop = _troop?.withCount(firstCount));
      } else if (selected != first.first) {
        controller.selectUnit(first.first);
      }
      return;
    }
    final lead = selected != null && ids.contains(selected) ? selected : (ids.toList()..sort()).first;
    _update(() {
      _group = _Group(
          ids: ids,
          first: first,
          anchor: base.anchor,
          firstKind: firstKind,
          firstCount: firstCount,
          tiles: base.tiles,
          naval: base.naval,
          last: last,
          leadId: lead,
          turn: state.turn,
          player: state.currentPlayerId);
      _closeGroupCards();
      _troop = null;
      _troopAttack = null;
      _troopMove = null;
      _marchAside = null;
      _marchAsideFor = null;
    });
    if (lead != selected) controller.selectUnit(lead);
  }

  void _dropGroup() {
    _group = null;
    _closeGroupCards();
  }

  /// Only one card asks about a group at a time.
  void _closeGroupCards() {
    _groupAttack = null;
    _groupMove = null;
    if (_march?.group ?? false) {
      _march = null;
      _draftRoutes.clear();
    }
  }

  /// A tap on the map while a group is gathered (not one on a mark): a target shows what the attack or the march there would
  /// do, a tile they can all go to asks to move them. False when the tap is no order for a group.
  bool _orderGroup(Position position) {
    final state = ref.read(gameStateProvider);
    final group = _activeGroup(state, ref.read(resolvedSelectionProvider));
    if (group == null) return false;
    final units = _groupUnits(state, group);
    final me = state.currentPlayerId;
    // Other fighters of mine, away from those standing together: the tap chooses them, as everywhere. A ship tapped with
    // units on land is where they board.
    final others = [
      for (final t in Troop.allAt(state, position, me))
        if (t.lead case final lead? when lead.isCombatUnit && (group.naval || !lead.isNaval)) t,
    ];
    if (!group.tiles.contains(position) && others.isNotEmpty) {
      _update(_dropGroup);
      _selectTroop(position, others.first.type);
      return true;
    }
    if (_hostileAt(state, position)) {
      // Out of sight, who stands there is not known: no card tells how a fight would go, they march there.
      final seen = _inSight(state)?.call(position) ?? true;
      final plan = seen ? TroopAttack.approach(state, units, position) : null;
      if (plan == null || !plan.possible) {
        if (!_offerGroupMarch(state, units, position)) _troopNotice(context.t('gather:outOfReach'));
        return true;
      }
      _update(() {
        _closeGroupCards();
        _groupAttack = plan;
        _groupAttackOn = state;
      });
      // The target in the middle of the view, above the card.
      _gameMapController.jumpToPosition?.call(position);
      return true;
    }
    final order = BorderPrompt.orderFor(state, units, position);
    if (order != null) {
      unawaited(_crossGroupBorder(state, units, position, order.owners));
      return true;
    }
    _moveGroup(position, direct: false);
    return true;
  }

  Future<void> _crossGroupBorder(GameState asked, List<Unit> units, Position position, Set<String> owners) async {
    final declared = await _declareForOrder(asked, owners, position,
        units: units.length,
        needs: (now) =>
            BorderPrompt.orderFor(now, [for (final u in units) ?GameState.unitById(now.units, u.id)], position)?.owners ??
            const {});
    if (!declared || !mounted) return;
    // The war question was the asking: a move over the border goes at once (what it leaves open is still asked about),
    // and a target that the war now makes is shown like any target.
    if (_hostileAt(ref.read(gameStateProvider), position)) {
      _orderGroup(position);
    } else {
      _moveGroup(position, direct: true);
    }
  }

  /// Whether the player knows of something of an enemy on [p].
  bool _hostileAt(GameState state, Position p) {
    final known = _known(state);
    final me = state.currentPlayerId;
    return known.units.any((u) => u.position == p && DiplomacyRules.atWar(state, me, u.ownerID)) ||
        CombatRules.hostileBuildingAt(known, me, p) != null;
  }

  /// Sends the group to [to]. When they all get there this turn they go there ([direct], the button "Move to the …") or are
  /// asked about (a tap), and are always asked about when the move leaves something open to the enemy. Else it is a march.
  void _moveGroup(Position to, {required bool direct}) {
    final state = ref.read(gameStateProvider);
    final group = _activeGroup(state, ref.read(resolvedSelectionProvider));
    if (group == null) return;
    final units = _groupUnits(state, group);
    final away = [for (final u in units) if (u.position != to) u];
    if (away.isEmpty) return;
    final plan = GroupMove.plan(state, away, to);
    if (plan.movers.length < away.length) {
      if (_offerGroupMarch(state, units, to)) return;
      if (plan.movers.isEmpty) {
        _troopNotice(context.t('gather:outOfReach'));
        return;
      }
    }
    if (direct && plan.movers.length == away.length && _groupWarnings(state, plan.result, plan.movers).isEmpty) {
      _giveGroupMove(to);
      return;
    }
    _update(() {
      _closeGroupCards();
      _groupMove = to;
    });
  }

  /// Gives the move to [to] as the game stands now.
  void _giveGroupMove(Position to) {
    final state = ref.read(gameStateProvider);
    final group = _group;
    if (group == null) return;
    final plan = GroupMove.plan(state, _groupUnits(state, group), to);
    final controller = ref.read(gameControllerProvider);
    final runner = ref.read(autoHarvestProvider);
    final moved = <Unit>[];
    for (var i = 0; i < plan.commands.length; i++) {
      final unit = plan.movers[i];
      if (!controller.dispatch(plan.commands[i]).ok) continue;
      // An order given by hand takes the unit off the one it had.
      if (runner.hasOrder(unit.id)) runner.clearOrder(unit.id);
      moved.add(unit);
    }
    if (moved.isEmpty) {
      _troopNotice(context.t('gather:outOfReach'));
      return;
    }
    final after = ref.read(gameStateProvider);
    final names = armyName(moved, after);
    final taken = _GameScreenState._capturedAt(state, after, to);
    _update(_dropGroup);
    // What arrived stays selected there, like a troop after its move.
    final there = Troop.allAt(after, to, after.currentPlayerId).where((t) => t.units.any((u) => moved.any((m) => m.id == u.id)));
    if (there.isEmpty) {
      controller.clearSelection();
    } else {
      _selectTroop(to, there.first.type);
    }
    _troopNotice(
        taken == null
            ? context.t('gather:moved', args: {'names': names})
            : context.t('gather:captured', args: {'names': names, 'place': taken}),
        good: taken != null);
  }

  /// The march of the group to [target]: false when nobody can march there.
  bool _offerGroupMarch(GameState state, List<Unit> units, Position target) {
    if (!state.map.isValidPosition(target)) return false;
    final able = [for (final u in units) if (MarchService.supports(state, u) && u.position != target) u];
    // Ships and land units cannot march to the same tile: those of the kind that can stand by the target go.
    List<Unit> marching = const [];
    Position? goal;
    Unit? lead;
    for (final naval in const [false, true]) {
      final side = [for (final u in units) if (u.isNaval == naval && MarchService.supports(state, u)) u];
      final pacer = MarchService.pacer([for (final u in side) if (able.contains(u)) u], state: state) ??
          side.where(able.contains).firstOrNull;
      if (pacer == null) continue;
      final end = MarchService.destinationFor(state, pacer, target, pacer.position);
      if (end == null || end == pacer.position || side.length <= marching.length) continue;
      // A way over land at peace with the player is still offered: the march then starts with the war question.
      final refused = AutoTravelService.check(state, pacer, end);
      if (refused != null && AutoTravelService.warOwnersAfter(refused, state, side, end).isEmpty) continue;
      marching = side;
      goal = end;
      lead = pacer;
    }
    if (lead == null || goal == null) return false;
    _update(() {
      _closeGroupCards();
      _draftRoutes.clear();
      _march = _MarchDraft([for (final u in marching) u.id], const [], target, group: true, stay: units.length - marching.length);
    });
    _gameMapController.jumpToPosition?.call(goal);
    return true;
  }

  /// What moving [movers] leaves open: standing next to the enemy, a city without anyone in it. Of the enemies only those
  /// the player knows of before the order and that it leaves standing: what it would uncover, the card must not tell.
  List<(IconData, String)> _groupWarnings(GameState before, GameState after, List<Unit> movers) {
    final known = _known(before);
    final me = before.currentPlayerId;
    final alive = {for (final u in after.units) u.id};
    final standing = {for (final b in after.buildings) if (b.ownerID != me) b.id};
    final foes = [
      for (final u in known.units)
        if (alive.contains(u.id) && DiplomacyRules.atWar(before, me, u.ownerID)) u.position,
      for (final b in known.buildings)
        if (standing.contains(b.id) && DiplomacyRules.atWar(before, me, b.ownerID)) b.position,
    ];
    final exposed = movers.any((m) {
      final now = GameState.unitById(after.units, m.id);
      return now != null &&
          !after.isEmbarked(now.id) &&
          foes.any((p) => (p.x - now.position.x).abs() <= 1 && (p.y - now.position.y).abs() <= 1);
    });
    final left = [...Gather.citiesLeft(before, after, before.currentPlayerId)];
    return [
      if (exposed) (Icons.warning_amber_rounded, context.t('gather:exposed')),
      // (from three on, one line says it: the card stays short)
      if (left.length >= 3)
        (Icons.location_city_rounded, context.t('gather:citiesLeft', args: {'count': left.length}))
      else
        for (final city in left)
          (Icons.location_city_rounded, context.t('gather:cityLeft', args: {'city': CityArea.of(after).nameOf(city.id)})),
    ];
  }

  void _confirmGroupAttack() {
    var plan = _groupAttack;
    final group = _group;
    if (plan == null || group == null) return;
    final state = ref.read(gameStateProvider);
    if (!identical(state, _groupAttackOn)) {
      final again = TroopAttack.approach(state, _groupUnits(state, group), plan.target);
      if (!again.sameOutcome(plan)) {
        _update(() {
          _groupAttack = again;
          _groupAttackOn = state;
        });
        _troopNotice(context.t('gameScreen:situationChanged'));
        return;
      }
      plan = again;
    }
    final controller = ref.read(gameControllerProvider);
    final runner = ref.read(autoHarvestProvider);
    final selected = ref.read(resolvedSelectionProvider).selectedUnit?.id;
    final done = plan.execute(controller.dispatch);
    for (final id in plan.attackers.take(done)) {
      if (runner.hasOrder(id)) runner.clearOrder(id);
    }
    final card = Clash.between(state, ref.read(gameStateProvider), selected);
    _update(_dropGroup);
    controller.clearSelection();
    if (done < plan.attackers.length) {
      _troopNotice(context.t('gameScreen:attackStopped', args: {'done': done, 'total': plan.attackers.length}));
    } else if (card != null && plan.toldBy(card)) {
      SemanticsService.sendAnnouncement(View.of(context), plan.summary, Directionality.of(context));
    } else {
      _troopNotice(plan.summary);
    }
  }

  /// "3 Soldier Troops · 2 Archers": every kind of [units], the largest first.
  String _kinds(GameState state, List<Unit> units) {
    final byType = <UnitType, List<Unit>>{};
    for (final u in units) {
      (byType[u.type] ??= []).add(u);
    }
    final kinds = byType.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    return [
      for (final e in kinds) '${e.value.length} ${nameOfUnits(context, state, e.key, e.value, count: e.value.length)}',
    ].join(' · ');
  }

  /// The kind tapped last, as "Move to the …" names it.
  String? _moveToName(GameState state, _Group group, List<Unit> units) {
    final at = group.last;
    if (at == null) return null;
    final here = [for (final u in units) if (u.position == at) u];
    // (nobody left to send there)
    if (here.isEmpty || here.length == units.length) return null;
    final type = here.first.type;
    final name = nameOfUnits(context, state, type, [for (final u in here) if (u.type == type) u], count: 2);
    // German says it in the dative ("zu den Rittern"), which adds an n to most plurals.
    final dative = Localizations.localeOf(context).languageCode == 'de' && !name.endsWith('n') && !name.endsWith('s');
    return dative ? '${name}n' : name;
  }

  /// The group's bar, or what its attack or move would do while one is looked at.
  Widget? _groupPanel(GameState state, ResolvedSelection selection) {
    final group = _activeGroup(state, selection);
    if (group == null) return null;
    final units = _groupUnits(state, group);
    final plan = _groupAttack;
    if (plan != null) {
      final defender = plan.defender;
      final walkers = [for (final u in units) if (plan.moves.containsKey(u.id)) u];
      return TroopAttackCard(
        key: ValueKey('group-attack-${plan.target}'),
        attack: plan,
        type: units.first.type,
        group: true,
        warnings: _groupWarnings(state, plan.result, walkers),
        defenderName: defender == null ? context.t('gameScreen:target') : playerNameIn(state, defender),
        defenderColor: defender == null ? HudStyle.bad : _ownerColors(state).of(defender, own: false),
        onConfirm: _confirmGroupAttack,
        onCancel: () => _update(() => _groupAttack = null),
      );
    }
    final to = _groupMove;
    if (to != null) {
      final away = [for (final u in units) if (u.position != to) u];
      final move = GroupMove.plan(state, away, to);
      final me = state.currentPlayerId;
      final building = state.buildings.where((b) => b.position == to && b.ownerID == me).firstOrNull;
      final there = [
        for (final t in Troop.allAt(state, to, me))
          if (t.units.where((u) => !group.ids.contains(u.id)).toList() case final rest when rest.isNotEmpty)
            (nameOfUnits(context, state, t.type, rest, count: rest.length), rest.length),
      ];
      if (move.movers.isNotEmpty) {
        return TroopMoveCard(
          key: ValueKey('group-move-$to'),
          type: move.movers.first.type,
          // (the card of a group speaks of units, whatever their kinds)
          kind: context.t('gather:units', count: move.movers.length),
          movers: move.movers.length,
          chosen: away.length,
          there: there,
          building: building?.type.nameIn(context),
          warnings: _groupWarnings(state, move.result, move.movers),
          onMove: () => _giveGroupMove(to),
          onSelectThere: null,
          onCancel: () => _update(() => _groupMove = null),
        );
      }
      _groupMove = null;
    }
    final kinds = {for (final u in units) u.type};
    final moveTo = _moveToName(state, group, units);
    return GatherBar(
      count: units.length,
      kinds: kinds.length > 1 ? _kinds(state, units) : null,
      moveTo: moveTo,
      onMoveTo: moveTo == null ? null : () => _moveGroup(group.last!, direct: true),
      addAll: _addAllCount(state, selection),
      onAddAll: _addAll,
      onClose: () {
        _update(_dropGroup);
        ref.read(gameControllerProvider).clearSelection();
      },
    );
  }
}
