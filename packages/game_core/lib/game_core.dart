// Game Core Library - Public API
library;

// Export models
export 'src/models/models.dart';

// Export the scenario kit
export 'src/scenario/kit.dart';

// Export services  
export 'src/services/services.dart';

// Export providers
export 'src/providers/providers.dart';

// The AI's measure of a unit's strength, which the app's army overview shows
export 'src/agents/rule_based/ai_view.dart' show AiView;

// How strong a unit is (a rule of the engine), which the app's army overview shows
export 'src/rules/unit_strength.dart' show UnitStrength;
