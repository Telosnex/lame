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
