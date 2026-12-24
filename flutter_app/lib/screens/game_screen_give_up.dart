part of 'game_screen.dart';

/// Giving up (see [SurrenderRules]): from the box of the countdown with its ways out, or from the More window.
extension _GiveUpFlow on _GameScreenState {
  /// How near the old capital the holder's fighters count as "there".
  static const int _there = 3;

  /// The ways out of the countdown against the player at the screen.
  Future<void> _giveUpOptions() async {
    final state = ref.read(gameStateProvider);
    final me = state.currentPlayerId;
    final claim = CapitalRules.claimOf(state, me);
    final city = state.buildings.where((b) => b.id == claim?.cityId).firstOrNull;
    if (claim == null || city == null) return;
    final theirs = _known(state)
        .units
        .where((u) => u.ownerID == claim.holder && u.isCombatUnit && u.position.manhattanDistance(city.position) <= _there)
        .length;
    final mine = state.units.where((u) => u.ownerID == me && u.isCombatUnit).length;
    final choice = await GiveUpSheets.options(_dialogContext, state: state, claim: claim, theirs: theirs, mine: mine);
    if (!mounted || choice == null) return;
    switch (choice) {
      case GiveUpChoice.showCity:
        _gameMapController.jumpToPosition?.call(city.position);
      case GiveUpChoice.chooseCapital:
        final picked = await GiveUpSheets.chooseCity(_dialogContext, ref.read(gameStateProvider), me);
        if (picked != null && mounted) await _moveCapital(ref.read(gameStateProvider), picked);
      case GiveUpChoice.giveUp:
        await _giveUp();
    }
  }

  /// Asks, then gives up.
  Future<void> _giveUp() async {
    var state = ref.read(gameStateProvider);
    final me = state.currentPlayerId;
    if (!SurrenderRules.canGiveUp(state, me)) return;
    if (!await GiveUpSheets.confirm(_dialogContext, state, me) || !mounted) return;
    // What the computer plays on its own stops here: the rounds that run, and, with others at the screen, the turn of
    // the next one.
    final runner = ref.read(modeRunnerProvider);
    if (runner.isFull) runner.takeOver(ControlMode.manual);
    // A round that is under way takes no command: it is let finish.
    while (ref.read(turnRunningProvider)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
    }
    state = ref.read(gameStateProvider);
    if (!SurrenderRules.canGiveUp(state, me)) return;
    final alone = SurrenderRules.others(state, me).isEmpty;
    final heir = SurrenderRules.heir(state, me);
    String nameOf(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final undo = ref.read(giveUpUndoProvider.notifier);
    // Set before the command: the end screen asks for it.
    if (alone) undo.state = state;
    if (!ref.read(gameControllerProvider).dispatch(GiveUp(me)).ok) {
      undo.state = null;
      return;
    }
    if (!alone) {
      _say(heir == null
          ? context.t('giveUp:goneComputer', args: {'name': nameOf(me)})
          : context.t('giveUp:goneHeir', args: {'name': nameOf(me), 'holder': nameOf(heir)}));
    }
  }

  /// "Undo giving up" on the end screen [route]: the game as it was, and the recording without the command.
  void _undoGiveUp(BuildContext route) {
    final before = ref.read(giveUpUndoProvider);
    if (before == null) return;
    Navigator.of(route).pop();
    ref.read(giveUpUndoProvider.notifier).state = null;
    GameRecorder.active?.takeBack(GiveUp(before.currentPlayerId));
    _finishedSaved = false;
    ref.read(gameStateProvider.notifier).updateState(before);
  }
}
