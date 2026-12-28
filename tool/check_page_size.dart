// tool/check_page_size.dart
//
// Checks that the native libraries of a built APK work on Android devices
// with 16 KB memory pages. Google Play refuses an update whose 64-bit
// libraries are not built for them. Run from the repo root, after a build:
//
//   dart run tool/check_page_size.dart build/app/outputs/flutter-apk/app-dev-release.apk
//
// It prints one line per 64-bit library and exits 1 when one of them has a
// loadable segment aligned to less than 16 KB. The usual cause is an old
// prebuilt `.so` inside an SDK: update that SDK.
//
// It reads the APK with `unzip`, which macOS, Linux and Git Bash have.
// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:typed_data';

/// 16 KB, the page size the libraries must support.
const requiredAlignment = 16 * 1024;

/// The ABIs that run on 16 KB devices. 32-bit libraries are not checked.
const _abis = ['arm64-v8a', 'x86_64'];

void main(List<String> argv) {
  if (argv.length != 1 || !File(argv.single).existsSync()) {
    stderr.writeln(
      'Usage: dart run tool/check_page_size.dart <path/to/app.apk>',
    );
    exit(64);
  }
  final apk = argv.single;
  final listing = Process.runSync('unzip', ['-Z1', apk]);
  if (listing.exitCode != 0) {
    stderr.writeln('Could not read $apk with unzip: ${listing.stderr}');
    exit(66);
  }
  final libraries =
      (listing.stdout as String)
          .split('\n')
          .where((entry) => entry.endsWith('.so'))
          .where((entry) => _abis.any((abi) => entry.startsWith('lib/$abi/')))
          .toList()
        ..sort();
  if (libraries.isEmpty) {
    stderr.writeln('No 64-bit native library in $apk.');
    exit(66);
  }

  var failed = false;
  for (final library in libraries) {
    final bytes =
        Process.runSync('unzip', [
              '-p',
              apk,
              library,
            ], stdoutEncoding: null).stdout
            as List<int>;
    final alignment = smallestLoadAlignment(Uint8List.fromList(bytes));
    final ok = alignment != null && alignment >= requiredAlignment;
    failed = failed || !ok;
    final shown = alignment == null ? 'not a 64-bit ELF file' : '$alignment';
    print('${ok ? 'ok  ' : 'FAIL'}  $library  (alignment $shown)');
  }
  exit(failed ? 1 : 0);
}

/// The smallest alignment among the loadable segments of the 64-bit ELF file
/// in [bytes]: the value that decides if the library can load on a device
/// with pages of that size. Null when [bytes] is not a 64-bit little-endian
/// ELF file, or has no loadable segment.
int? smallestLoadAlignment(Uint8List bytes) {
  const elfMagic = [0x7f, 0x45, 0x4c, 0x46];
  const class64 = 2;
  const littleEndian = 1;
  const ptLoad = 1;
  if (bytes.length < 0x40) return null;
  for (var i = 0; i < elfMagic.length; i++) {
    if (bytes[i] != elfMagic[i]) return null;
  }
  if (bytes[4] != class64 || bytes[5] != littleEndian) return null;

  final data = ByteData.sublistView(bytes);
  final tableOffset = data.getUint64(0x20, Endian.little);
  final entrySize = data.getUint16(0x36, Endian.little);
  final entryCount = data.getUint16(0x38, Endian.little);

  int? smallest;
  for (var i = 0; i < entryCount; i++) {
    final entry = tableOffset + i * entrySize;
    if (entry + 0x38 > bytes.length) return null;
    if (data.getUint32(entry, Endian.little) != ptLoad) continue;
    final alignment = data.getUint64(entry + 0x30, Endian.little);
    if (smallest == null || alignment < smallest) {
      smallest = alignment;
    }
  }
  return smallest;
}
