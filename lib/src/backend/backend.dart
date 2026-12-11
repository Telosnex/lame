import 'dart:typed_data';

import '../models.dart';

/// What the native and the web backends implement.
abstract interface class LameBackend {
  String get buildInfo;

  /// `lame_shim_encoder_open` with checked arguments: the encoder's handle.
  Future<int> openEncoder({
    required int channels,
    required int sampleRate,
    required int mode,
    required int value,
    required int quality,
  });

  /// `lame_shim_encoder_encode`.
  Future<Uint8List> encodePiece(int handle, Int16List pcm, int frameCount);

  /// `lame_shim_encoder_finish`.
  Future<LameEnding> finishEncoder(int handle);

  /// `lame_shim_encoder_release`. Safe for a handle that is released.
  void releaseEncoder(int handle);

  /// Calls `lame_shim_encode_pcm16` with arguments that Lame.encode checked.
  Future<Uint8List> encode(
    Int16List pcm, {
    required int frameCount,
    required int channels,
    required int sampleRate,
    required int mode,
    required int value,
    required int quality,
  });
}
