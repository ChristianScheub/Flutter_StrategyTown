/// Time spent in the painters of the 3D map since the last report (for the
/// `UI3D_STATS` console output). Costs two stopwatch reads per paint.
abstract final class Ui3dProfile {
  static int terrainUs = 0;
  static int sceneUs = 0;
  static int miniMapUs = 0;
  static int paints = 0;
  static int scenePaints = 0;

  /// Paints of the moving layer alone, on top of the still image of the map (never reset).
  static int movingPaints = 0;

  /// How many times the dots of the mini map were made into an image (never reset).
  static int miniMapImages = 0;
  static int recordUs = 0, records = 0;
  static int imageUs = 0, images = 0;
  static int signatureUs = 0;

  static String report() {
    final n = paints == 0 ? 1 : paints;
    String ms(int us) => (us / n / 1000).toStringAsFixed(2);
    String per(int us, int k) => k == 0 ? '-' : (us / k / 1000).toStringAsFixed(2);
    final s = 'terrain ${ms(terrainUs)} ms/paint ($paints paints; records $records x ${per(recordUs, records)} ms, '
        'images $images x ${per(imageUs, images)} ms, signatures ${ms(signatureUs)} ms/paint) | '
        'scene ${per(sceneUs, scenePaints)} ms x $scenePaints | minimap ${ms(miniMapUs)} ms';
    terrainUs = sceneUs = miniMapUs = paints = scenePaints = recordUs = records = imageUs = images = signatureUs = 0;
    return s;
  }
}
