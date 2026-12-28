import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_page_size.dart';

/// A 64-bit little-endian ELF file with one program header per entry of
/// [segments]: its type and its alignment.
Uint8List _elf(List<({int type, int alignment})> segments) {
  const headerSize = 0x40;
  const entrySize = 0x38;
  final bytes = Uint8List(headerSize + segments.length * entrySize);
  final data = ByteData.sublistView(bytes);
  bytes.setAll(0, [0x7f, 0x45, 0x4c, 0x46, 2, 1]);
  data
    ..setUint64(0x20, headerSize, Endian.little)
    ..setUint16(0x36, entrySize, Endian.little)
    ..setUint16(0x38, segments.length, Endian.little);
  for (var i = 0; i < segments.length; i++) {
    final entry = headerSize + i * entrySize;
    data
      ..setUint32(entry, segments[i].type, Endian.little)
      ..setUint64(entry + 0x30, segments[i].alignment, Endian.little);
  }
  return bytes;
}

void main() {
  const load = 1;
  const dynamicSegment = 2;

  test('a library built for 16 KB pages passes', () {
    final elf = _elf([
      (type: load, alignment: 16384),
      (type: load, alignment: 65536),
    ]);

    expect(smallestLoadAlignment(elf), 16384);
    expect(smallestLoadAlignment(elf)! >= requiredAlignment, isTrue);
  });

  test('one segment aligned to 4 KB fails the library', () {
    final elf = _elf([
      (type: load, alignment: 16384),
      (type: load, alignment: 4096),
    ]);

    expect(smallestLoadAlignment(elf), 4096);
  });

  test('only loadable segments count', () {
    final elf = _elf([
      (type: dynamicSegment, alignment: 8),
      (type: load, alignment: 16384),
    ]);

    expect(smallestLoadAlignment(elf), 16384);
  });

  test('a file that is not a 64-bit ELF file gives no alignment', () {
    expect(smallestLoadAlignment(Uint8List(100)), isNull);
    expect(smallestLoadAlignment(Uint8List(4)), isNull);
    final elf32 = _elf([(type: load, alignment: 16384)])..[4] = 1;
    expect(smallestLoadAlignment(elf32), isNull);
  });
}
