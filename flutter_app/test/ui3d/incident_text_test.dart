import 'package:flutter_city_frontend/ui3d/hud/diplomacy_details.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  String name(String id) => id == 'ai' ? 'Rome' : id;

  test('every kind of incident has a sentence, from the point of view of the player', () {
    for (final kind in IncidentKind.values) {
      final text = incidentText(Incident(kind, 'ai', 'player', 10), 'player', name);
      expect(text, isNotEmpty, reason: kind.name);
    }
  });

  test('the border incidents say who stands where', () {
    expect(incidentText(const Incident(IncidentKind.borderTension, 'ai', 'player', 10), 'player', name), 'Troops at the border of Rome and you');
    expect(incidentText(const Incident(IncidentKind.borderViolation, 'player', 'ai', 10), 'player', name),
        'You had troops at the land of Rome against a promise');
  });
}
