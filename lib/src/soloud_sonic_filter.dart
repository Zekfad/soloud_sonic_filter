@experimental
library;

import 'dart:async';
import 'dart:ffi';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:meta/meta.dart';

import 'bindings.dart' as native;
import 'sonic_quality.dart';


/// Pitch shift filter based using libsonic under the hood.
class SonicPitchFilter._({
  required final CustomFilterSingle _filter,
  required final Pointer<Void> _contextPtr,
}) implements Finalizable {
  /// Create new filter handle.
  this { _finalizer.attach(this, _contextPtr, detach: this); }

  /// Attaches and activates a dynamically allocated libsonic pitch filter
  /// to [source].
  factory attach(
    AudioSource source, {
    int slotIndex = 0,
    SonicQuality quality = .fast,
    bool chordPitch = false,
  }) {
    final contextPtr = native.sonicCreateContext();
    if (contextPtr == nullptr) {
      throw StateError('Failed to allocate native SonicContext.');
    }

    native.sonicSetContextQuality(contextPtr, quality.toNative());
    native.sonicSetContextChordPitch(contextPtr, chordPitch ? 1 : 0);

    final filter = source.filters.customFilter(slotIndex)
      ..configureParameters([
        const .new(
          name: 'Pitch',
          min: kMinPitchShift,
          max: kMaxPitchShift,
          defaultValue: 1.0,
        ),
      ])
      ..activate()
      ..setNativeCallback(
        callbackAddress: native.getSonicFilterCallbackPtr().address,
        userdataAddress: contextPtr.address,
      );

    return ._(
      filter: filter,
      contextPtr: contextPtr,
    );
  }

  static final _finalizer = NativeFinalizer(
    Native.addressOf(native.sonicDestroyContext),
  );

  /// Maximum supported pitch shift.
  static const double kMaxPitchShift = 4.0;

  /// Minimum supported pitch shift.
  static const double kMinPitchShift = 0.25;

  /// Whether [dispose] has already been called.
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  /// Current wetness.
  double getWet(SoundHandle handle) {
    _ensureNotDisposed();
    return _filter.wet(soundHandle: handle).value;
  }

  /// Updates wetness.
  void setWet(SoundHandle handle, double value) {
    _ensureNotDisposed();
    _filter.wet(soundHandle: handle).value = value;
  }

  /// Current pitch compensation factor.
  double getPitch(SoundHandle handle) {
    _ensureNotDisposed();
    return _filter.param(
      1,
      soundHandle: handle,
      min: kMinPitchShift,
      max: kMaxPitchShift,
    ).value;
  }

  /// Updates the pitch compensation factor.
  void setPitch(SoundHandle handle, double value) {
    _ensureNotDisposed();
    _filter.param(
      1,
      soundHandle: handle,
      min: kMinPitchShift,
      max: kMaxPitchShift,
    ).value = value.clamp(kMinPitchShift, kMaxPitchShift);
  }

  /// Current libsonic processing quality mode.
  SonicQuality get quality {
    _ensureNotDisposed();
    return .fromNative(native.sonicGetContextQuality(_contextPtr));
  }

  /// Sets libsonic processing quality mode.
  set quality(SonicQuality value) {
    _ensureNotDisposed();
    native.sonicSetContextQuality(_contextPtr, value.toNative());
  }

  /// Whether chord pitch shifting is enabled.
  bool get chordPitch {
    _ensureNotDisposed();
    return native.sonicGetContextChordPitch(_contextPtr) != 0;
  }

  /// Enables or disables chord pitch shifting.
  set chordPitch(bool value) {
    _ensureNotDisposed();
    native.sonicSetContextChordPitch(_contextPtr, value ? 1 : 0);
  }

  /// Adjusts playback [speed] of [handle] while automatically compensating
  /// pitch (`1.0 / speed`) so vocal/musical pitch remains unchanged.
  void timeStretch(SoundHandle handle, double speed) {
    _ensureNotDisposed();
    final clampedSpeed = speed.clamp(kMinPitchShift, kMaxPitchShift);
    SoLoud.instance.setRelativePlaySpeed(handle, clampedSpeed);
    setPitch(handle, 1.0 / clampedSpeed);
  }

  /// Clears buffered lookahead samples when seeking or restarting playback.
  void reset() {
    _ensureNotDisposed();
    native.sonicResetContext(_contextPtr);
  }

  /// Deactivates the custom filter and frees the native SonicContext.
  ///
  /// Always await this BEFORE calling `SoLoud.instance.disposeSource(source)`.
  void dispose() {
    if (_isDisposed) {
      return;
    }

    _isDisposed = true;

    if (_filter.isActive) {
      _filter.setNativeCallback(callbackAddress: 0, userdataAddress: 0);
      unawaited(_filter.deactivate());
    }

    // is deactivate enough or we need to wait some time before engine forgets
    // about pointer?

    // await Future<void>.delayed(const Duration(milliseconds: 25));

    _finalizer.detach(this);
    native.sonicDestroyContext(_contextPtr);
  }

  void _ensureNotDisposed() {
    if (_isDisposed) {
      throw StateError('SonicPitchFilter has already been disposed.');
    }
  }
}
