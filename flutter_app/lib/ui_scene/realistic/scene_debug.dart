/// Hidden switches to measure the realistic map on a real graphics card. They
/// are read from the web address and do nothing elsewhere:
///
/// * `?fps=1` shows the frames per second and the frame time in a corner.
/// * `?fx=name,name` switches parts off: `noshadow`, `noao`, `nobloom`, `nofocus`
///   (depth of field), `nofog`, `nograde`, `novig`, `noprops` (all plants), `noterrain` (the ground),
///   `noobjects` (buildings and units),
///   `nograss` (grass, flowers, reeds), `notrees` (trees and bushes).
///
/// * `?fx=nofar2` lets the plants of far chunks throw their shadow with the far model again instead of the lighter third level.
///
/// * `?fx=nostatic` draws every shadow caster again in every frame instead of letting the engine keep
///   the shadow tiles of still things (ground, plants, buildings) between frames.
///
/// * `?idlefps=N` sets the frame rate of a still map (default 10; 0 renders every
///   display frame as before).
/// * `?fard=N` sets the distance from which plants use their far models (default 40).
/// * `?staticfps=N` sets the frame rate of a map where nothing moves by itself (default 3; 0 uses
///   the idle rate).
///
/// * `?groundq=N` gives every ground chunk N quads per tile; `?aosamples=N`, `?aohalf=0|1`, `?aodetail=X`,
///   `?aodirect=X` and `?aomethod=groundtruth` change settings of the ambient occlusion; `?releasedelay=N`,
///   `?movescale=X`, `?pixelratio=X` change how the render targets are handled (see their own comments).
///
/// * `?quality=high|medium|low` draws with that quality level (see `quality/quality_profile.dart`), whatever is set.
///
/// Example: `https://.../?fps=1&fx=noshadow,nofocus`.
class SceneDebug {
  SceneDebug._();

  static Set<String> parse(String? fx) =>
      {for (final part in (fx ?? '').split(',')) if (part.trim().isNotEmpty) part.trim()};

  static final Set<String> _off = parse(Uri.base.queryParameters['fx']);

  /// Whether [name] was switched off in the address.
  static bool off(String name) => _off.contains(name);

  /// Whether still things (ground, plants, buildings, walls) are promised to the engine as static
  /// shadow casters, so their shadow tiles are kept between frames (see `Node.shadowStatic`).
  static final bool staticShadows = !_off.contains('nostatic');

  /// Measuring only: `?groundq=N` gives every ground chunk N quads per tile (null when absent).
  static final int? groundQuads = int.tryParse(Uri.base.queryParameters['groundq'] ?? '');

  /// Measuring only: `?aosamples=N`, `?aohalf=0|1`, `?aodetail=X` override settings of the ambient occlusion.
  static final int? aoSamples = int.tryParse(Uri.base.queryParameters['aosamples'] ?? '');
  static final bool? aoHalf = switch (Uri.base.queryParameters['aohalf']) { '1' => true, '0' => false, _ => null };
  static final double? aoDetail = double.tryParse(Uri.base.queryParameters['aodetail'] ?? '');
  static final double? aoDirect = double.tryParse(Uri.base.queryParameters['aodirect'] ?? '');
  static final String? aoMethod = Uri.base.queryParameters['aomethod'];

  /// Frames per second of a still map (see `FramePacer`); null: the quality level's.
  static final double? idleFps = double.tryParse(Uri.base.queryParameters['idlefps'] ?? '');

  /// Frames per second of a map that is still and where nothing moves by itself.
  static final double? staticFps = double.tryParse(Uri.base.queryParameters['staticfps'] ?? '');

  /// Measuring only: `?fard=N` replaces the distance from which plants use their far models
  /// (`PropsLayer.farDistance`; null when absent).
  static final double? farDistance = double.tryParse(Uri.base.queryParameters['fard'] ?? '');

  /// Measuring only: `?detail=N` replaces the radius in chunks around the view centre within which
  /// grass, flowers, ferns and reeds are shown (`PropsLayer.detailRadius`; null when absent).
  static final int? detailRadius = int.tryParse(Uri.base.queryParameters['detail'] ?? '');

  /// Measuring only: `?cascades=N`, `?shadowres=N`, `?shadowfilter=name` override the sun's
  /// shadow settings (null when absent).
  static final int? cascades = int.tryParse(Uri.base.queryParameters['cascades'] ?? '');
  static final int? shadowRes = int.tryParse(Uri.base.queryParameters['shadowres'] ?? '');
  static final String? shadowFilter = Uri.base.queryParameters['shadowfilter'];

  /// `?pixelratio=N` replaces the largest pixel ratio of the quality level (see `SceneMapView`), 0 means the device's
  /// own ratio; null when absent.
  static final double? maxPixelRatio = double.tryParse(Uri.base.queryParameters['pixelratio'] ?? '');

  /// Share of the pixel ratio used while the camera moves (`?movescale=1` always renders at the full ratio); null: the
  /// quality level's.
  static final double? moveScale = double.tryParse(Uri.base.queryParameters['movescale'] ?? '');

  /// Milliseconds after the view came to rest (the render size is back to the full one) until the pooled render targets are
  /// given back (default 2500; `?releasedelay=N`, a negative value never gives them back).
  static final int releaseDelayMs = int.tryParse(Uri.base.queryParameters['releasedelay'] ?? '') ?? 2500;

  /// Frames per second while rounds run fast on their own (default 5; 0 = same as idle).
  static final double fastFps = double.tryParse(Uri.base.queryParameters['fastfps'] ?? '') ?? 5;

  /// The quality level forced by the address (null when absent).
  static final String? quality = Uri.base.queryParameters['quality'];

  /// Whether the frame rate readout is shown.
  static final bool showFps = Uri.base.queryParameters['fps'] == '1';
}
