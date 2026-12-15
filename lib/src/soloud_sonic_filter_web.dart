// Implements interface
// ignore_for_file: avoid_unused_constructor_parameters

@experimental
library;

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:meta/meta.dart';

import 'sonic_quality.dart';


/// Pitch shift filter based using libsonic under the hood.
abstract class SonicPitchFilter._() {
  /// Attaches and activates a dynamically allocated libsonic pitch filter
  /// to [source].
  factory attach(
    AudioSource source, {
    int slotIndex = 0,
    SonicQuality quality = .fast,
    bool chordPitch = false,
  }) => throw UnsupportedError('Not supported on web');

  /// Maximum supported pitch shift.
  static const double kMaxPitchShift = 4.0;

  /// Minimum supported pitch shift.
  static const double kMinPitchShift = 0.25;

  /// Whether [dispose] has already been called.
  bool get isDisposed => throw UnsupportedError('Not supported on web');

  /// Current wetness.
  double getWet(SoundHandle handle) => throw UnsupportedError('Not supported on web');

  /// Updates wetness.
  void setWet(SoundHandle handle, double value) => throw UnsupportedError('Not supported on web');

  /// Current pitch compensation factor.
  double getPitch(SoundHandle handle) => throw UnsupportedError('Not supported on web');

  /// Updates the pitch compensation factor.
  void setPitch(SoundHandle handle, double value) => throw UnsupportedError('Not supported on web');

  /// Current libsonic processing quality mode.
  SonicQuality get quality => throw UnsupportedError('Not supported on web');

  /// Sets libsonic processing quality mode.
  set quality(SonicQuality value) => throw UnsupportedError('Not supported on web');

  /// Whether chord pitch shifting is enabled.
  bool get chordPitch => throw UnsupportedError('Not supported on web');

  /// Enables or disables chord pitch shifting.
  set chordPitch(bool value) => throw UnsupportedError('Not supported on web');

  /// Adjusts playback [speed] of [handle] while automatically compensating
  /// pitch (`1.0 / speed`) so vocal/musical pitch remains unchanged.
  void timeStretch(SoundHandle handle, double speed) => throw UnsupportedError('Not supported on web');

  /// Clears buffered lookahead samples when seeking or restarting playback.
  void reset() => throw UnsupportedError('Not supported on web');

  /// Deactivates the custom filter and frees the native SonicContext.
  ///
  /// Always await this BEFORE calling `SoLoud.instance.disposeSource(source)`.
  void dispose() => throw UnsupportedError('Not supported on web');
}
