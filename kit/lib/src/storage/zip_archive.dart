import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 轻量 ZIP 读写（仅 IO 侧，从 `package:kit/kit_io.dart` 导出）。
///
/// 设计对齐 iOS 版 `ZipArchive.swift`：只处理自己的备份包，不支持分卷 / 加密 / ZIP64。
/// - 写：默认 deflate（`ZLibCodec(raw: true)`），也支持 store；UTF-8 文件名标志位 0x0800；
/// - 读：兼容 store(0) 与 deflate(8)，校验 CRC32 与大小；
/// - 安全：拒绝绝对路径、Windows 盘符、`..` 路径穿越；
/// - 防 Zip Bomb：限制条目数与解压后总字节数。
/// 一条 ZIP 内的文件。
class ZipEntry {
  const ZipEntry({required this.path, required this.data});

  /// 相对路径，用 `/` 分隔。
  final String path;
  final Uint8List data;
}

/// 归档失败（格式损坏 / 路径穿越 / 超出安全上限 / CRC 不符）。
class ZipException implements Exception {
  const ZipException(this.message);
  final String message;
  @override
  String toString() => 'ZipException: $message';
}

class ZipArchive {
  ZipArchive._();

  static const int _localSignature = 0x04034b50;
  static const int _centralSignature = 0x02014b50;
  static const int _eocdSignature = 0x06054b50;
  static const int _flagUtf8 = 0x0800;
  static const int _methodStore = 0;
  static const int _methodDeflate = 8;
  static const int _maxCommentLength = 65535;

  static final Uint32List _crcTable = _buildCrcTable();

  /// 打包一组文件。
  static Uint8List encode(List<ZipEntry> entries, {bool deflate = true}) {
    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);
    final (dosTime, dosDate) = _dosDateTime(DateTime.now());
    var offset = 0;

    for (final entry in entries) {
      final name = utf8.encode(_safePath(entry.path));
      final crc = crc32(entry.data);
      final payload = deflate
          ? ZLibCodec(raw: true).encode(entry.data) as Uint8List
          : entry.data;
      final method = deflate ? _methodDeflate : _methodStore;

      final local = ByteData(30)
        ..setUint32(0, _localSignature, Endian.little)
        ..setUint16(4, 20, Endian.little)
        ..setUint16(6, _flagUtf8, Endian.little)
        ..setUint16(8, method, Endian.little)
        ..setUint16(10, dosTime, Endian.little)
        ..setUint16(12, dosDate, Endian.little)
        ..setUint32(14, crc, Endian.little)
        ..setUint32(18, payload.length, Endian.little)
        ..setUint32(22, entry.data.length, Endian.little)
        ..setUint16(26, name.length, Endian.little)
        ..setUint16(28, 0, Endian.little);

      out
        ..add(local.buffer.asUint8List())
        ..add(name)
        ..add(payload);

      final cd = ByteData(46)
        ..setUint32(0, _centralSignature, Endian.little)
        ..setUint16(4, 20, Endian.little)
        ..setUint16(6, 20, Endian.little)
        ..setUint16(8, _flagUtf8, Endian.little)
        ..setUint16(10, method, Endian.little)
        ..setUint16(12, dosTime, Endian.little)
        ..setUint16(14, dosDate, Endian.little)
        ..setUint32(16, crc, Endian.little)
        ..setUint32(20, payload.length, Endian.little)
        ..setUint32(24, entry.data.length, Endian.little)
        ..setUint16(28, name.length, Endian.little)
        ..setUint16(30, 0, Endian.little)
        ..setUint16(32, 0, Endian.little)
        ..setUint16(34, 0, Endian.little)
        ..setUint16(36, 0, Endian.little)
        ..setUint32(38, 0, Endian.little)
        ..setUint32(42, offset, Endian.little);
      central
        ..add(cd.buffer.asUint8List())
        ..add(name);

      offset += 30 + name.length + payload.length;
    }

    final centralBytes = central.takeBytes();
    final eocd = ByteData(22)
      ..setUint32(0, _eocdSignature, Endian.little)
      ..setUint16(4, 0, Endian.little)
      ..setUint16(6, 0, Endian.little)
      ..setUint16(8, entries.length, Endian.little)
      ..setUint16(10, entries.length, Endian.little)
      ..setUint32(12, centralBytes.length, Endian.little)
      ..setUint32(16, offset, Endian.little)
      ..setUint16(20, 0, Endian.little);

    out
      ..add(centralBytes)
      ..add(eocd.buffer.asUint8List());
    return out.takeBytes();
  }

  /// 解包并校验；[maxEntries] / [maxTotalBytes] 防 Zip Bomb。
  static List<ZipEntry> decode(
    Uint8List bytes, {
    int maxEntries = 5000,
    int maxTotalBytes = 100 * 1024 * 1024,
  }) {
    final eocdOffset = _findEocd(bytes);
    if (eocdOffset < 0) throw const ZipException('找不到 EOCD 结束记录');
    final eocd = ByteData.sublistView(bytes, eocdOffset, eocdOffset + 22);
    final count = eocd.getUint16(10, Endian.little);
    final centralSize = eocd.getUint32(12, Endian.little);
    var centralOffset = eocd.getUint32(16, Endian.little);
    if (count > maxEntries) throw const ZipException('条目数超过上限');
    if (centralOffset + centralSize > eocdOffset) {
      throw const ZipException('中央目录越界');
    }

    final result = <ZipEntry>[];
    var total = 0;
    for (var i = 0; i < count; i++) {
      if (centralOffset + 46 > bytes.length) {
        throw const ZipException('中央目录损坏');
      }
      final cd = ByteData.sublistView(bytes, centralOffset);
      if (cd.getUint32(0, Endian.little) != _centralSignature) {
        throw const ZipException('中央目录签名错误');
      }
      final method = cd.getUint16(10, Endian.little);
      final expectedCrc = cd.getUint32(16, Endian.little);
      final compressedSize = cd.getUint32(20, Endian.little);
      final uncompressedSize = cd.getUint32(24, Endian.little);
      final nameLen = cd.getUint16(28, Endian.little);
      final extraLen = cd.getUint16(30, Endian.little);
      final commentLen = cd.getUint16(32, Endian.little);
      final localOffset = cd.getUint32(42, Endian.little);
      final nameStart = centralOffset + 46;
      final nameEnd = nameStart + nameLen;
      if (nameEnd + extraLen + commentLen > bytes.length) {
        throw const ZipException('文件名越界');
      }
      final path = _safePath(utf8.decode(bytes.sublist(nameStart, nameEnd)));
      centralOffset = nameEnd + extraLen + commentLen;

      total += uncompressedSize;
      if (total > maxTotalBytes) throw const ZipException('解压后总大小超过上限');

      if (localOffset + 30 > bytes.length) {
        throw const ZipException('本地文件头越界');
      }
      final local = ByteData.sublistView(bytes, localOffset);
      if (local.getUint32(0, Endian.little) != _localSignature) {
        throw const ZipException('本地文件头签名错误');
      }
      final localNameLen = local.getUint16(26, Endian.little);
      final localExtraLen = local.getUint16(28, Endian.little);
      final dataStart = localOffset + 30 + localNameLen + localExtraLen;
      final dataEnd = dataStart + compressedSize;
      if (dataEnd > bytes.length) throw const ZipException('压缩数据越界');

      final compressed = bytes.sublist(dataStart, dataEnd);
      final Uint8List data;
      if (method == _methodStore) {
        data = compressed;
      } else if (method == _methodDeflate) {
        try {
          data = ZLibCodec(raw: true).decode(compressed) as Uint8List;
        } catch (_) {
          throw const ZipException('解压失败');
        }
      } else {
        throw ZipException('不支持的压缩方法 $method');
      }
      if (data.length != uncompressedSize || crc32(data) != expectedCrc) {
        throw const ZipException('CRC 或长度校验失败');
      }
      result.add(ZipEntry(path: path, data: data));
    }
    return result;
  }

  /// 标准 CRC32（多项式 0xEDB88320）。
  static int crc32(Uint8List data) {
    var crc = 0xFFFFFFFF;
    for (final b in data) {
      crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  static Uint32List _buildCrcTable() {
    final table = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
      }
      table[i] = c;
    }
    return table;
  }

  static int _findEocd(Uint8List bytes) {
    final min = bytes.length - 22 - _maxCommentLength;
    for (var i = bytes.length - 22; i >= (min > 0 ? min : 0); i--) {
      if (bytes[i] == 0x50 &&
          bytes[i + 1] == 0x4B &&
          bytes[i + 2] == 0x05 &&
          bytes[i + 3] == 0x06) {
        return i;
      }
    }
    return -1;
  }

  static String _safePath(String raw) {
    final normalized = raw.replaceAll('\\', '/');
    if (normalized.startsWith('/') ||
        normalized.contains(':') ||
        normalized.split('/').any((s) => s == '..' || s == '.')) {
      throw ZipException('非法路径：$raw');
    }
    return normalized;
  }

  static (int, int) _dosDateTime(DateTime dt) {
    final local = dt.toLocal();
    final time = (local.hour << 11) | (local.minute << 5) | (local.second >> 1);
    final date = ((local.year - 1980) << 9) | (local.month << 5) | local.day;
    return (time, date);
  }
}
