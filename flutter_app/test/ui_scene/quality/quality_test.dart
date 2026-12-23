import 'package:flutter_city_frontend/ui_scene/look/look_preset.dart';
import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/frame_governor.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui_scene/quality/quality_profile.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

MapQualityControl control([DeviceHints hints = const DeviceHints()]) => MapQualityControl(probe: () => hints);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('profiles', () {
    test('the high level is the designed look, unchanged', () {
      const p = QualityProfile.high;
      final sun = LookPreset.day.sun;
      expect(p.maxPixelRatio, 2.25);
      expect(p.pixelBudget, 0);
      expect(p.moveScale, 0.75);
      expect([p.fxaaOnly, p.ambientOcclusion, p.depthOfField, p.bloom, p.vignette], [false, true, true, true, true]);
      expect(p.shadowCascades, sun.shadowCascades);
      expect(p.shadowResolution, sun.shadowMapResolution);
      expect(p.shadowDistance, sun.shadowMaxDistance);
      expect([p.plantShadows, p.unitShadows, p.preloadModels], [true, true, true]);
      expect([p.groundTexture, p.groundCoarse], [1024, 256]);
      expect(p.fineRadius, TerrainLayer.defaultFineRadius);
      expect(p.groundCacheBytes, 48 * 1024 * 1024);
      expect(p.farPlantDistance, PropsLayer.farDistance);
      expect([p.smallPlants, p.bushes], [1, 1]);
      expect([p.idleFps, p.staticFps], [10, 3]);
    });

    test('a lighter level never asks for more', () {
      const order = [QualityProfile.high, QualityProfile.medium, QualityProfile.low];
      for (var i = 1; i < order.length; i++) {
        final a = order[i - 1], b = order[i];
        expect(b.tier.index, greaterThan(a.tier.index));
        expect(b.maxPixelRatio, lessThan(a.maxPixelRatio));
        expect(b.shadowCascades, lessThan(a.shadowCascades));
        expect(b.groundCacheBytes, lessThan(a.groundCacheBytes));
        expect(b.groundTexture, lessThanOrEqualTo(a.groundTexture));
        expect(b.smallPlants, lessThan(a.smallPlants));
        expect(b.farPlantDistance, lessThan(a.farPlantDistance));
      }
    });

    test('the pixel ratio: capped by the level, and by the pixels of a large window', () {
      expect(QualityProfile.high.pixelRatio(3, 412, 915), 2.25);
      expect(QualityProfile.high.pixelRatio(2, 2560, 1440), 2);
      expect(QualityProfile.medium.pixelRatio(3, 412, 915), 1.5);
      expect(QualityProfile.low.pixelRatio(3, 412, 915), 1);
      // A 1080p window of a weak laptop: fewer than one pixel per point, but not below the floor.
      expect(QualityProfile.low.pixelRatio(1, 1920, 1080), 0.75);
      expect(QualityProfile.low.pixelRatio(1, 1280, 800), closeTo(0.94, 0.01));
      // The measuring switch replaces the cap; 0 takes the device's ratio.
      expect(QualityProfile.high.pixelRatio(3, 412, 915, cap: 0), 3);
    });
  });

  group('device', () {
    QualityTier tier(DeviceHints h) => h.suggestedTier;

    test('a desktop with an ordinary card gets the high level', () {
      expect(tier(const DeviceHints(renderer: 'ANGLE (NVIDIA GeForce RTX 3060)', memoryGb: 8, cores: 12, maxTextureSize: 16384)),
          QualityTier.high);
      expect(tier(const DeviceHints()), QualityTier.high);
    });

    test('strong phones keep the high level', () {
      expect(tier(const DeviceHints(mobile: true, memoryGb: 8, cores: 8, renderer: 'Adreno (TM) 750', screenShortSide: 1080)),
          QualityTier.high);
      expect(tier(const DeviceHints(mobile: true, renderer: 'Apple GPU', cores: 6, screenShortSide: 1170)), QualityTier.high);
    });

    test('weak ones do not', () {
      expect(tier(const DeviceHints(renderer: 'Google SwiftShader')), QualityTier.low);
      expect(tier(const DeviceHints(renderer: 'llvmpipe (LLVM 15.0)')), QualityTier.low);
      expect(tier(const DeviceHints(mobile: true, renderer: 'Mali-G52 MC2', memoryGb: 4)), QualityTier.low);
      expect(tier(const DeviceHints(mobile: true, renderer: 'Adreno (TM) 506', memoryGb: 4)), QualityTier.low);
      expect(tier(const DeviceHints(memoryGb: 2)), QualityTier.low);
      expect(tier(const DeviceHints(maxTextureSize: 2048)), QualityTier.low);
      expect(tier(const DeviceHints(mobile: true, memoryGb: 4)), QualityTier.medium);
      expect(tier(const DeviceHints(mobile: true, renderer: 'Mali-G57 MC2', memoryGb: 8)), QualityTier.medium);
      expect(tier(const DeviceHints(mobile: true, renderer: 'Apple GPU', screenShortSide: 828)), QualityTier.medium);
      expect(tier(const DeviceHints(renderer: 'Intel(R) HD Graphics 4000', memoryGb: 8)), QualityTier.medium);
    });

    test('a model number is not read as the start of a longer one', () {
      for (final strong in ['Mali-G710 MC10', 'Mali-G715-Immortalis MC11', 'Mali-G720', 'Mali-G610 MC4',
          'PowerVR D-Series DXT-48-1536', 'Adreno (TM) 730']) {
        expect(tier(DeviceHints(mobile: true, renderer: strong, memoryGb: 8)), QualityTier.high, reason: strong);
      }
      for (final middle in ['Mali-G510', 'Mali-G310', 'Mali-G71', 'Mali-G76', 'Adreno (TM) 619']) {
        expect(tier(DeviceHints(mobile: true, renderer: middle, memoryGb: 8)), QualityTier.medium, reason: middle);
      }
      for (final weak in ['Mali-G51', 'Mali-G52', 'Mali-T880', 'PowerVR Rogue GE8320', 'PowerVR SGX 544', 'Adreno (TM) 540']) {
        expect(tier(DeviceHints(mobile: true, renderer: weak, memoryGb: 8)), QualityTier.low, reason: weak);
      }
    });

    test('what cannot be drawn at all', () {
      expect(const DeviceHints().unsupported, isNull);
      expect(const DeviceHints(webgl2: false).unsupported, isNotNull);
      expect(const DeviceHints(floatTargets: false).unsupported, isNotNull);
      expect(const DeviceHints(maxTextureSize: 1024).unsupported, isNotNull);
    });
  });

  group('frames', () {
    const two = FrameGovernor.window * FrameGovernor.slowWindows;

    bool run(FrameGovernor g, double seconds, int frames, {bool busy = false}) {
      var lower = false;
      for (var i = 0; i < frames; i++) {
        lower = g.add(seconds, busy: busy) || lower;
      }
      return lower;
    }

    test('a fast device is left alone', () {
      expect(run(FrameGovernor(), 0.033, 2000), isFalse);
    });

    test('a slow one is lowered after two slow windows in a row', () {
      final g = FrameGovernor();
      expect(run(g, 0.08, FrameGovernor.settleFrames + two - 1), isFalse);
      expect(g.add(0.08, busy: false), isTrue);
      expect(run(g, 0.08, FrameGovernor.settleFrames + two - 1), isFalse);
    });

    test('one bad stretch between good ones says nothing', () {
      final g = FrameGovernor();
      for (var i = 0; i < 4; i++) {
        expect(run(g, 0.08, FrameGovernor.window), isFalse);
        expect(run(g, 0.02, FrameGovernor.window), isFalse);
      }
    });

    test('a very slow one does not wait for 90 frames', () {
      expect(run(FrameGovernor(), 0.6, FrameGovernor.settleFrames + 40), isTrue);
    });

    test('a few stalls, pauses and loading do not count', () {
      final g = FrameGovernor();
      expect(run(g, 0.03, FrameGovernor.settleFrames + 60), isFalse);
      expect(run(g, 0.3, 20), isFalse);
      expect(run(g, 30, 500), isFalse);
      expect(run(FrameGovernor(), 0.07, 500, busy: true), isFalse);
    });
  });

  group('control', () {
    test('auto follows the device, a choice by hand wins', () async {
      final c = control(const DeviceHints(memoryGb: 2));
      await c.ensureLoaded();
      expect(c.tier, QualityTier.low);
      await c.choose(MapQuality.high);
      expect(c.tier, QualityTier.high);
      expect(c.epoch, 1);
    });

    test('auto steps down and remembers it; a level chosen by hand stays', () async {
      final c = control();
      await c.ensureLoaded();
      expect(await c.stepDown(), isTrue);
      expect(c.tier, QualityTier.medium);
      final again = control();
      await again.ensureLoaded();
      expect(again.tier, QualityTier.medium);
      await again.choose(MapQuality.high);
      expect(await again.stepDown(), isFalse);
      expect(again.tier, QualityTier.high);
    });

    test('choosing auto forgets what was learned', () async {
      SharedPreferences.setMockInitialValues({MapQualityControl.learnedKey: 'low'});
      final c = control();
      await c.ensureLoaded();
      expect(c.tier, QualityTier.low);
      await c.choose(MapQuality.auto);
      expect(c.tier, QualityTier.high);
    });

    test('a map that died while running starts one level lighter, also over a choice by hand', () async {
      SharedPreferences.setMockInitialValues({MapQualityControl.runningKey: 'high', MapQualityControl.settingKey: 'high'});
      final c = control();
      await c.ensureLoaded();
      expect(c.setting, MapQuality.auto);
      expect(c.tier, QualityTier.medium);
      expect(c.crashedAtLightest, isFalse);
    });

    test('one death at the lightest level is forgiven, the second is not', () async {
      SharedPreferences.setMockInitialValues({MapQualityControl.runningKey: 'medium'});
      final first = control();
      await first.ensureLoaded();
      expect(first.tier, QualityTier.low);
      expect(first.crashedAtLightest, isFalse);
      await first.markRunning();
      final second = control();
      await second.ensureLoaded();
      expect(second.crashedAtLightest, isTrue);
    });

    test('a map that ran stably leaves no mark', () async {
      final c = control();
      await c.ensureLoaded();
      await c.markRunning();
      await c.markStable();
      final next = control();
      await next.ensureLoaded();
      expect(next.tier, QualityTier.high);
    });

    test('the setting goes round in the list', () {
      expect(MapQuality.auto.next, MapQuality.high);
      expect(MapQuality.low.next, MapQuality.auto);
      expect(MapQuality.byName('nonsense'), MapQuality.auto);
    });
  });
}
