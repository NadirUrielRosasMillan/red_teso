// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';
import 'impulsa_folder_picker.dart';

Future<List<PickedFolderFile>> pickImpulsaFolder() async {
  final completer = Completer<List<PickedFolderFile>>();
  final input = html.FileUploadInputElement()
    ..multiple = true
    ..setAttribute('webkitdirectory', '')
    ..setAttribute('directory', '');

  late StreamSubscription<html.Event> changeSub;
  changeSub = input.onChange.listen((_) async {
    await changeSub.cancel();
    final files = input.files;
    if (files == null || files.isEmpty) {
      if (!completer.isCompleted) completer.complete(const []);
      return;
    }

    final results = <PickedFolderFile>[];
    for (final file in files) {
      final rawRel = (file.relativePath ?? '').trim();
      String cleanPath = rawRel.isNotEmpty ? rawRel : file.name;

      // Quita el nombre de la carpeta raíz (ej. "hydra-cloud-main/src/App.jsx" -> "src/App.jsx")
      final slashIdx = cleanPath.indexOf('/');
      if (slashIdx != -1 && slashIdx + 1 < cleanPath.length) {
        cleanPath = cleanPath.substring(slashIdx + 1);
      }

      final lower = cleanPath.toLowerCase();
      if (lower.startsWith('.git/') ||
          lower.contains('/.git/') ||
          lower.startsWith('node_modules/') ||
          lower.contains('/node_modules/') ||
          lower.startsWith('.idea/') ||
          lower.contains('/.idea/') ||
          lower.startsWith('.dart_tool/') ||
          lower.startsWith('build/') ||
          lower.endsWith('.ds_store')) {
        continue;
      }

      final bytes = await _readFileBytes(file);
      if (bytes != null) {
        results.add(
          PickedFolderFile(
            relativePath: cleanPath,
            bytes: bytes,
          ),
        );
      }
    }

    if (!completer.isCompleted) {
      completer.complete(results);
    }
  });

  input.click();
  return completer.future;
}

Future<Uint8List?> _readFileBytes(html.File file) {
  final completer = Completer<Uint8List?>();
  final reader = html.FileReader();
  reader.onLoadEnd.listen((_) {
    final res = reader.result;
    if (res is Uint8List) {
      completer.complete(res);
    } else if (res is ByteBuffer) {
      completer.complete(res.asUint8List());
    } else if (res is List<int>) {
      completer.complete(Uint8List.fromList(res));
    } else {
      completer.complete(null);
    }
  });
  reader.onError.listen((_) => completer.complete(null));
  reader.readAsArrayBuffer(file);
  return completer.future;
}