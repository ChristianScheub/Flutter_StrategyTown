/// One step of the FNV-1a hash: `((h ^ c) * 0x01000193) mod 2^32`. This is
/// the native one; a browser's is in `fnv_step_web.dart`, and both agree.
@pragma('vm:prefer-inline')
int fnvStep(int h, int c) => ((h ^ c) * 0x01000193) & 0xffffffff;
