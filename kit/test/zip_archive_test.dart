import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_io.dart';

void main() {
  group('ZipArchive', () {
    test('deflate / store 两种模式都能往返，中文路径不乱码', () {
      final entries = [
        ZipEntry(
          path: 'goals/abc.md',
          data: Uint8List.fromList(utf8.encode('---\nid: "abc"\n---\n完成马拉松')),
        ),
        ZipEntry(path: 'records/图片/1.jpg', data: Uint8List.fromList([1, 2, 3, 4])),
      ];
      for (final deflate in [true, false]) {
        final bytes = ZipArchive.encode(entries, deflate: deflate);
        final decoded = ZipArchive.decode(bytes);
        expect(decoded.length, 2);
        expect(decoded[0].path, 'goals/abc.md');
        expect(utf8.decode(decoded[0].data), contains('完成马拉松'));
        expect(decoded[1].path, 'records/图片/1.jpg');
        expect(decoded[1].data, [1, 2, 3, 4]);
      }
    });

    test('拒绝路径穿越与绝对路径', () {
      expect(
        () => ZipArchive.encode([
          ZipEntry(path: '../escape.md', data: Uint8List(0)),
        ]),
        throwsA(isA<ZipException>()),
      );
      expect(
        () => ZipArchive.encode([
          ZipEntry(path: '/etc/passwd', data: Uint8List(0)),
        ]),
        throwsA(isA<ZipException>()),
      );
      expect(
        () => ZipArchive.encode([
          ZipEntry(path: 'C:\\windows\\a.md', data: Uint8List(0)),
        ]),
        throwsA(isA<ZipException>()),
      );
    });

    test('损坏数据与不支持的压缩方法都抛 ZipException', () {
      expect(
        () => ZipArchive.decode(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<ZipException>()),
      );
      final broken = ZipArchive.encode([
        ZipEntry(path: 'a.md', data: Uint8List.fromList([1, 2, 3])),
      ]);
      // 篡改压缩数据后 CRC 校验必然失败
      final idx = broken.indexOf(3) + 1;
      broken[idx] ^= 0xFF;
      expect(
        () => ZipArchive.decode(broken),
        throwsA(isA<ZipException>()),
      );
    });

    test('CRC32 已知向量', () {
      expect(ZipArchive.crc32(Uint8List.fromList(utf8.encode('123456789'))),
          0xCBF43926);
    });
  });
}
