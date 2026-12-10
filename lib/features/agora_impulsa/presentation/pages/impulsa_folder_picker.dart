import 'dart:typed_data';
import 'impulsa_folder_picker_stub.dart'
if (dart.library.html) 'impulsa_folder_picker_web.dart' as impl;

class PickedFolderFile {
  final String relativePath;
  final Uint8List bytes;

  const PickedFolderFile({
    required this.relativePath,
    required this.bytes,
  });
}

Future<List<PickedFolderFile>> pickImpulsaFolder() =>
    impl.pickImpulsaFolder();