part of 'game_screen.dart';

/// A march being prepared on the 3D map: who goes where, before the player
/// says yes.
class _MarchDraft {
  /// The units chosen (of the selected troop, or of a place).
  final List<String> units;

  /// My other units on the troop's tile that can go along (none: no switch).
  final List<String> others;

  /// The tile tapped.
  final Position target;

  /// Whether [others] go along.
  final bool together;

  /// The march of a gathered group, and how many of it cannot march there and stay.
  final bool group;
  final int stay;

  const _MarchDraft(this.units, this.others, this.target, {this.together = true, this.group = false, this.stay = 0});

  _MarchDraft withTogether(bool on) => _MarchDraft(units, others, target, together: on, group: group, stay: stay);

  List<String> get marching => together ? [...units, ...others] : units;
}

/// The army overview and marches of the 3D game screen.
extension _ArmyCommand on _GameScreenState {
  // Overview -------------------------------------------------------------------

  /// What the player's units do and what needs the player, worked out once
  /// per game state, orders and switches.
  ArmyOverview _armyOverview(GameState state) {
    if (_roundKey == null) _trackRound(null, state);
    final runner = ref.read(autoHarvestProvider);
    final plans = ref.read(blueprintProvider).plans;
    final reminders = ref.read(armyRemindersProvider);
    final orders = runner.orders;
    final stops = runner.stops;
    final sig = Object.hash(
      identityHashCode(state),
      Object.hashAll([for (final e in orders.entries) Object.hash(e.key, e.value)]),
      Object.hashAll(plans.keys),
      Object.hashAllUnordered(runner.waitingAtRally),
      Object.hashAll(stops.keys),
      reminders,
      identityHashCode(_roundStart),
    );
    final cached = _overview;
    if (cached != null && sig == _overviewSig) return cached;
    final known = _roundStart ??= {
      for (final u in state.units)
        if (u.ownerID == state.currentPlayerId) u.id,
    };
    final overview = ArmyOverview.of(
      _known(state),
      orders: orders,
      builders: plans.keys.toSet(),
      waiting: runner.waitingAtRally,
      marches: runner.marches,
      stops: stops,
      known: known,
      reminders: reminders,
      visible: _inSight(state) ?? _explored.contains,
    );
    _overview = overview;
    _overviewSig = sig;
    return overview;
  }

  /// A new round of a person begins: the units they have now are not new.
  void _trackRound(GameState? before, GameState next) {
    final key = (next.turn, next.currentPlayerId);
    if (key == _roundKey) return;
    _roundKey = key;
    _roundStart = next.isCurrentPlayerHuman
        ? {
            for (final u in next.units)
              if (u.ownerID == next.currentPlayerId) u.id,
          }
        : null;
    _needIndex = -1;
    _needKey = null;
    _marchPick = null;
    _march = null;
    _marchAside = null;
    _marchAsideFor = null;
  }

  /// The overview as a sheet over the map; it follows the game while open.
  void _openArmyOverview() {
    showModalBottomSheet<void>(
      context: _dialogContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x55000000),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Consumer(builder: (context, ref, _) {
              final state = ref.watch(gameStateProvider);
              final runner = ref.watch(autoHarvestProvider);
              final plans = ref.watch(blueprintProvider);
              final reminders = ref.watch(armyRemindersProvider);
              final overview = _armyOverview(state);
              void close() => Navigator.of(sheetContext).pop();
              return ArmyOverviewSheet(
                onEndTurn: state.isCurrentPlayerHuman && !state.isGameOver && !ref.watch(turnRunningProvider)
                    ? () {
                        close();
                        _endTurn(state);
                      }
                    : null,
                ranks: state.isCurrentPlayerHuman ? VeteranRules.armyRanks(state, state.currentPlayerId) : null,
                onMastery: () {
                  close();
                  TechTree3D.show(_dialogContext, tab: TechTreeTab.mastery);
                },
                overview: overview,
                round: state.turn,
                marches: _marchRows(state, runner),
                harvest: {
                  for (final type in ResourceType.values)
                    type: runner.orders.values.where((o) => o.resource == type).length,
                },
                walls: [
                  for (final p in plans.plans.values)
                    if (GameState.unitById(state.units, p.unitId) case final u?)
                      BlueprintRow(p.unitId, plans.numberOf(u), p.steps.length, p.steps.first.site),
                ],
                sentToBuild: runner.orders.values.where((o) => o.isTravel && o.build != null).length,
                reminders: reminders,
                onReminders: (r) => ref.read(armyRemindersProvider.notifier).set(r),
                onNeed: (i) {
                  close();
                  _focusNeed(i);
                },
                onPlace: (p) {
                  close();
                  _lookAtUnits(p.center, p.units);
                },
                onSendPlace: (p) {
                  close();
                  _startMarchPick([
                    for (final u in p.units)
                      if (MarchService.supports(state, u)) u.id,
                  ]);
                },
                onMarch: (m) {
                  close();
                  final members = runner.marches[m.group] ?? const <String>[];
                  final units = [
                    for (final id in members)
                      ?GameState.unitById(state.units, id),
                  ];
                  if (units.isNotEmpty) _lookAtUnits(units.first.position, units);
                },
                onCancelMarch: runner.cancelMarch,
                onCancelAllMarches: runner.cancelAllMarches,
                onStopHarvest: runner.clearHarvest,
                onStopWall: (id) => plans.clear(id),
                onGarrison: overview.garrison.isEmpty
                    ? null
                    : () {
                        close();
                        ref.read(gameControllerProvider).jumpToFirstCity();
                      },
                onUpgrade: state.isCurrentPlayerHuman && !state.isGameOver && !ref.watch(turnRunningProvider)
                    ? (need) {
                        final controller = ref.read(gameControllerProvider);
                        var done = 0;
                        for (final id in need.unitIds) {
                          if (controller.dispatch(UpgradeUnit(state.currentPlayerId, id)).ok) done++;
                        }
                        if (done > 0) _say(context.t('gameScreenArmy:upgraded', count: done));
                      }
                    : null,
                onGuard: (need) async {
                  final id = need.guardId;
                  final unit = id == null ? null : GameState.unitById(state.units, id);
                  if (unit == null) return;
                  final city = CityArea.of(state).cityAt(need.focus);
                  final cityName = city == null ? tileText(need.focus) : CityArea.of(state).nameOf(city.id);
                  final when = need.guardRounds == 0
                      ? context.t('gameScreenArmy:guardThisTurn')
                      : need.guardRounds == 1
                          ? context.t('gameScreenArmy:guardNextTurn')
                          : context.t('gameScreenArmy:guardTurns', args: {'count': '${need.guardRounds}'});
                  // The enemy moves before the guard's next turn.
                  final late = need.guardRounds != 0;
                  final yes = await showDialog<bool>(
                    context: _dialogContext,
                    builder: (c) => AlertDialog(
                      key: const ValueKey('guard-dialog'),
                      title: Text(c.t('gameScreenArmy:guardTitle', args: {'name': unit.type.nameIn(c), 'city': cityName})),
                      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.t('gameScreenArmy:guardBody', args: {
                          'name': unit.type.nameIn(c),
                          'distance': unit.position.manhattanDistance(need.focus),
                          'when': when,
                        })),
                        if (late) ...[
                          const SizedBox(height: 12),
                          Row(children: [
                            Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFFFB020)),
                            SizedBox(width: 6),
                            Expanded(
                                child: Text(c.t('gameScreenArmy:enemyFirst'),
                                    style: TextStyle(color: Color(0xFFFFB020), fontWeight: FontWeight.w700))),
                          ]),
                        ],
                      ]),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(c.t('common:cancel'))),
                        FilledButton(
                            key: const ValueKey('guard-confirm'),
                            onPressed: () => Navigator.of(c).pop(true),
                            child: Text(c.t('gameScreenArmy:send'))),
                      ],
                    ),
                  );
                  if (yes != true || !mounted) return;
                  close();
                  final now = ref.read(gameStateProvider);
                  if (need.guardRounds == 0) {
                    ref.read(gameControllerProvider).dispatch(MoveUnit(now.currentPlayerId, unit.id, need.focus));
                  } else {
                    // Walk as far as it can now, the rest as a march.
                    final route = PathFinder.path(now, unit, need.focus, maxNodes: 3000);
                    final end = route == null || MovementRules.fitsNow(now, unit, route)
                        ? null
                        : MovementRules.legEnd(now, unit, route);
                    if (end != null) {
                      ref.read(gameControllerProvider).dispatch(MoveUnit(now.currentPlayerId, unit.id, end));
                    }
                    final text =
                        TravelButton.sendTo(ref.read(autoHarvestProvider), ref.read(gameStateProvider), unit.id, need.focus);
                    if (text != null) _say(text);
                  }
                },
                onClose: close,
              );
            }),
          ),
        ),
      ),
    );
  }

  List<MarchRow> _marchRows(GameState state, AutoHarvestRunner runner) {
    final rows = <MarchRow>[];
    for (final e in runner.marches.entries) {
      final units = [
        for (final id in e.value)
          ?GameState.unitById(state.units, id),
      ];
      final goal = runner.marchGoal(e.key);
      if (units.isEmpty || goal == null) continue;
      rows.add(MarchRow(e.key, armyName(units, state), goal,
          turnsLeft: runner.marchRoute(state, e.key)?.turns, stopped: runner.stopOf(e.key)?.reason));
    }
    // Stopped first: they wait for the player.
    rows.sort((a, b) => (a.stopped == null ? 1 : 0) - (b.stopped == null ? 1 : 0));
    return rows;
  }

  /// Moves the view to [at] and selects the largest troop of [units] there.
  void _lookAtUnits(Position at, List<Unit> units) {
    _lookAtSelected(at);
    final here = [for (final u in units) if (u.position == at) u];
    final kinds = <UnitType, int>{};
    for (final u in here.isEmpty ? units : here) {
      kinds[u.type] = (kinds[u.type] ?? 0) + 1;
    }
    if (kinds.isEmpty) return;
    final type = kinds.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    _selectTroop(here.isEmpty ? units.first.position : at, type);
  }

  /// Shows the [i]th thing that needs the player: the view goes there and
  /// its troop is selected; the strip over the map steps on to the next.
  void _focusNeed(int i) {
    final state = ref.read(gameStateProvider);
    if (!state.isCurrentPlayerHuman) return;
    final needs = _armyOverview(state).needs;
    if (needs.isEmpty) {
      _update(() {
        _needIndex = -1;
        _needKey = null;
      });
      return;
    }
    final index = i % needs.length;
    final need = needs[index];
    _update(() {
      _needIndex = index;
      _needKey = _keyOf(need);
    });
    _lookAtSelected(need.focus);
    _selectTroop(need.focus, need.focusType);
  }

  /// Which need this is, also after some of its units moved.
  static String _keyOf(ArmyNeed need) =>
      '${need.kind.name}:${need.group ?? (need.unitIds.isEmpty ? need.focus : need.unitIds.reduce((a, b) => a.compareTo(b) <= 0 ? a : b))}';

  /// Where the need looked at last is now; when it is solved, the one that
  /// took its place.
  int _needAt(List<ArmyNeed> needs) {
    final at = needs.indexWhere((n) => _keyOf(n) == _needKey);
    return at >= 0 ? at : _needIndex.clamp(0, needs.length - 1);
  }

  /// N or the strip's arrow: the next thing that needs the player.
  void _nextNeed() {
    final state = ref.read(gameStateProvider);
    if (!state.isCurrentPlayerHuman) return;
    if (_needIndex < 0) return _focusNeed(0);
    final needs = _armyOverview(state).needs;
    if (needs.isEmpty) return _focusNeed(0);
    final at = needs.indexWhere((n) => _keyOf(n) == _needKey);
    // Solved: the next one has moved up into its place.
    _focusNeed(at >= 0 ? at + 1 : _needIndex);
  }

  /// Over the map: the thing that needs the player being looked at.
  Widget? _armyBanner(GameState state) {
    if (_needIndex < 0 || !state.isCurrentPlayerHuman) return null;
    final needs = _armyOverview(state).needs;
    if (needs.isEmpty) return null;
    final index = _needAt(needs);
    final need = needs[index];
    return NeedStrip(
      title: need.title,
      detail: need.detail,
      danger: need.kind == ArmyNeedKind.front || need.kind == ArmyNeedKind.march,
      index: index,
      count: needs.length,
      onNext: _nextNeed,
      onClose: () => _update(() {
        _needIndex = -1;
        _needKey = null;
      }),
    );
  }

  // Marches ---------------------------------------------------------------------

  /// A tap beyond what the selected troop reaches this turn: offers a march
  /// there. False when the troop cannot march there.
  bool _offerMarch(GameState state, Troop troop, List<Unit> chosen, Position target) {
    final marching = [for (final u in chosen) if (MarchService.supports(state, u)) u];
    final lead = MarchService.pacer(marching, state: state) ?? marching.firstOrNull;
    if (lead == null || !state.map.isValidPosition(target)) return false;
    final goal = MarchService.destinationFor(state, lead, target, lead.position);
    if (goal == null || goal == lead.position) return false;
    // A way over land at peace with the player is still offered: the march then starts with the war question.
    final refused = AutoTravelService.check(state, lead, goal);
    if (refused != null && AutoTravelService.warOwnersAfter(refused, state, marching, goal).isEmpty) return false;
    // Only idle fighters go along: workers and units with an order stay.
    final runner = ref.read(autoHarvestProvider);
    final plans = ref.read(blueprintProvider).plans;
    final others = [
      for (final t in Troop.allAt(state, troop.at, state.currentPlayerId))
        if (t.type != troop.type)
          for (final u in t.units)
            if (u.isCombatUnit &&
                !runner.hasOrder(u.id) &&
                !plans.containsKey(u.id) &&
                MarchService.supports(state, u) &&
                AutoTravelService.canStandOn(state, u, goal))
              u.id,
    ];
    _draftRoutes.clear();
    _update(() {
      _troopAttack = null;
      _troopMove = null;
      _march = _MarchDraft([for (final u in marching) u.id], others, target);
    });
    return true;
  }

  /// Waits for the player to tap where [unitIds] march.
  void _startMarchPick(List<String> unitIds) {
    if (unitIds.isEmpty) return;
    _update(() {
      _dropGroup();
      _marchPick = unitIds;
      _march = null;
      _needIndex = -1;
    });
  }

  /// While a march target is chosen: prepares the march to [position]. False
  /// when nothing waits.
  bool _pickMarchTarget(Position position) {
    final pick = _marchPick;
    if (pick == null) return false;
    final state = ref.read(gameStateProvider);
    final units = [
      for (final id in pick)
        if (GameState.unitById(state.units, id) case final u? when u.ownerID == state.currentPlayerId) u,
    ];
    final lead = MarchService.pacer(units, state: state) ?? units.firstOrNull;
    final goal = lead == null ? null : MarchService.destinationFor(state, lead, position, lead.position);
    if (goal == null) {
      _say(lead == null ? context.t('gameScreenArmy:unitsGone') : context.t('gameScreenArmy:cannotMarchTile'));
      if (lead == null) _update(() => _marchPick = null);
      return true;
    }
    _draftRoutes.clear();
    _update(() {
      _marchPick = null;
      _march = _MarchDraft([for (final u in units) u.id], const [], position);
    });
    return true;
  }

  /// A tap on a tile that is out of reach only because of a border while a unit or a troop is selected: asks whether to declare
  /// war on the owners of the land in the way, and on yes declares it and sends the unit or the troop there. False when the tap
  /// is no such order (the other taps go on).
  bool _crossBorderTapped(Position position) {
    final state = ref.read(gameStateProvider);
    final selection = ref.read(resolvedSelectionProvider);
    final troop = _activeTroop(state, selection);
    final focus = _troop;
    final asTroop = troop != null && focus != null;
    final chosen = asTroop ? troop.chosen(focus.count) : [?selection.selectedUnit];
    final order = BorderPrompt.orderFor(state, chosen, position);
    if (order == null) return false;
    unawaited(_crossBorder(state, chosen, position, order.owners, asTroop: asTroop));
    return true;
  }

  /// The offer of a right of passage to [owner] (the other way over a border): sent as a proposal, answered in their turn. [asked]:
  /// the game the question was asked in; when it has moved on since, nothing is sent.
  void _offerPassage(GameState asked, String owner) {
    if (!mounted) return;
    final now = ref.read(gameStateProvider);
    final me = asked.currentPlayerId;
    if (now.currentPlayerId != me || now.turn != asked.turn) {
      _say(context.t('gameScreenArmy:situationNothingOffered'));
      return;
    }
    final name = playerNameIn(now, owner);
    final result = ref.read(gameControllerProvider).dispatch(Propose(me, owner, ProposalKind.deal, BorderPrompt.passageTerms));
    _say(result.ok
        ? context.t('gameScreenArmy:passageOffered', args: {'name': name, 'rounds': DealRules.passageRounds})
        : result.error == ActionError.alreadyProposed
            ? context.t('gameScreenArmy:offerOpen', args: {'name': name})
            : context.t('gameScreenArmy:offerFailed'));
  }

  /// The covert move of the units [chosen] to [position] (the answer "Go covert" of the border question): `MoveUnit(covert: true)` for each, no war.
  /// When the game has moved on since the question, nothing is sent.
  void _goCovert(GameState asked, List<Unit> chosen, Position position) {
    if (!mounted) return;
    final now = ref.read(gameStateProvider);
    final me = asked.currentPlayerId;
    if (now.currentPlayerId != me || now.turn != asked.turn) {
      _say(context.t('gameScreenArmy:situationNothingSent'));
      return;
    }
    var moved = 0;
    for (final u in chosen) {
      if (ref.read(gameControllerProvider).dispatch(MoveUnit(me, u.id, position, covert: true)).ok) moved++;
    }
    _say(moved == chosen.length
        ? context.t('gameScreenArmy:covertNoWar')
        : moved == 0
            ? context.t('gameScreenArmy:covertRefused')
            : context.t('gameScreenArmy:covertSome', args: {'moved': moved, 'total': chosen.length}));
  }

  /// The question, then the wars and the move. After the answer the game is looked at again: when it moved on while the dialog
  /// was open, nothing is declared.
  Future<void> _crossBorder(GameState asked, List<Unit> chosen, Position position, Set<String> owners, {required bool asTroop}) async {
    // A stealth unit may go over the closed land without a war (the covert move, arsenal concept 6.2.3).
    final covert = BorderPrompt.covertFor(asked, chosen, position);
    final declared = await _declareForOrder(asked, owners, position,
        units: chosen.length,
        covert: covert,
        onCovert: covert == null ? null : () => _goCovert(asked, chosen, position),
        needs: (now) => BorderPrompt.orderFor(now, [for (final u in chosen) ?GameState.unitById(now.units, u.id)], position)?.owners ?? const {});
    if (!declared || !mounted) return;
    if (asTroop) {
      if (_moveTroop(position) == 0) _say(context.t('gameScreenArmy:warTroopNotThere'));
    } else {
      // The ordinary tap: attack, board or move, as the rules allow it now.
      ref.read(gameControllerProvider).selectTile(position);
    }
  }

  /// The war question of an order that needs a war with [owners] to get to [at] ([units]: how many units go): the bubble beside the
  /// tile, a ring on it meanwhile, and on yes the war on each owner (all or none). [needs] says what the same order needs in the game
  /// of now: the game may have moved on while the question was open, and a war is declared only for the very same owners. [onNo] is
  /// told to the player on a no (not when the offer of a right of passage was the answer: that says its own). True when the war is
  /// declared and the order may go on; false on a no, when the game changed, when a question is open already (a second tap meanwhile
  /// is ignored), or when a declaration failed (it says so).
  Future<bool> _declareForOrder(GameState asked, Set<String> owners, Position at,
      {required int units,
      required Set<String> Function(GameState now) needs,
      String? onNo,
      ({String label, String hint})? covert,
      VoidCallback? onCovert}) async {
    if (_asking) return false;
    _asking = true;
    try {
      final anchor = ref.read(gameMapControllerProvider)?.screenOf?.call(at);
      final ringBefore = _focusTarget;
      if (mounted) _update(() => _focusTarget = at);
      var offered = false;
      final yes = await BorderPrompt.ask(_dialogContext, ref, asked, owners, units: units, anchor: anchor, onOffer: (owner) {
        offered = true;
        _offerPassage(asked, owner);
      }, covert: covert, onCovert: onCovert == null
          ? null
          : () {
              offered = true;
              onCovert();
            });
      if (mounted && _focusTarget == at) _update(() => _focusTarget = ringBefore);
      if (!mounted) return false;
      if (!yes) {
        if (!offered && onNo != null) _say(onNo);
        return false;
      }
      final now = ref.read(gameStateProvider);
      final me = asked.currentPlayerId;
      final again = now.currentPlayerId == me && now.turn == asked.turn ? needs(now) : const <String>{};
      if (again.length != owners.length || !again.containsAll(owners)) {
        _say(context.t('gameScreenArmy:situationNothingDeclared'));
        return false;
      }
      String name(String id) => playerNameIn(now, id);
      final result = BorderPrompt.declare(now, me, owners, ref.read(gameControllerProvider).dispatch);
      final failed = result.failed;
      if (failed == null) return true;
      _say(result.declared.isEmpty
          ? context.t('gameScreenArmy:warFailed', args: {'name': name(failed)})
          : context.t('gameScreenArmy:warPartly', args: {
              'declared': result.declared.map(name).join(context.t('gameScreenArmy:and')),
              'failed': name(failed)}));
      return false;
    } finally {
      _asking = false;
    }
  }

  /// Whom the trip of [unit] to [goal] would have to declare war on (empty: no war question).
  Set<String> _travelOwners(GameState state, Unit unit, Position goal) {
    final refused = AutoTravelService.check(state, unit, goal);
    final owners = {...AutoTravelService.warOwnersAfter(refused, state, [unit], goal)};
    // A building behind a closed border that no way leads into (a tower): its owner is asked about all the same.
    final at = state.getBuildingAt(goal);
    if (refused == TravelRefusal.closedLand && at != null && DiplomacyRules.declareWarError(state, unit.ownerID, at.ownerID) == null) {
      owners.add(at.ownerID);
    }
    return owners;
  }

  /// An order for a trip of [unit] to [goal] whose way leads over the land of [owners]: asks the war question and, when the war is
  /// declared, goes on with [then] (the order as it would have been given at war). Nothing is declared by itself. The yes belongs to
  /// the order asked about: the unit must still be the one waiting for its destination.
  Future<void> _travelOverBorder(GameState asked, Unit unit, Position goal, Set<String> owners, VoidCallback then) async {
    bool stillWaiting() =>
        ref.read(travelPickProvider) == unit.id || ref.read(sendBuildDraftProvider)?.unitId == unit.id;
    final declared = await _declareForOrder(asked, owners, goal,
        units: 1,
        onNo: context.t('gameScreenArmy:noWarTapAnother'),
        needs: (now) => stillWaiting() && GameState.unitById(now.units, unit.id) != null
            ? _travelOwners(now, GameState.unitById(now.units, unit.id)!, goal)
            : const {});
    if (declared && mounted) then();
  }

  /// The units of the draft that still exist and are mine, the pace setter
  /// first, and where they would go.
  (List<Unit>, Unit, Position)? _marchPlan(GameState state, _MarchDraft draft) {
    final units = [
      for (final id in draft.marching)
        if (GameState.unitById(state.units, id) case final u?
            when u.ownerID == state.currentPlayerId && MarchService.supports(state, u))
          u,
    ];
    final lead = MarchService.pacer(units, state: state) ?? units.firstOrNull;
    if (lead == null || !state.isCurrentPlayerHuman) return null;
    final goal = MarchService.destinationFor(state, lead, draft.target, lead.position);
    if (goal == null) return null;
    return (units, lead, goal);
  }

  /// The way the march being prepared would take (for the map).
  TravelRoute? _marchDraftRoute(GameState state) {
    final draft = _march;
    if (draft == null) return null;
    final plan = _marchPlan(state, draft);
    if (plan == null) return null;
    final (units, lead, goal) = plan;
    return MarchService.together(state, units, () => AutoTravelService.plannedRoute(_known(state), lead, goal, _draftRoutes));
  }

  /// The card of the march being prepared.
  Widget? _marchCard(GameState state) {
    final draft = _march;
    if (draft == null) return null;
    final plan = _marchPlan(state, draft);
    if (plan == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_march, draft)) _update(() => _march = null);
      });
      return null;
    }
    final (units, lead, goal) = plan;
    final route = _marchDraftRoute(state);
    final turns = route?.turns;
    final others = [
      for (final id in draft.others)
        ?GameState.unitById(state.units, id),
    ];
    final kinds = <UnitType, int>{};
    for (final u in units) {
      kinds[u.type] = (kinds[u.type] ?? 0) + 1;
    }
    final type = kinds.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    // Onto a building the player knows of an enemy the units attack it, and the card says who does. Of a player at peace only where
    // the march asks about war with them first: beside a wall on the edge of their land nothing is asked, and nothing attacked.
    final borders = _marchBorders(state, draft, units, goal);
    var attackers = 0;
    final there = _known(state).getBuildingAt(draft.target);
    if (there != null &&
        there.ownerID != lead.ownerID &&
        (DiplomacyRules.atWar(state, lead.ownerID, there.ownerID) || (_marchOwners?.owners.contains(there.ownerID) ?? false))) {
      attackers = units.where((u) => AutoTravelService.canAssault(u, there)).length;
    }
    return MarchCard(
      attackers: attackers == 0 ? null : attackers,
      key: ValueKey('march-${draft.target}'),
      name: draft.group ? context.t('gather:marchName', count: units.length) : armyName(units, state),
      type: type,
      units: units.length,
      goal: goal,
      group: draft.group,
      notes: [
        if (draft.group && {for (final u in units) u.position}.length > 1) context.t('gather:allGather'),
        if (draft.stay > 0) context.t('gather:unreached', count: draft.stay),
      ],
      staging: goal != draft.target,
      turns: turns,
      arrives: turns == null ? null : state.turn + turns - (lead.canAct ? 1 : 0),
      others: others.isEmpty ? null : armyName(others, state),
      together: draft.together,
      onTogether: (on) => _update(() {
        _march = draft.withTogether(on);
        _draftRoutes.clear();
      }),
      onCancel: () => _update(() {
        _march = null;
        _draftRoutes.clear();
      }),
      borders: borders,
      onMarch: () => unawaited(_giveMarch(draft)),
    );
  }

  /// The names of the players at peace whose land the march of [draft] (all of [units]) leads over, for its card (null: no border is in
  /// the way). Asked once for the draft and the diplomacy: the card is built often and the search is not cheap.
  String? _marchBorders(GameState state, _MarchDraft draft, List<Unit> units, Position goal) {
    final kept = _marchOwners;
    final owners = kept != null && identical(kept.draft, draft) && identical(kept.diplomacy, state.diplomacy)
        ? kept.owners
        : AutoTravelService.warOwners(state, units, goal);
    _marchOwners = (draft: draft, diplomacy: state.diplomacy, owners: owners);
    return owners.isEmpty ? null : _namesOf(state, owners);
  }

  /// The names of [owners], "Rival 1 and Rival 2".
  String _namesOf(GameState state, Set<String> owners) =>
      ([...owners]..sort()).map((id) => playerNameIn(state, id)).join(context.t('gameScreenArmy:and'));

  /// Gives the march: the units start at once with the actions they have. A way over the land of players at peace starts with the war
  /// question (the card stays while it is asked, and when it is answered with no).
  Future<void> _giveMarch(_MarchDraft draft) async {
    var state = ref.read(gameStateProvider);
    var plan = _marchPlan(state, draft);
    if (plan != null) {
      final (units, _, goal) = plan;
      final owners = AutoTravelService.warOwners(state, units, goal);
      if (owners.isNotEmpty) {
        final declared = await _declareForOrder(state, owners, goal,
            units: units.length,
            needs: (now) {
              final again = _marchPlan(now, draft);
              return again == null ? const {} : AutoTravelService.warOwners(now, again.$1, again.$3);
            });
        if (!declared || !mounted) return;
        state = ref.read(gameStateProvider);
        plan = _marchPlan(state, draft);
        if (plan == null) _say(context.t('gameScreenArmy:warMarchNotStart'));
      }
    }
    _update(() {
      _march = null;
      // (the march is the group's order: it ends the gathering, its lead stays selected and shows the march)
      if (draft.group && plan != null) _dropGroup();
    });
    _draftRoutes.clear();
    if (plan == null) return;
    final (units, _, _) = plan;
    final runner = ref.read(autoHarvestProvider);
    final result = runner.setMarch([for (final u in units) u.id], draft.target);
    final group = result.group;
    final name = armyName(units, state);
    if (result.attacking.isNotEmpty) {
      // A wait is what the player has to hear; else who goes, and how many stay behind.
      if (runner.attackWaits(result.attacking) case final waits?) {
        _troopNotice(waits);
        return;
      }
      final now = ref.read(gameStateProvider);
      var turns = 0;
      for (final id in result.attacking) {
        final unit = GameState.unitById(now.units, id);
        final left = unit == null || !runner.hasOrder(id) ? null : runner.travelTurns(now, unit);
        if (left != null && left > turns) turns = left;
      }
      final building = runner.asKnown(now).getBuildingAt(result.destination!);
      final stay = units.length - result.attacking.length;
      // Struck at once with all of them: what it did has been told.
      if (building == null || turns == 0 && stay == 0) return;
      final going = armyName([for (final u in units) if (result.attacking.contains(u.id)) u], state);
      final args = {'name': going, 'building': building.type.nameIn(context)};
      final text = turns == 0
          ? context.t('travelOrders:attackNow', args: args)
          : context.t('travelOrders:attackIn', count: turns, args: args);
      _troopNotice(stay == 0
          ? text
          : '${text.substring(0, text.length - 1)}${context.t('gameScreenArmy:someCannotGo', args: {'count': stay})}.');
      return;
    }
    if (group == null) {
      _troopNotice(result.refused == null
          ? context.t('gameScreenArmy:cannotMarchThere')
          : TravelButton.refusalText(name, result.refused!));
      return;
    }
    final now = ref.read(gameStateProvider);
    final members = runner.marches[group] ?? const <String>[];
    final goal = result.destination!;
    final left = result.units < units.length
        ? context.t('gameScreenArmy:someCannotGo', args: {'count': units.length - result.units})
        : '';
    if (members.isEmpty) {
      _troopNotice(context.t('gameScreenArmy:arrivedAt', args: {'name': name, 'place': tileText(goal), 'left': left}));
    } else if (runner.stopOf(group) case final stop?) {
      _troopNotice(context.t('gameScreenArmy:stopped', args: {'text': stop.text, 'left': left}));
    } else {
      final turns = runner.marchRoute(now, group)?.turns;
      _troopNotice(context.t('gameScreenArmy:marchTo', args: {
        'name': name,
        'place': tileText(goal),
        'about': turns == null ? '' : context.t('gameScreenArmy:aboutTurns', count: turns),
        'left': left,
      }));
    }
    // The troop stays selected where it went.
    final first = GameState.unitById(now.units, members.firstOrNull ?? units.first.id);
    if (first != null) _refocusTroop(first.position, first.type, null);
  }

  /// The march panel for a single selected unit (no troop) that marches.
  Widget? _unitMarchPanel(GameState state, Unit? unit) {
    // A march set aside for one unit comes back once that unit is no longer
    // the one selected.
    if (_marchAsideFor != null && unit?.id != _marchAsideFor) {
      _marchAside = null;
      _marchAsideFor = null;
    }
    if (unit == null || unit.ownerID != state.currentPlayerId || !state.isCurrentPlayerHuman) return null;
    final group = ref.read(autoHarvestProvider).marchOf(unit.id);
    if (group == null) return null;
    return _marchPanel(state, Troop.of(state, unit.position, unit.type, state.currentPlayerId),
        march: group, unitId: unit.id);
  }

  /// The panel of a selected troop that marches (null: it does not, or the
  /// player set it aside to plan an attack).
  ///
  /// [march] is the march of the selected unit; without it, the troop's
  /// lead's march (or else that of any unit of the troop). For a single unit
  /// ([unitId]) the panel set aside comes back once another unit was selected.
  Widget? _marchPanel(GameState state, Troop troop, {String? march, String? unitId}) {
    final runner = ref.read(autoHarvestProvider);
    final lead = troop.lead;
    final group = march ??
        (lead == null ? null : runner.marchOf(lead.id)) ??
        troop.units.map((u) => runner.marchOf(u.id)).whereType<String>().firstOrNull;
    if (group == null) return null;
    if (group == _marchAside && (unitId == null || unitId == _marchAsideFor)) return null;
    final goal = runner.marchGoal(group);
    if (goal == null) return null;
    final members = [
      for (final id in runner.marches[group] ?? const <String>[])
        ?GameState.unitById(state.units, id),
    ];
    final kinds = {for (final u in members) u.type};
    final pacer = MarchService.pacer(members, state: state);
    return MarchPanel(
      key: ValueKey('marching-$group'),
      name: armyName(members, state),
      type: troop.type,
      goal: goal,
      turnsLeft: runner.marchRoute(state, group)?.turns,
      pace: kinds.length > 1 && pacer != null
          ? context.t('gameScreenArmy:pace', count: pacer.maxActions, args: {'troop': nameOfUnits(context, state, pacer.type, [pacer], count: 2)})
          : null,
      stopped: runner.stopOf(group)?.reason,
      onStop: () {
        runner.cancelMarch(group);
        _troopNotice(context.t('gameScreenArmy:marchEnded'));
      },
      onNewTarget: () => _startMarchPick([for (final u in members) u.id]),
      onPlanAttack: () => _update(() {
        _marchAside = group;
        _marchAsideFor = unitId;
      }),
      onGoOn: () {
        runner.goOn(group);
        final stop = runner.stopOf(group);
        _troopNotice(stop != null ? stop.text : context.t('gameScreenArmy:marchOn'));
      },
      onClose: () {
        _update(() => _troop = null);
        ref.read(gameControllerProvider).clearSelection();
      },
    );
  }
}
