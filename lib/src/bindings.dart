@internal
library;

import 'dart:ffi';

import 'package:meta/meta.dart';


@internal
@Native<Pointer<Void> Function()>(symbol: 'getSonicFilterCallbackPtr')
external Pointer<Void> getSonicFilterCallbackPtr();

@internal
@Native<Pointer<Void> Function()>(symbol: 'sonicCreateContext')
external Pointer<Void> sonicCreateContext();

@internal
@Native<Void Function(Pointer<Void>)>(symbol: 'sonicDestroyContext')
external void sonicDestroyContext(Pointer<Void> contextPtr);

@internal
@Native<Void Function(Pointer<Void>)>(symbol: 'sonicResetContext')
external void sonicResetContext(Pointer<Void> contextPtr);

@internal
@Native<Void Function(Pointer<Void>, Int32)>(symbol: 'sonicSetContextQuality')
external void sonicSetContextQuality(Pointer<Void> contextPtr, int quality);

@internal
@Native<Int32 Function(Pointer<Void>)>(symbol: 'sonicGetContextQuality')
external int sonicGetContextQuality(Pointer<Void> contextPtr);

@internal
@Native<Void Function(Pointer<Void>, Int32)>(symbol: 'sonicSetContextChordPitch')
external void sonicSetContextChordPitch(Pointer<Void> contextPtr, int enable);

@internal
@Native<Int32 Function(Pointer<Void>)>(symbol: 'sonicGetContextChordPitch')
external int sonicGetContextChordPitch(Pointer<Void> contextPtr);
