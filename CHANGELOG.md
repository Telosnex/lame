## 1.1.0

- `Lame.openEncoder` returns a `LameEncoder` that takes the PCM in pieces, so
  long audio need not be in memory at once. `LameEncoder.finish` returns the
  last bytes and the Xing/LAME tag frame, which goes over the start of the
  stream. The pieces make the same bytes as one `Lame.encode`.
- C ABI 2: `lame_shim_encoder_open`, `_encode`, `_finish` and `_release`.
  `lame_shim_encode_pcm16` is unchanged and makes the same bytes.

## 1.0.1

- The Linux source build allows the glibc dynamic loader (`ld-linux-*`) as a needed library. With a hardened compiler, such as the Flatpak SDK's gcc with the stack protector on, an aarch64 library needs `ld-linux-aarch64.so.1`, which has the stack protector's guard; 1.0.0 failed with "Unexpected dependency". The check is in `tool/check_elf_needed.sh`, with a test.

## 1.0.0

- The API is stable; `Lame.encode` is unchanged from 0.1.0.
- The built libraries are now tested on an Android emulator and an iOS
  simulator. The ABI boundary test also checks a digest of the encoder
  output.

## 0.1.0

- First release: `Lame.encode` with LAME 3.100 on Android, iOS, macOS,
  Linux, Windows and the web.
