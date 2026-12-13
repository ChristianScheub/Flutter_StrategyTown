import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../widgets/ai_level_label.dart';

/// Diplomacy: where you stand with each player, what the others have with
/// each other, and what you can offer or declare. Offers you made are
/// answered by the computer players at the end of your round.
class DiplomacyScreen extends ConsumerWidget {
  const DiplomacyScreen({super.key});

  static Color colorOf(DiplomaticStatus s) => switch (s) {
        DiplomaticStatus.peace => Colors.blueGrey,
        DiplomaticStatus.war => Colors.red.shade700,
        DiplomaticStatus.pact => Colors.teal,
        DiplomaticStatus.alliance => Colors.green.shade700,
      };

  Widget _chip(DiplomaticStatus s) => Chip(
        label: Text(s.label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        backgroundColor: colorOf(s),
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
      );

  void _do(BuildContext context, WidgetRef ref, GameCommand command, [String? done]) {
    final result = ref.read(gameControllerProvider).dispatch(command);
    final text = result.ok ? done : 'Not possible: ${result.error?.name}';
    if (text != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final d = state.diplomacy;
    String name(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final others = [
      for (final id in state.playerManager.playerIds)
        if (id != me && !state.isEliminated(id)) id,
    ];
    final offers = d.proposals.where((p) => p.to == me).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diplomacy'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (state.roundsToTakeCity(me) != null)
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text('No city and no settler: ${state.roundsToTakeCity(me)} rounds left to take a city.'),
              ),
            ),
          if (offers.isNotEmpty) ...[
            Text('Offers to you', style: Theme.of(context).textTheme.titleMedium),
            for (final p in offers)
              Card(
                child: ListTile(
                  title: Text('${name(p.from)} offers: ${p.kind.label}'),
                  subtitle: p.kind == ProposalKind.alliance
                      ? Text('Everybody in both groups must agree. Group: ${d.groupOf(p.from).map(name).join(', ')}')
                      : null,
                  trailing: Wrap(spacing: 6, children: [
                    FilledButton(
                      onPressed: () => _do(context, ref, Respond(me, p.from, true), 'Accepted'),
                      child: const Text('Accept'),
                    ),
                    OutlinedButton(
                      onPressed: () => _do(context, ref, Respond(me, p.from, false), 'Declined'),
                      child: const Text('Decline'),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
          ],
          Text('You and the others', style: Theme.of(context).textTheme.titleMedium),
          if (others.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nobody else is left.')),
          for (final other in others) _playerCard(context, ref, state, me, other, name),
          const SizedBox(height: 12),
          Text('Between the others', style: Theme.of(context).textTheme.titleMedium),
          // Only what is not peace: with eight opponents there are 28 pairs.
          for (var i = 0; i < others.length; i++)
            for (var j = i + 1; j < others.length; j++)
              if (d.status(others[i], others[j]) != DiplomaticStatus.peace)
                ListTile(
                  dense: true,
                  title: Text('${name(others[i])}  –  ${name(others[j])}'),
                  trailing: _chip(d.status(others[i], others[j])),
                ),
          if (!others.any((a) => others.any((b) => a.compareTo(b) < 0 && d.status(a, b) != DiplomaticStatus.peace)))
            const Padding(padding: EdgeInsets.all(8), child: Text('All the others are at peace with each other.')),
          if (d.traitors.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Remembered as traitors: ${d.traitors.map(name).join(', ')}',
                style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 24),
          const Text(
            'Peace is where everybody starts. War is declared by one side. Peace, a pact (10 rounds) and an '
            'alliance (15 rounds, up to 3 players) need both sides to say yes. Leaving an alliance means peace, '
            'not war, and the others remember it.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _playerCard(BuildContext context, WidgetRef ref, GameState state, String me, String other,
      String Function(String) name) {
    final d = state.diplomacy;
    final r = d.relation(me, other);
    final left = DiplomacyRules.roundsLeft(state, me, other);
    final sent = d.proposals.where((p) => p.from == me && p.to == other).map((p) => p.kind).toSet();
    final lock = r.status == DiplomaticStatus.peace && state.turn < r.lockUntil ? r.lockUntil - state.turn : 0;

    Widget button(String label, GameCommand command, {bool enabled = true, String? done}) => OutlinedButton(
          onPressed: enabled ? () => _do(context, ref, command, done) : null,
          child: Text(label),
        );

    final actions = <Widget>[
      if (r.status == DiplomaticStatus.war)
        button('Offer peace', Propose(me, other, ProposalKind.peace),
            enabled: !sent.contains(ProposalKind.peace), done: 'Peace offered'),
      if (r.status == DiplomaticStatus.peace) ...[
        button('Declare war', DeclareWar(me, other), enabled: lock == 0, done: 'War declared on ${name(other)}'),
        button('Offer pact', Propose(me, other, ProposalKind.pact),
            enabled: !sent.contains(ProposalKind.pact), done: 'Pact offered'),
      ],
      if ((r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) &&
          !DiplomacyRules.allianceEndsGame(state, me, other))
        button('Offer alliance', Propose(me, other, ProposalKind.alliance),
            enabled: !sent.contains(ProposalKind.alliance), done: 'Alliance offered'),
      if (r.status == DiplomaticStatus.alliance)
        button('Leave alliance', LeaveAlliance(me), enabled: left == 0, done: 'You left the alliance'),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(name(other), style: Theme.of(context).textTheme.titleSmall),
                  if (AiLevelLabel.chip(ref, state, other,
                          background: Colors.indigo.shade50, foreground: Colors.indigo.shade900)
                      case final level?)
                    level,
                ]),
              ),
              if (d.traitors.contains(other))
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Tooltip(message: 'Left an alliance', child: Icon(Icons.warning_amber, color: Colors.red)),
                ),
              _chip(r.status),
            ]),
            if (left != null)
              Text(
                r.status == DiplomaticStatus.pact
                    ? 'Pact ends in $left rounds.'
                    : left == 0
                        ? 'The alliance can be left.'
                        : 'Alliance binds for $left more rounds.',
                style: const TextStyle(fontSize: 12),
              ),
            if (lock > 0)
              Text('War can be declared again in $lock rounds.', style: const TextStyle(fontSize: 12)),
            if (sent.isNotEmpty)
              Text('Offered: ${sent.map((k) => k.label).join(', ')} (answer comes at the end of your round)',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: actions),
          ],
        ),
      ),
    );
  }
}
