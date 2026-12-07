@TestOn('vm && (linux || mac-os)')
library;

import 'dart:io';

import 'package:test/test.dart';

/// tool/check_elf_needed.sh with a stand-in readelf that lists [needed] as
/// the library's NEEDED entries.
Future<ProcessResult> check(List<String> needed) async {
  final dir = await Directory.systemTemp.createTemp('lame_needed_');
  addTearDown(() => dir.delete(recursive: true));
  final readelf = File('${dir.path}/readelf')
    ..writeAsStringSync(
      '#!/bin/sh\n'
      "echo 'Dynamic section at offset 0x2d58 contains 26 entries:'\n"
      "echo '  Tag        Type                         Name/Value'\n"
      '${needed.map((n) => "echo ' 0x0000000000000001 (NEEDED)             Shared library: [$n]'\n").join()}'
      "echo ' 0x000000000000000e (SONAME)             Library soname: [liblame.so]'\n",
    );
  await Process.run('chmod', ['+x', readelf.path]);
  return Process.run('bash', [
    'tool/check_elf_needed.sh',
    readelf.path,
    '${dir.path}/liblame.so',
  ]);
}

void main() {
  test('allows the C library', () async {
    final result = await check(['libm.so.6', 'libc.so.6', 'libdl.so.2']);
    expect(result.exitCode, 0, reason: '${result.stderr}');
  });

  test('allows the glibc dynamic loader (hardened aarch64 build)', () async {
    final result = await check([
      'libm.so.6',
      'libc.so.6',
      'ld-linux-aarch64.so.1',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
  });

  test('rejects any other library', () async {
    final result = await check(['libc.so.6', 'libstdc++.so.6']);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('Unexpected dependency: libstdc++.so.6'));
  });
}
