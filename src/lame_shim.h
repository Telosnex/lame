// Copyright (c) 2026 Telosnex Inc. MIT License: see LICENSE.
//
// The C ABI of lame, the same for dart:ffi and the Wasm module. It uses
// only fixed-width types and an opaque buffer handle.
#ifndef LAME_SHIM_H
#define LAME_SHIM_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#define LAME_SHIM_EXPORT __declspec(dllexport)
#else
#define LAME_SHIM_EXPORT __attribute__((visibility("default")))
#endif

// The ABI version. It changes with any change of this header.
#define LAME_SHIM_ABI_VERSION 2

// Status codes. 0 is success; the others are negative.
#define LAME_SHIM_OK 0
#define LAME_SHIM_ERROR_INVALID_ARGUMENT -1
#define LAME_SHIM_ERROR_OUT_OF_MEMORY -2
#define LAME_SHIM_ERROR_UNSUPPORTED_CONFIG -3
#define LAME_SHIM_ERROR_ENCODE_FAILED -4
// An encoder call after lame_shim_encoder_finish or after a failure.
#define LAME_SHIM_ERROR_ENCODER_STATE -5

// Bitrate modes of lame_shim_encode_pcm16.
// Constant bitrate. value: the bitrate in kbit/s, for example 128.
#define LAME_SHIM_MODE_CBR 0
// Variable bitrate. value: the VBR quality, 0 (best) to 9 (smallest).
#define LAME_SHIM_MODE_VBR 1
// Average bitrate. value: the target bitrate in kbit/s, 8 to 320.
#define LAME_SHIM_MODE_ABR 2

// Encoded MP3 bytes. lame_shim_buffer_release frees it.
typedef struct lame_shim_buffer lame_shim_buffer;

// An MP3 encoder that takes its input in pieces.
// lame_shim_encoder_release frees it.
typedef struct lame_shim_encoder lame_shim_encoder;

// Returns LAME_SHIM_ABI_VERSION of the built library.
LAME_SHIM_EXPORT int32_t lame_shim_abi_version(void);

// Returns the versions of the build, for example "lame 1, LAME 3.100".
// The string is static.
LAME_SHIM_EXPORT const char *lame_shim_build_info(void);

// Encodes 16-bit PCM to a complete MP3 stream.
//
// pcm holds frame_count frames of channel_count samples (1 or 2), interleaved
// for 2 channels. sample_rate is the input rate in Hz, 1 to 192000; LAME
// resamples it to an MP3 rate if it must. mode and value select the bitrate
// (LAME_SHIM_MODE_*). quality is the algorithm quality, 0 (best, slowest) to 9
// (fastest); 2 is LAME's "high quality" preset.
//
// The stream has a Xing/LAME tag frame first, so players know its duration,
// and no ID3 tag. On success, *out is a new buffer and the result is
// LAME_SHIM_OK. On failure, *out is NULL and the result is a status code.
LAME_SHIM_EXPORT int32_t lame_shim_encode_pcm16(
    const int16_t *pcm, uint32_t frame_count, uint32_t channel_count,
    uint32_t sample_rate, uint32_t mode, uint32_t value, uint32_t quality,
    lame_shim_buffer **out);

// Opens an encoder for 16-bit PCM in pieces. The arguments are those of
// lame_shim_encode_pcm16. On success, *out is a new encoder and the result
// is LAME_SHIM_OK. On failure, *out is NULL and the result is a status code.
//
// The pieces of lame_shim_encoder_encode, then the tail of
// lame_shim_encoder_finish, make the same bytes as lame_shim_encode_pcm16
// of all the input, once the tag frame is written over their start.
LAME_SHIM_EXPORT int32_t lame_shim_encoder_open(
    uint32_t channel_count, uint32_t sample_rate, uint32_t mode,
    uint32_t value, uint32_t quality, lame_shim_encoder **out);

// Encodes the next frame_count frames of pcm, interleaved for 2 channels.
// *out is a new buffer with the MP3 bytes that are ready; it can be empty.
// The first bytes of the stream are a placeholder for the tag frame.
//
// On failure, *out is NULL, and the encoder takes only
// lame_shim_encoder_release.
LAME_SHIM_EXPORT int32_t lame_shim_encoder_encode(
    lame_shim_encoder *encoder, const int16_t *pcm, uint32_t frame_count,
    lame_shim_buffer **out);

// Ends the stream. *tail is a new buffer with the last MP3 bytes. *tag is a
// new buffer with the Xing/LAME tag frame: write it over the first
// lame_shim_buffer_length(*tag) bytes of the stream. It is empty if the
// stream has no tag frame.
//
// After this call, the encoder takes only lame_shim_encoder_release. On
// failure, *tail and *tag are NULL.
LAME_SHIM_EXPORT int32_t lame_shim_encoder_finish(lame_shim_encoder *encoder,
                                                  lame_shim_buffer **tail,
                                                  lame_shim_buffer **tag);

// Frees encoder, finished or not. NULL is allowed.
LAME_SHIM_EXPORT void lame_shim_encoder_release(lame_shim_encoder *encoder);

// The bytes of buffer. Valid until lame_shim_buffer_release.
LAME_SHIM_EXPORT const uint8_t *lame_shim_buffer_data(
    const lame_shim_buffer *buffer);

// The number of bytes of buffer.
LAME_SHIM_EXPORT uint32_t lame_shim_buffer_length(const lame_shim_buffer *buffer);

// Frees buffer. NULL is allowed.
LAME_SHIM_EXPORT void lame_shim_buffer_release(lame_shim_buffer *buffer);

// A static English message for a status code.
LAME_SHIM_EXPORT const char *lame_shim_error_message(int32_t status);

#ifdef __cplusplus
}
#endif

#endif
