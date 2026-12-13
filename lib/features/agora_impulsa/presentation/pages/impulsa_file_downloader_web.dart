// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

Future<bool> downloadImpulsaFile({
  required String fileName,
  required String textContent,
}) async {
  final bytes = utf8.encode(textContent);
  _triggerBrowserDownload(
    Uint8List.fromList(bytes),
    fileName,
    'text/plain;charset=utf-8',
  );
  return true;
}

Future<bool> downloadImpulsaZip({
  required String zipFileName,
  required Map<String, String> filesByPath,
}) async {
  if (filesByPath.isEmpty) return false;
  final zipBytes = _buildZipArchive(filesByPath);
  _triggerBrowserDownload(zipBytes, zipFileName, 'application/zip');
  return true;
}

void _triggerBrowserDownload(
    Uint8List bytes,
    String fileName,
    String mimeType,
    ) {
  final blob = html.Blob([bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', fileName)
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}

Uint8List _buildZipArchive(Map<String, String> filesByPath) {
  final out = BytesBuilder(copy: false);
  final centralDir = BytesBuilder(copy: false);
  int offset = 0;
  int recordCount = 0;

  final now = DateTime.now();
  final dosTime = (now.hour << 11) | (now.minute << 5) | (now.second ~/ 2);
  final dosDate =
  (((now.year - 1980).clamp(0, 127)) << 9) | (now.month << 5) | now.day;

  filesByPath.forEach((rawPath, content) {
    final cleanPath =
    rawPath.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    if (cleanPath.isEmpty) return;

    final nameBytes = utf8.encode(cleanPath);
    final dataBytes = utf8.encode(content);
    final crc = _crc32(dataBytes);
    final size = dataBytes.length;

    // Local File Header (30 bytes)
    final localHeader = ByteData(30)
      ..setUint32(0, 0x04034B50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 0x0800, Endian.little) // UTF-8
      ..setUint16(8, 0, Endian.little) // STORE (sin pérdida)
      ..setUint16(10, dosTime, Endian.little)
      ..setUint16(12, dosDate, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, size, Endian.little)
      ..setUint32(22, size, Endian.little)
      ..setUint16(26, nameBytes.length, Endian.little)
      ..setUint16(28, 0, Endian.little);

    out.add(localHeader.buffer.asUint8List());
    out.add(nameBytes);
    out.add(dataBytes);

    // Central Directory Header (46 bytes)
    final cdHeader = ByteData(46)
      ..setUint32(0, 0x02014B50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint16(8, 0x0800, Endian.little)
      ..setUint16(10, 0, Endian.little)
      ..setUint16(12, dosTime, Endian.little)
      ..setUint16(14, dosDate, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, size, Endian.little)
      ..setUint32(24, size, Endian.little)
      ..setUint16(28, nameBytes.length, Endian.little)
      ..setUint16(30, 0, Endian.little)
      ..setUint16(32, 0, Endian.little)
      ..setUint16(34, 0, Endian.little)
      ..setUint16(36, 0, Endian.little)
      ..setUint32(38, 0, Endian.little)
      ..setUint32(42, offset, Endian.little);

    centralDir.add(cdHeader.buffer.asUint8List());
    centralDir.add(nameBytes);

    offset += 30 + nameBytes.length + size;
    recordCount++;
  });

  final cdBytes = centralDir.takeBytes();
  out.add(cdBytes);

  // End of Central Directory Record (22 bytes)
  final eocd = ByteData(22)
    ..setUint32(0, 0x06054B50, Endian.little)
    ..setUint16(4, 0, Endian.little)
    ..setUint16(6, 0, Endian.little)
    ..setUint16(8, recordCount, Endian.little)
    ..setUint16(10, recordCount, Endian.little)
    ..setUint32(12, cdBytes.length, Endian.little)
    ..setUint32(16, offset, Endian.little)
    ..setUint16(20, 0, Endian.little);

  out.add(eocd.buffer.asUint8List());
  return out.takeBytes();
}

int _crc32(List<int> data) {
  int crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (int i = 0; i < 8; i++) {
      if ((crc & 1) != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc = crc >>> 1;
      }
    }
  }
  return (~crc) & 0xFFFFFFFF;
}