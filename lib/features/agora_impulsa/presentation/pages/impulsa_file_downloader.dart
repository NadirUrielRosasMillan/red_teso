import 'impulsa_file_downloader_stub.dart'
if (dart.library.html) 'impulsa_file_downloader_web.dart' as impl;

Future<bool> downloadImpulsaFile({
  required String fileName,
  required String textContent,
}) =>
    impl.downloadImpulsaFile(
      fileName: fileName,
      textContent: textContent,
    );

Future<bool> downloadImpulsaZip({
  required String zipFileName,
  required Map<String, String> filesByPath,
}) =>
    impl.downloadImpulsaZip(
      zipFileName: zipFileName,
      filesByPath: filesByPath,
    );