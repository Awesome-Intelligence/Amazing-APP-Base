import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 下游解析器示例（txt）：验证契约能被普通实现直接实现，不依赖额外包。
class _TxtParser implements DocumentParser {
  @override
  bool supports(DocumentFile file) => file.effectiveExtension == 'txt';

  @override
  Future<DocumentParseResult> parse(DocumentFile file, Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const DocumentImportException(
        DocumentImportErrorKind.emptyFile,
        '文件为空',
      );
    }
    return DocumentParseResult(
      text: utf8.decode(bytes),
      title: file.name,
      metadata: const {'encoding': 'utf-8'},
    );
  }
}

void main() {
  group('DocumentFile 元数据', () {
    test('扩展名推断 / 显式覆盖 / 大小写归一', () {
      expect(const DocumentFile(name: 'notes.md').effectiveExtension, 'md');
      expect(const DocumentFile(name: 'dir.v1/a.tar.gz').effectiveExtension, 'gz');
      expect(const DocumentFile(name: 'README').effectiveExtension, '');
      expect(
        const DocumentFile(name: 'a.bin', extension: '.PDF').effectiveExtension,
        'pdf',
      );
    });
  });

  group('DocumentParser 契约', () {
    test('按 supports 选解析器并返回统一结果', () async {
      final parser = _TxtParser();
      final file = DocumentFile(
        name: 'readme.txt',
        mimeType: 'text/plain',
        sizeBytes: 5,
        uri: 'content://docs/1',
      );
      expect(parser.supports(file), isTrue);

      final result = await parser.parse(file, Uint8List.fromList(utf8.encode('你好')));
      expect(result.text, '你好');
      expect(result.title, 'readme.txt');
      expect(result.truncated, isFalse);
      expect(result.warnings, isEmpty);
      expect(result.metadata['encoding'], 'utf-8');
    });

    test('不支持的类型 / 空文件走统一异常与错误分类', () async {
      final parser = _TxtParser();
      final pdf = const DocumentFile(name: 'a.pdf', mimeType: 'application/pdf');
      expect(parser.supports(pdf), isFalse);
      expect(
        () => parser.parse(pdf, Uint8List(0)),
        throwsA(
          isA<DocumentImportException>().having(
            (e) => e.kind,
            'kind',
            DocumentImportErrorKind.emptyFile,
          ),
        ),
      );
      const error = DocumentImportException(
        DocumentImportErrorKind.unsupportedType,
        '暂不支持 PDF',
      );
      expect(error.kind, DocumentImportErrorKind.unsupportedType);
      expect(error.toString(), contains('unsupportedType'));
      expect(DocumentImportErrorKind.values, contains(DocumentImportErrorKind.cancelled));
    });

    test('取消选择不是错误：picker 契约返回 null 即可', () async {
      final picker = _FakePicker();
      expect(await picker.pick(acceptedExtensions: const ['txt']), isNull);
      expect(
        await picker.readBytes(const DocumentFile(name: 'x.txt', uri: 'u')),
        [1, 2, 3],
      );
    });
  });
}

class _FakePicker implements DocumentPicker {
  @override
  Future<DocumentFile?> pick({List<String> acceptedExtensions = const []}) async =>
      null;

  @override
  Future<Uint8List> readBytes(DocumentFile file) async =>
      Uint8List.fromList([1, 2, 3]);
}
