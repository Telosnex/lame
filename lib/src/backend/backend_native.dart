import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../../lame_bindings_generated.dart' as native;
import '../models.dart';
import 'backend.dart';

Future<LameBackend> loadBackend() async {
  final int abiVersion;
  try {
    abiVersion = native.lame_shim_abi_version();
  } on ArgumentError catch (error) {
    // @Native lookups throw ArgumentError when the code asset is missing.
    throw LameException(-100, 'The lame library did not load: $error');
  }
  if (abiVersion != native.LAME_SHIM_ABI_VERSION) {
    throw LameException(
      -101,
      'lame ABI mismatch: Dart expects ${native.LAME_SHIM_ABI_VERSION}, '
      'the library has $abiVersion',
    );
  }
  return _NativeBackend(
    native.lame_shim_build_info().cast<Utf8>().toDartString(),
  );
}

final class _NativeBackend implements LameBackend {
  const _NativeBackend(this.buildInfo);

  @override
  final String buildInfo;

  @override
  Future<int> openEncoder({
    required int channels,
    required int sampleRate,
    required int mode,
    required int value,
    required int quality,
  }) async {
    final out = calloc<Pointer<native.lame_shim_encoder>>();
    try {
      _check(
        native.lame_shim_encoder_open(
          channels,
          sampleRate,
          mode,
          value,
          quality,
          out,
        ),
      );
      return out.value.address;
    } finally {
      calloc.free(out);
    }
  }

  @override
  Future<Uint8List> encodePiece(int handle, Int16List pcm, int frameCount) =>
      Isolate.run(() => _encodePiece(handle, pcm, frameCount));

  @override
  Future<LameEnding> finishEncoder(int handle) =>
      Isolate.run(() => _finish(handle));

  @override
  void releaseEncoder(int handle) => native.lame_shim_encoder_release(
    Pointer<native.lame_shim_encoder>.fromAddress(handle),
  );

  @override
  Future<Uint8List> encode(
    Int16List pcm, {
    required int frameCount,
    required int channels,
    required int sampleRate,
    required int mode,
    required int value,
    required int quality,
  }) => Isolate.run(
    () => _encode(pcm, frameCount, channels, sampleRate, mode, value, quality),
  );
}

Uint8List _encode(
  Int16List pcm,
  int frameCount,
  int channels,
  int sampleRate,
  int mode,
  int value,
  int quality,
) {
  final input = malloc<Int16>(pcm.isEmpty ? 1 : pcm.length);
  final out = calloc<Pointer<native.lame_shim_buffer>>();
  try {
    input.asTypedList(pcm.length).setAll(0, pcm);
    final status = native.lame_shim_encode_pcm16(
      input,
      frameCount,
      channels,
      sampleRate,
      mode,
      value,
      quality,
      out,
    );
    _check(status);
    return _take(out.value);
  } finally {
    calloc.free(out);
    malloc.free(input);
  }
}

Uint8List _encodePiece(int handle, Int16List pcm, int frameCount) {
  final input = malloc<Int16>(pcm.isEmpty ? 1 : pcm.length);
  final out = calloc<Pointer<native.lame_shim_buffer>>();
  try {
    input.asTypedList(pcm.length).setAll(0, pcm);
    _check(
      native.lame_shim_encoder_encode(
        Pointer.fromAddress(handle),
        input,
        frameCount,
        out,
      ),
    );
    return _take(out.value);
  } finally {
    calloc.free(out);
    malloc.free(input);
  }
}

LameEnding _finish(int handle) {
  final tail = calloc<Pointer<native.lame_shim_buffer>>();
  final tag = calloc<Pointer<native.lame_shim_buffer>>();
  try {
    _check(
      native.lame_shim_encoder_finish(Pointer.fromAddress(handle), tail, tag),
    );
    return LameEnding(_take(tail.value), _take(tag.value));
  } finally {
    calloc.free(tag);
    calloc.free(tail);
  }
}

void _check(int status) {
  if (status != native.LAME_SHIM_OK) {
    throw LameException(
      status,
      native.lame_shim_error_message(status).cast<Utf8>().toDartString(),
    );
  }
}

/// A copy of [buffer]'s bytes. Releases [buffer].
Uint8List _take(Pointer<native.lame_shim_buffer> buffer) {
  try {
    final length = native.lame_shim_buffer_length(buffer);
    return length == 0
        ? Uint8List(0)
        : Uint8List.fromList(
            native.lame_shim_buffer_data(buffer).asTypedList(length),
          );
  } finally {
    native.lame_shim_buffer_release(buffer);
  }
}
