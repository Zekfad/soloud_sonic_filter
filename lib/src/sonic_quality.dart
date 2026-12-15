import 'package:meta/meta.dart';


/// Filter quality setting.
enum SonicQuality(final int _nativeValue) {
  /// Faster processing with lower CPU usage (default).
  fast(0),

  /// Higher-precision pitch period detection (better for music/complex audio).
  high(1),

  ;

  /// Parse from native value.
  @internal
  factory fromNative(int value) => value == 0 ? .fast : .high;

  /// Convert to native value.
  @internal
  int toNative() => _nativeValue;
}
