// ignore: deprecated_member_use
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/developer_mode.dart';
import '../../services/autopilot/hub_provider.dart';
import '../../l10n/app_texts.dart';
import '../../ui_scene/map_style.dart';
import '../../ui_scene/quality/map_quality.dart';
import 'mode_chip.dart' show areasOn;
import '../../services/autopilot/hub_settings.dart' show ControlMode;
import 'hud_style.dart';
import 'hud_window.dart';
import 'more_pages.dart';
import 'report_page.dart';
import 'save_load_3d.dart';
import '../../services/music/music_director.dart';
import '../../widgets/music_window.dart';
import '../../l10n/player_names.dart';

/// The doors of the bottom bar.
enum HudDoor { empire, research, diplomacy, more }

/// Lets every window show the bottom bar too: the HUD that owns the bar
/// registers how to build it, a [HudPageFrame] around a window asks for it.
/// With no HUD (a test of a single window) the frame shows the window alone.
class HudNavHost extends ChangeNotifier {
  static final HudNavHost instance = HudNavHost();

  final List<_Owner> _owners = [];

  /// Builds the bar for a window whose door is [active] (null: none).
  Widget Function(BuildContext context, HudDoor? active)? get bar => _owners.isEmpty ? null : _owners.last.bar;

  /// Closes every window that stands over the map.
  VoidCallback? get closePages => _owners.isEmpty ? null : _owners.last.closePages;

  /// The newest HUD owns the bar; when it goes, the one before it gets it back.
  void attach(Object owner, {required Widget Function(BuildContext, HudDoor?) bar, required VoidCallback closePages}) {
    _owners.removeWhere((o) => identical(o.owner, owner));
    _owners.add(_Owner(owner, bar, closePages));
    _notifyLater();
  }

  void detach(Object owner) {
    final before = _owners.length;
    _owners.removeWhere((o) => identical(o.owner, owner));
    if (_owners.length != before) _notifyLater();
  }

  /// The game changed: windows rebuild their bar (badges, the round number).
  void refresh() => _notifyLater();

  // A HUD attaches while the tree is built and detaches while it is torn down:
  // the windows listening must not be marked then.
  bool _pending = false;
  void _notifyLater() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}

class _Owner {
  final Object owner;
  final Widget Function(BuildContext, HudDoor?) bar;
  final VoidCallback closePages;
  const _Owner(this.owner, this.bar, this.closePages);
}

/// A window with the bottom bar under it: the window gets the room above the
/// bar, the bar stays where it always is and keeps working.
class HudPageFrame extends StatelessWidget {
  final HudDoor? active;
  final Widget child;

  const HudPageFrame({super.key, required this.child, this.active});

  @override
  Widget build(BuildContext context) {
    final host = HudNavHost.instance;
    return AnimatedBuilder(
      animation: host,
      builder: (context, _) {
        final bar = host.bar;
        if (bar == null) return child;
        final bottom = MediaQuery.paddingOf(context).bottom;
        final rail = HudBar.useRail(context);
        return Stack(children: [
          Positioned.fill(
            left: rail ? HudBar.railWidth : 0,
            bottom: rail ? 0 : HudBar.height + bottom,
            child: MediaQuery.removePadding(context: context, removeBottom: !rail, child: child),
          ),
          if (rail)
            Positioned(
                left: 0,
                top: HudBar.railTop(context),
                bottom: 0,
                child: Material(type: MaterialType.transparency, child: bar(context, active)))
          else
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Material(type: MaterialType.transparency, child: bar(context, active))),
        ]);
      },
    );
  }
}

/// The bar at the bottom of the map: four doors (Empire, Research, Diplomacy,
/// More) and the round button in the middle. It never moves and is never
/// covered; the panels of the map stand above it.
class HudBar extends StatelessWidget {
  /// The bar's height without the safe area.
  static const double height = 76;

  /// The width of the rail that stands in the bar's place on a big screen.
  static const double railWidth = 88;

  /// How much further down than usual the top bar of the game ends (see `GameHud3D.topDrop`). Set by the game's HUD, so
  /// that the rail of a window opened over it stands where the game's does.
  static double topDrop = 0;

  /// Where the rail starts from the top (under the top bar).
  static double railTop(BuildContext context) => 60 + topDrop + MediaQuery.paddingOf(context).top;

  /// A big screen (a desktop window, a tablet held wide) has the rail at the
  /// left instead of the bar at the bottom; a phone, also held sideways, the bar.
  static bool useRail(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 900 && size.height >= 560;
  }

  final GameState state;
  final VoidCallback? onEmpire;
  final VoidCallback onResearch;
  final VoidCallback? onDiplomacy;
  final VoidCallback? onMore;

  /// The door whose window is open (it is lit).
  final HudDoor? active;

  /// Marks the bar's own area for the map's cover rectangles.
  final Key? coverKey;

  /// The round button (it has its own badge, pulse and states).
  final Widget endTurn;

  /// A number on the More door (the round report), 0 or null: none.
  final int? moreBadge;

  const HudBar({
    super.key,
    required this.state,
    required this.onEmpire,
    required this.onResearch,
    required this.onDiplomacy,
    required this.onMore,
    required this.endTurn,
    this.moreBadge,
    this.coverKey,
    this.active,
  });

  /// [ScoreService.getPlayerRanking], kept per state: the bar is built many times for one, and a big game has some thousand
  /// buildings for each of dozens of countries to be counted.
  static List<MapEntry<String, int>> _rankingOf(GameState state) => _rankings[state] ??= () {
        // Counted for all countries in one pass over the buildings; the ranking then finds each of them counted.
        StatsService.ofEach(state, [
          for (final p in state.playerManager.allPlayers)
            if (!state.isEliminated(p.id)) p.id,
        ]);
        return ScoreService.getPlayerRanking(state);
      }();

  static final Expando<List<MapEntry<String, int>>> _rankings = Expando();

  @override
  Widget build(BuildContext context) {
    final me = state.currentPlayerId;
    final offers = state.diplomacy.proposals.where((p) => p.to == me).length;
    // Whom I am at war with is shown on the door itself, so a war is not
    // forgotten once the diplomacy window is closed.
    final enemies = [
      for (final p in state.playerManager.activePlayers)
        if (p.id != me && !state.isEliminated(p.id) && DiplomacyRules.atWar(state, me, p.id)) playerNameIn(state, p.id),
    ];
    final war = enemies.isEmpty ? '' : context.t('hudNav:atWarWith', args: {'names': enemies.join(', ')});
    final noResearch = state.researchOf(me).active.isEmpty;
    // Where I stand, in the tooltip of the Empire door (the list itself is in the Empire).
    final ranking = _rankingOf(state);
    final place = 1 + ranking.where((e) => e.key != me && e.value > (ranking.where((x) => x.key == me).firstOrNull?.value ?? 0)).length;
    final rank = ranking.length > 1 ? context.t('hudNav:rank', args: {'place': place, 'total': ranking.length}) : '';
    final rail = useRail(context);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final empire = _Door(
      key: const ValueKey('barEmpire'),
      icon: Icons.account_balance_outlined,
      label: context.t('hudNav:empire'),
      tooltip: HudStyle.withKey(context, context.t('hudNav:empireTip', args: {'rank': rank}), 'S'),
      onTap: onEmpire,
      lit: active == HudDoor.empire,
      // My place by score, while there is still something to win.
      tag: ranking.length > 1 &&
              !state.isGameOver &&
              state.scenario?.objectives == null &&
              ranking.any((e) => e.key == me)
          ? '#$place'
          : null,
      rail: rail,
    );
    final research = _Door(
      key: const ValueKey('researchColumnButton'),
      icon: Icons.science_outlined,
      label: context.t('hudNav:research'),
      tooltip: HudStyle.withKey(context, context.t('hudNav:research'), 'R'),
      onTap: onResearch,
      highlight: noResearch,
      dot: noResearch,
      lit: active == HudDoor.research,
      rail: rail,
    );
    final diplomacy = _Door(
      key: const ValueKey('diplomacyButton'),
      icon: Icons.handshake_outlined,
      label: context.t('hudNav:diplomacy'),
      tooltip: offers > 0
          ? '${HudStyle.withKey(context, context.t('hudNav:diplomacy'), 'D')}${context.t('hudNav:offers', args: {'offers': offers, 'war': war})}'
          : '${HudStyle.withKey(context, context.t('hudNav:diplomacy'), 'D')}$war',
      onTap: onDiplomacy,
      highlight: offers > 0,
      count: offers > 0 ? offers : null,
      alarm: enemies.isNotEmpty,
      lit: active == HudDoor.diplomacy,
      badgeKey: const ValueKey('diplomacyBadge'),
      rail: rail,
    );
    final more = _Door(
      key: const ValueKey('barMore'),
      icon: Icons.apps,
      label: context.t('common:more'),
      tooltip: context.t('hudNav:moreTip'),
      onTap: onMore,
      count: (moreBadge ?? 0) > 0 ? moreBadge : null,
      lit: active == HudDoor.more,
      rail: rail,
    );
    if (rail) {
      return KeyedSubtree(
        key: coverKey,
        child: Container(
          key: const ValueKey('hudBar'),
          width: railWidth,
          padding: EdgeInsets.only(bottom: bottom),
          decoration: const BoxDecoration(
            color: Color(0xF70E141D),
            border: Border(right: BorderSide(color: HudStyle.rim)),
          ),
          child: Column(children: [
            empire,
            research,
            diplomacy,
            more,
            const Spacer(),
            Padding(padding: const EdgeInsets.only(bottom: 14), child: endTurn),
          ]),
        ),
      );
    }
    final bar = Container(
      key: const ValueKey('hudBar'),
      height: height + bottom,
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: const Color(0xF70E141D),
        border: const Border(top: BorderSide(color: HudStyle.rim)),
        borderRadius: wide ? const BorderRadius.vertical(top: Radius.circular(20)) : null,
      ),
      child: Row(children: [
        Expanded(child: empire),
        Expanded(child: research),
        SizedBox(width: 88, child: Center(child: endTurn)),
        Expanded(child: diplomacy),
        Expanded(child: more),
      ]),
    );
    if (!wide) return KeyedSubtree(key: coverKey, child: bar);
    return Center(
        heightFactor: 1,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: KeyedSubtree(key: coverKey, child: bar)));
  }
}

class _Door extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final bool highlight;
  final bool alarm;
  final bool dot;
  final int? count;
  final Key? badgeKey;
  final bool lit;
  final bool rail;

  /// A small gold tag with a trophy over the door (my place), or null.
  final String? tag;

  const _Door({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.highlight = false,
    this.alarm = false,
    this.dot = false,
    this.count,
    this.badgeKey,
    this.lit = false,
    this.rail = false,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    final color = alarm ? HudStyle.bad : (highlight || lit ? HudStyle.gold : HudStyle.muted);
    return HudTooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: HudBar.height,
          width: rail ? HudBar.railWidth : null,
          decoration: lit
              ? BoxDecoration(
                  color: const Color(0x1FE3C27E),
                  border: rail
                      ? const Border(left: BorderSide(color: HudStyle.gold, width: 3))
                      : const Border(top: BorderSide(color: HudStyle.gold, width: 2)))
              : null,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 2),
              // One line, smaller if need be ("Diplomacy" with large text on a narrow phone).
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    maxLines: 1, softWrap: false, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ]),
            if (tag != null)
              Positioned(
                top: rail ? 3 : -5,
                right: rail ? 6 : 4,
                child: IgnorePointer(
                  child: Container(
                    key: const ValueKey('empirePlace'),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: HudStyle.gold, borderRadius: BorderRadius.circular(9)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.emoji_events, size: 11, color: Color(0xFF241A08)),
                      const SizedBox(width: 2),
                      Text(tag!,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
            if (count != null || dot || alarm)
              Positioned(
                top: 10,
                right: 14,
                child: IgnorePointer(
                  child: Container(
                    key: badgeKey,
                    constraints: BoxConstraints(minWidth: count == null ? 10 : 18, minHeight: count == null ? 10 : 18),
                    padding: EdgeInsets.symmetric(horizontal: count == null ? 0 : 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: alarm && count == null ? HudStyle.bad : HudStyle.gold,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: HudStyle.panelSolid, width: 1.5),
                    ),
                    child: count == null
                        ? null
                        : Text('$count',
                            style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A small button on the map (like "Defence"): with its label on a wide
/// screen, as an icon with a tooltip on a phone (where the row has no room).
class HudToolPill extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String? tooltip;
  final VoidCallback? onTap;
  final bool on;

  const HudToolPill({super.key, required this.icon, this.label, this.tooltip, required this.onTap, this.on = false});

  @override
  Widget build(BuildContext context) {
    final color = on ? HudStyle.gold : HudStyle.text;
    final pill = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          height: HudStyle.touch,
          constraints: const BoxConstraints(minWidth: HudStyle.touch),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
          decoration: HudStyle.box(radius: 22).copyWith(border: Border.all(color: on ? HudStyle.gold : HudStyle.rim, width: on ? 1.5 : 1)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: color),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(label!, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ]),
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}

/// What the More window needs from the game screen and the HUD.
class MoreMenuData {
  /// Runs a menu entry of the game screen: autosave, load_autosave, new_game,
  /// main_menu, switch_player, map_style, how_to_play,
  /// autopilot. (Save, load, the players, the AI difficulty and the recording are
  /// pages of the More window itself.)
  final void Function(String key) onAction;
  final bool canLeaveToMenu;

  /// Asked before a save chosen in the list replaces the running game (see [SaveLoad3D.beforeLoad]).
  final Future<bool> Function()? beforeLoad;

  /// The game is over: leaving it or starting another asks nothing.
  final bool over;

  /// Whether the player has a city to jump to.
  final bool hasCity;

  /// Whether the player at the screen has a settler for [onJumpToSettler] to go to.
  final bool hasSettler;

  /// Only "New game" works here (the small 3D entry point): the window shows just that.
  final bool limited;
  final VoidCallback onJumpToFirstCity;
  final VoidCallback onJumpToSettler;
  final VoidCallback? onJumpToEnemyHQ;
  final VoidCallback? onReport;
  final int? reportCount;
  final VoidCallback? onNeeds;
  final int needs;

  /// Asks whether to give the game up (see `SurrenderRules`); null: that is not possible now.
  final VoidCallback? onGiveUp;

  const MoreMenuData({
    required this.onAction,
    required this.canLeaveToMenu,
    this.beforeLoad,
    this.over = false,
    this.hasCity = true,
    this.hasSettler = true,
    this.limited = false,
    required this.onJumpToFirstCity,
    required this.onJumpToSettler,
    required this.onJumpToEnemyHQ,
    required this.onReport,
    required this.reportCount,
    required this.onNeeds,
    required this.needs,
    this.onGiveUp,
  });
}

class _Entry {
  final IconData icon;
  final String title;
  final String status;
  final String? badge;
  final VoidCallback onTap;
  final bool danger;
  final ValueKey<String> key;

  /// Set: the entry is a page within the More window (and [onTap] is not used).
  final _Page? page;

  /// Shown on its page in place of the plain row (a setting with its choices).
  final Widget? body;

  /// Other words the search finds it by.
  final String words;

  /// Set apart from the rows above by a line.
  final bool apart;

  /// Its window opens over the More window, which stays as it was for when that one is closed.
  final bool over;

  const _Entry(this.key, this.icon, this.title, this.status, this.onTap,
      {this.badge, this.danger = false, this.page, this.body, this.words = '', this.apart = false, this.over = false});
}

/// The pages of the More window. Each knows the page "‹" leads back to (null: the start).
enum _Page {
  saveLoad(Icons.save_outlined, 'hudNav:saveLoad'),
  players(Icons.group_outlined, 'hudNav:players'),
  settings(Icons.settings_outlined, 'hudNav:settings'),
  save(Icons.save_outlined, 'hudNav:saveGame', saveLoad),
  load(Icons.folder_open_outlined, 'hudNav:loadGame', saveLoad),
  managePlayers(Icons.manage_accounts_outlined, 'hudNav:managePlayers', players),
  difficulty(Icons.speed, 'hudNav:aiDifficulty', settings),
  recording(Icons.fiber_manual_record, 'hudNav:recording', saveLoad),
  report(Icons.bug_report_outlined, 'report:title', settings);

  final IconData icon;
  final String titleKey;
  final _Page? parent;

  const _Page(this.icon, this.titleKey, [this.parent]);
}

/// The level of detail of the realistic map: one chip per choice, the one in use marked. "Auto" also says what it stands for.
/// The page stays open, so the choice is seen.
class _MapDetailRow extends StatefulWidget {
  const _MapDetailRow();

  @override
  State<_MapDetailRow> createState() => _MapDetailRowState();
}

class _MapDetailRowState extends State<_MapDetailRow> {
  final MapQualityControl _quality = MapQualityControl.instance;

  @override
  void initState() {
    super.initState();
    _quality.ensureLoaded();
  }

  String _label(BuildContext context, MapQuality choice) {
    if (choice != MapQuality.auto) return choice.label;
    final now = MapQuality.values.firstWhere((q) => q.tier == _quality.autoTier);
    return context.t('hudNav:autoDetail', args: {'level': now.label});
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListTile(
          leading: const Icon(Icons.tune, color: HudStyle.muted),
          title: Text(context.t('hudNav:mapDetail'), style: const TextStyle(color: HudStyle.text)),
        ),
        // The full width of the page: the four choices fit in one line.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: ListenableBuilder(
            listenable: _quality,
            builder: (context, _) => Wrap(spacing: 6, runSpacing: 6, children: [
              for (final choice in MapQuality.values)
                ChoiceChip(
                  key: ValueKey('map-detail:${choice.name}'),
                  label: Text(_label(context, choice)),
                  selected: _quality.setting == choice,
                  onSelected: (_) async {
                    await _quality.ensureLoaded();
                    if (_quality.setting != choice) await _quality.choose(choice);
                  },
                ),
            ]),
          ),
        ),
      ]);
}

/// More: a page of tiles with a search. Everything that used to sit in the
/// menu and in the column of round buttons is here; each tile says its state.
class MoreWindow extends ConsumerStatefulWidget {
  final MoreMenuData data;

  /// Opens the comparison of eras (it lives in the HUD).
  final VoidCallback onEras;

  const MoreWindow({super.key, required this.data, required this.onEras});

  static Future<void> show(BuildContext context, {required MoreMenuData data, required VoidCallback onEras}) =>
      HudWindow.show(context, MoreWindow(data: data, onEras: onEras), door: HudDoor.more);

  static final List<_MoreWindowState> _open = [];

  /// The bar's More door, tapped while More is open on one of its pages: back to the start of the
  /// window. False if there is no such page (the door then closes the window).
  static bool backToStart() => _open.isNotEmpty && _open.last._toStart();

  @override
  ConsumerState<MoreWindow> createState() => _MoreWindowState();
}

class _MoreWindowState extends ConsumerState<MoreWindow> {
  String _query = '';
  final _search = TextEditingController();
  final _focus = FocusNode(debugLabel: 'more');

  /// The page shown; null: the start with the tiles.
  _Page? _shown;

  /// Counts the returns by the bar's door: the start then begins at its top again.
  int _starts = 0;

  @override
  void initState() {
    super.initState();
    MoreWindow._open.add(this);
  }

  @override
  void dispose() {
    MoreWindow._open.remove(this);
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _go(_Page? page) {
    setState(() => _shown = page);
    // The focused row is gone with its page: keep Escape working.
    _focus.requestFocus();
  }

  void _back() => _go(_shown?.parent);

  bool _toStart() {
    if (_shown == null) return false;
    _search.clear();
    _query = '';
    _starts++;
    _go(null);
    return true;
  }

  /// A tile or a row: opens its page here, or closes the window and runs.
  void _tap(_Entry e) => e.page != null ? _go(e.page) : (e.over ? e.onTap() : _run(e.onTap));

  MoreMenuData get d => widget.data;

  // Set in build.
  String _autopilot = tr('hudNavText:manual');

  /// Runs [f] after the window closes (the entry opens its own window).
  void _run(VoidCallback f) {
    Navigator.of(context).pop();
    f();
  }

  List<_Entry> get _saveRows => [
        _Entry(const ValueKey('more-save'), Icons.save_outlined, context.t('hudNav:saveGame'), '', () {}, page: _Page.save),
        _Entry(const ValueKey('more-load'), Icons.folder_open_outlined, context.t('hudNav:loadGame'), '', () {}, page: _Page.load),
        _Entry(const ValueKey('more-autosave'), Icons.bolt, context.t('hudNav:quickSave'), '', () => d.onAction('autosave')),
        _Entry(const ValueKey('more-load_autosave'), Icons.restore, context.t('hudNav:loadLastAutosave'), '', () => d.onAction('load_autosave')),
        if (DeveloperMode.instance.value) _Entry(const ValueKey('more-recording'), Icons.fiber_manual_record, context.t('hudNav:recording'), '', () {}, page: _Page.recording),
        // A new game is begun from the main menu; only where there is none it is offered here.
        if (d.canLeaveToMenu)
          _Entry(const ValueKey('more-main_menu'), Icons.home_outlined, context.t('hudNav:mainMenu'), d.over ? '' : context.t('hudNav:asksFirst'), () => d.onAction('main_menu'),
              danger: true, words: context.t('hudNav:mainMenuSearchWords'))
        else
          _Entry(const ValueKey('more-new_game'), Icons.add_circle_outline, context.t('hudNav:newGame'), d.over ? '' : context.t('hudNav:asksFirst'), () => d.onAction('new_game'), danger: true),
        if (d.onGiveUp != null)
          _Entry(const ValueKey('more-give_up'), Icons.flag, context.t('giveUp:menu'), context.t('giveUp:menuStatus'), d.onGiveUp!,
              danger: true, apart: true, words: context.t('giveUp:searchWords')),
      ];

  List<_Entry> get _playerRows => [
        _Entry(const ValueKey('more-player_management'), Icons.manage_accounts_outlined, context.t('hudNav:managePlayers'), '', () {}, page: _Page.managePlayers),
        _Entry(const ValueKey('more-switch_player'), Icons.switch_account_outlined, context.t('hudNav:switchPlayer'), '', () => d.onAction('switch_player')),
      ];

  List<_Entry> get _settingsRows {
    // The music window opens after More has closed: from what stays.
    final over = Navigator.of(context).context;
    return [
        _Entry(const ValueKey('more-ai_difficulty'), Icons.speed, context.t('hudNav:aiDifficulty'), '', () {}, page: _Page.difficulty),
        _Entry(const ValueKey('more-map_style'), Icons.terrain_outlined, context.t('hudNav:map'), ref.watch(mapStyleProvider).label, () => d.onAction('map_style')),
        if (ref.watch(mapStyleProvider) == MapStyle.realistic)
          _Entry(const ValueKey('more-map_quality'), Icons.tune, context.t('hudNav:mapDetail'), '', () {}, page: _Page.settings, body: const _MapDetailRow()),
        _Entry(const ValueKey('more-music'), Icons.music_note, context.t('music:title'),
            ref.watch(musicProvider).enabled ? context.t('common:on') : context.t('common:off'), () => MusicWindow.show(over)),
        _Entry(const ValueKey('more-report_problem'), Icons.bug_report_outlined, context.t('report:title'), '', () {},
            page: _Page.report, words: context.t('report:searchWords')),
    ];
  }

  List<_Entry> _tiles() {
    return [
      _Entry(const ValueKey('more-autopilot'), Icons.auto_mode, context.t('hudNav:autopilot'), _autopilot, () => d.onAction('autopilot')),
      _Entry(const ValueKey('more-army'), Icons.military_tech_outlined, context.t('hudNav:army'), d.needs > 0 ? context.t('hudNav:needYou', count: d.needs) : context.t('hudNav:overview'), d.onNeeds ?? () {}, badge: d.needs > 0 ? '${d.needs}' : null),
      _Entry(const ValueKey('more-eras'), Icons.account_balance_outlined, context.t('hudNav:erasMastery'), context.t('hudNav:compareEras'), widget.onEras),
      if (d.onReport != null)
        _Entry(const ValueKey('more-report'), Icons.receipt_long_outlined, context.t('hudNav:roundReport'),
            (d.reportCount ?? 0) > 0 ? context.t('hudNav:entries', args: {'count': d.reportCount!}) : context.t('hudNav:quiet'), d.onReport!, badge: (d.reportCount ?? 0) > 0 ? '${d.reportCount}' : null),
      _Entry(const ValueKey('more-saveload'), Icons.save_outlined, context.t('hudNav:saveLoad'),
          context.t(d.onGiveUp == null ? 'hudNav:saveLoadStatus' : 'hudNav:saveLoadStatusGiveUp'), () {}, page: _Page.saveLoad),
      if (DeveloperMode.instance.value) _Entry(const ValueKey('more-players'), Icons.group_outlined, context.t('hudNav:players'), context.t('hudNav:multiplayerSwitch'), () {}, page: _Page.players),
      _Entry(const ValueKey('more-settings'), Icons.settings_outlined, context.t('hudNav:settings'), context.t('hudNav:settingsStatus'), () {}, page: _Page.settings),
      _Entry(const ValueKey('more-help'), Icons.explore_outlined, context.t('hudNav:help'), context.t('hudNav:helpStatus'), () => d.onAction('how_to_play'), over: true),
    ];
  }

  /// The quick actions under the search.
  List<_Entry> _quick() => [
        _Entry(const ValueKey('quick-save'), Icons.bolt, context.t('hudNav:quickSave'), '', () => d.onAction('autosave')),
        if (d.hasCity) _Entry(const ValueKey('quick-city'), Icons.my_location, context.t('hudNav:goToCity'), '', d.onJumpToFirstCity),
        if (d.hasSettler) _Entry(const ValueKey('quick-settler'), Icons.explore, context.t('hudNav:findSettler'), '', d.onJumpToSettler),
        if (d.onJumpToEnemyHQ != null) _Entry(const ValueKey('quick-rival'), Icons.flag, context.t('hudNav:goToRival'), '', d.onJumpToEnemyHQ!),
        _Entry(const ValueKey('quick-autosave'), Icons.restore, context.t('hudNav:lastAutosave'), '', () => d.onAction('load_autosave')),
      ];

  bool _match(String s) => _query.isEmpty || s.toLowerCase().contains(_query.toLowerCase());

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(autopilotHubProvider).settings;
    final on = hub.mode == ControlMode.selective ? areasOn(ref) : 0;
    _autopilot = on == 0 ? hub.mode.label : context.t('hudNav:areasOn', args: {'mode': hub.mode.label, 'count': on});
    if (d.limited) {
      return HudWindow(
        title: context.t('common:more'),
        icon: Icons.apps,
        maxWidth: 440,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          ListTile(
            key: const ValueKey('more-new_game'),
            leading: const Icon(Icons.add_circle_outline, color: HudStyle.bad),
            title: Text(context.t('hudNav:newGame'), style: const TextStyle(color: HudStyle.bad)),
            onTap: () => _run(() => d.onAction('new_game')),
          ),
        ]),
      );
    }
    final tiles = [for (final t in _tiles()) if (_match(t.title) || _match(t.status)) t];
    // With a search the group pages are searched too: their entries show as tiles.
    final deep = _query.isEmpty
        ? const <_Entry>[]
        : [for (final r in [..._saveRows, if (DeveloperMode.instance.value) ..._playerRows, ..._settingsRows]) if (_match(r.title) || (r.words.isNotEmpty && _match(r.words))) r];
    final quick = [for (final q in _quick()) if (_match(q.title)) q];
    Widget tile(_Entry e) => InkWell(
          key: e.key,
          borderRadius: BorderRadius.circular(14),
          onTap: () => _tap(e),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF18212F),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: e.danger ? HudStyle.bad : HudStyle.rim),
            ),
            child: Stack(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Icon(e.icon, color: HudStyle.gold, size: 26),
                const SizedBox(height: 6),
                Text(e.title, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
                if (e.status.isNotEmpty)
                  Text(e.status, style: const TextStyle(color: Color(0xFFC9CFD6), fontSize: 12.5)),
              ]),
              if (e.badge != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: HudStyle.gold, borderRadius: BorderRadius.circular(9)),
                    child: Text(e.badge!, style: const TextStyle(color: Color(0xFF241A08), fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
        );
    return _window(
      ListView(
        key: PageStorageKey('moreStart$_starts'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
        children: [
          TextField(
            key: const ValueKey('moreSearch'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            style: const TextStyle(color: HudStyle.text),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: HudStyle.muted),
              hintText: context.t('hudNav:searchHint'),
              hintStyle: const TextStyle(color: HudStyle.muted),
              filled: true,
              fillColor: const Color(0xFF1D2736),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.rim)),
            ),
          ),
          if (quick.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final q in quick)
                ActionChip(
                  key: q.key,
                  avatar: Icon(q.icon, size: 18, color: HudStyle.gold),
                  label: Text(q.title),
                  onPressed: () => _run(q.onTap),
                ),
            ]),
          ],
          const SizedBox(height: 12),
          if (tiles.isNotEmpty)
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth > 460 ? 3 : 2;
              // Rows, each as high as its highest tile; a half full last row keeps the width of the others.
              return Column(spacing: 8, children: [
                for (var i = 0; i < tiles.length; i += cols)
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                      for (var j = i; j < i + cols; j++) Expanded(child: j < tiles.length ? tile(tiles[j]) : const SizedBox()),
                    ]),
                  ),
              ]);
            }),
          if (deep.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final r in deep)
              ListTile(
                key: ValueKey('found-${r.key.value}'),
                leading: Icon(r.icon, color: r.danger ? HudStyle.bad : HudStyle.gold),
                title: Text(r.title, style: const TextStyle(color: HudStyle.text)),
                onTap: () => _tap(r),
              ),
          ],
          if (tiles.isEmpty && deep.isEmpty && quick.isEmpty)
            Padding(padding: const EdgeInsets.all(20), child: Text(context.t('hudNav:nothingFound'), style: const TextStyle(color: HudStyle.muted))),
        ],
      ),
    );
  }

  /// The window itself, around the start or the page shown: its title bar leads back and closes.
  Widget _window(Widget start) {
    final page = _shown;
    final window = HudWindow(
      title: page == null ? context.t('common:more') : context.t(page.titleKey),
      icon: page?.icon ?? Icons.apps,
      maxWidth: 520,
      focusNode: _focus,
      onBack: page == null ? null : _back,
      child: page == null ? start : KeyedSubtree(key: ValueKey(page), child: _content(page)),
    );
    // Android's back (and the browser's) goes one level back too.
    return PopScope(
      canPop: page == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: _swipeBack(window),
    );
  }

  /// iOS: a swipe from the left edge goes one level back, from the start to the map.
  /// (On the web the browser's own swipe arrives as "back".)
  Widget _swipeBack(Widget window) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return window;
    return Stack(children: [
      window,
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: 24,
        child: GestureDetector(
          key: const ValueKey('moreSwipeBack'),
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (drag) {
            if ((drag.primaryVelocity ?? 0) > 200) Navigator.of(context).maybePop();
          },
        ),
      ),
    ]);
  }

  Widget _content(_Page page) => switch (page) {
        _Page.saveLoad => _rows(_saveRows),
        _Page.players => _rows(_playerRows),
        _Page.settings => _rows(_settingsRows),
        _Page.save => SaveLoad3D(saving: true, onDone: _close),
        _Page.load => SaveLoad3D(saving: false, onDone: _close, beforeLoad: d.beforeLoad),
        _Page.managePlayers => ManagePlayersPage(onDone: _close),
        _Page.recording => RecordingPage(onDone: _close),
        _Page.report => _reportPage(),
        // A level for all goes back to Settings.
        _Page.difficulty => DifficultyPage(onPickedForAll: _back),
      };

  Widget _reportPage() {
    final game = ref.read(gameStateProvider);
    final scenario = game.scenario;
    return ReportProblemPage(round: game.turn, mission: scenario?.objectives == null ? null : scenario!.id);
  }

  void _close() => Navigator.of(context).pop();

  Widget _rows(List<_Entry> rows) => ListView(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
        children: [
          for (final r in rows) ...[
            if (r.apart) const Divider(height: 17, color: HudStyle.rim),
            if (r.body != null)
              KeyedSubtree(key: r.key, child: r.body!)
            else
              ListTile(
              key: r.key,
              leading: Icon(r.icon, color: r.danger ? HudStyle.bad : HudStyle.muted),
              title: Text(r.title, style: TextStyle(color: r.danger ? HudStyle.bad : HudStyle.text)),
              trailing: r.status.isEmpty ? null : Text(r.status, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              onTap: () => _tap(r),
            ),
          ],
        ],
      );
}
