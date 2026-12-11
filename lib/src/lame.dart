import 'dart:typed_data';

import 'backend/backend.dart';
import 'backend/backend_stub.dart'
    if (dart.library.ffi) 'backend/backend_native.dart'
    if (dart.library.js_interop) 'backend/backend_web.dart'
    as platform;
import 'models.dart';

/// MP3 encoding with LAME 3.100.
///
/// Native platforms encode on a helper isolate, and browsers in a Web
/// Worker, so a call does not block the caller's thread.
abstract final class Lame {
  static Future<LameBackend>? _backend;

  static Future<LameBackend> _getBackend() =>
      _backend ??= platform.loadBackend().catchError((Object error) {
        // A failed Worker load or ABI check must not stay cached.
        _backend = null;
        throw error;
      });

  /// The versions of the library, for example `lame 2, LAME 3.100`.
  static Future<String> get buildInfo async => (await _getBackend()).buildInfo;

  /// Opens an encoder that takes 16-bit PCM in pieces, so the input need not
  /// be in memory at once. The arguments are those of [encode].
  ///
  /// The pieces of [LameEncoder.encode], then [LameEnding.tail] of
  /// [LameEncoder.finish], with [LameEnding.tagFrame] written over their
  /// start, are the bytes that [encode] makes of all the input.
  static Future<LameEncoder> openEncoder({
    required int sampleRate,
    required int channels,
    Mp3Bitrate bitrate = const Mp3Bitrate.constant(128),
    int quality = 2,
  }) async {
    _checkConfig(sampleRate, channels, bitrate, quality);
    final (mode, value) = cModeOf(bitrate);
    final backend = await _getBackend();
    final handle = await backend.openEncoder(
      channels: channels,
      sampleRate: sampleRate,
      mode: mode,
      value: value,
      quality: quality,
    );
    return LameEncoder._(backend, handle, channels);
  }

  static void _checkConfig(
    int sampleRate,
    int channels,
    Mp3Bitrate bitrate,
    int quality,
  ) {
    if (channels != 1 && channels != 2) {
      throw ArgumentError.value(channels, 'channels', 'must be 1 or 2');
    }
    RangeError.checkValueInInterval(sampleRate, 1, 192000, 'sampleRate');
    RangeError.checkValueInInterval(quality, 0, 9, 'quality');
    switch (bitrate) {
      case ConstantBitrate(:final kbps) || AverageBitrate(:final kbps):
        RangeError.checkValueInInterval(kbps, 8, 320, 'bitrate.kbps');
      case VariableBitrate(quality: final vbr):
        RangeError.checkValueInInterval(vbr, 0, 9, 'bitrate.quality');
    }
  }

  /// Encodes 16-bit PCM to a complete MP3 file.
  ///
  /// [pcm] holds samples of [channels] channels (1 or 2), interleaved for 2.
  /// [sampleRate] is the input rate in Hz, 1 to 192000. LAME resamples to an
  /// MP3 rate when it must, for example when a low bitrate needs a lower
  /// rate.
  ///
  /// [quality] is the algorithm quality, 0 (best and slowest) to 9 (fastest).
  /// 2 is LAME's "high quality" setting.
  ///
  /// The file starts with a Xing/LAME tag frame, so players know its
  /// duration. It has no ID3 tag.
  ///
  /// Throws [ArgumentError] for an invalid argument, and [LameException] if
  /// LAME fails or the library does not load.
  static Future<Uint8List> encode(
    Int16List pcm, {
    required int sampleRate,
    required int channels,
    Mp3Bitrate bitrate = const Mp3Bitrate.constant(128),
    int quality = 2,
  }) async {
    _checkConfig(sampleRate, channels, bitrate, quality);
    _checkFrames(pcm, channels);
    final (mode, value) = cModeOf(bitrate);
    return (await _getBackend()).encode(
      pcm,
      frameCount: pcm.length ~/ channels,
      channels: channels,
      sampleRate: sampleRate,
      mode: mode,
      value: value,
      quality: quality,
    );
  }
}

void _checkFrames(Int16List pcm, int channels) {
  if (pcm.length % channels != 0) {
    throw ArgumentError.value(
      pcm.length,
      'pcm.length',
      'must be a multiple of channels ($channels)',
    );
  }
}

/// An MP3 encoder from [Lame.openEncoder] that takes its input in pieces.
///
/// Calls run one at a time, in the order they are made. Call [finish] for
/// the end of the stream, or [release] to drop it. An encoder that is not
/// released is released when it is garbage collected.
final class LameEncoder {
  LameEncoder._(this._backend, this._handle, this._channels) {
    _finalizer.attach(this, _Release(_backend, _handle), detach: this);
  }

  static final _finalizer = Finalizer<_Release>(
    (release) => release.backend.releaseEncoder(release.handle),
  );

  final LameBackend _backend;
  final int _handle;
  final int _channels;
  Future<void> _last = Future.value();
  bool _finished = false;
  bool _released = false;

  /// Encodes the next samples, interleaved for 2 channels. Returns the MP3
  /// bytes that are ready, which can be none. The first bytes of the stream
  /// are a placeholder for [LameEnding.tagFrame].
  ///
  /// Throws [StateError] after [finish] or [release], and [LameException] if
  /// LAME fails. After a failure, the encoder takes only [release].
  Future<Uint8List> encode(Int16List pcm) {
    _checkOpen();
    _checkFrames(pcm, _channels);
    return _serial(
      () => _backend.encodePiece(_handle, pcm, pcm.length ~/ _channels),
    );
  }

  /// Ends the stream: see [LameEnding]. Then releases the encoder.
  Future<LameEnding> finish() {
    _checkOpen();
    _finished = true;
    return _serial(() async {
      try {
        return await _backend.finishEncoder(_handle);
      } finally {
        _release();
      }
    });
  }

  /// Frees the encoder after the calls that are running. Safe to call more
  /// than once.
  Future<void> release() {
    if (_released || _finished) return _last;
    _finished = true;
    return _serial(() async => _release());
  }

  void _checkOpen() {
    if (_finished) throw StateError('The encoder is finished or released');
  }

  void _release() {
    if (_released) return;
    _released = true;
    _finalizer.detach(this);
    _backend.releaseEncoder(_handle);
  }

  Future<T> _serial<T>(Future<T> Function() call) {
    final result = _last.then((_) => call());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }
}

final class _Release {
  const _Release(this.backend, this.handle);
  final LameBackend backend;
  final int handle;
}
