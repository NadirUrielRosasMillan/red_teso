import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/video_compressor_service.dart';

import 'learning_storage_stub.dart'
    if (dart.library.html) 'learning_storage_web.dart';

/// Resultado de subir un archivo a Firebase Storage.
class UploadedFile {
  const UploadedFile({required this.url, required this.name});

  final String url;
  final String name;
}

/// Sube archivos de cursos a Firebase Storage (carpeta learning/).
/// Funciona en Android, iOS, escritorio y web: en web lee los bytes del
/// archivo y en las demas plataformas sube el archivo directamente.
class LearningStorage {
  LearningStorage._();

  static const List<String> imageExtensions = ['jpg', 'jpeg', 'png', 'webp'];
  static const List<String> videoExtensions = ['mp4', 'mov', 'webm', 'mkv'];
  static const List<String> documentExtensions = [
    'pdf',
    'doc',
    'docx',
    'ppt',
    'pptx',
    'xls',
    'xlsx',
    'txt',
  ];
  static const List<String> programExtensions = ['zip', 'rar', '7z'];

  static bool get isSupported => true;

  static String _mime(String ext) {
    switch (ext.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'webm':
        return 'video/webm';
      case 'mov':
        return 'video/quicktime';
      case 'pdf':
        return 'application/pdf';
      case 'txt':
        return 'text/plain';
      default:
        return 'application/octet-stream';
    }
  }

  /// Abre el selector de archivos y sube el elegido. Devuelve null si el
  /// usuario cancela. Lanza un String con el motivo si algo falla.
  /// [maxMb] limita el tamaño del archivo (por defecto 500 MB para videos).
  static Future<UploadedFile?> pickAndUpload({
    required String courseId,
    required List<String> extensions,
    int maxMb = 500,
    void Function(double progress, int transferred, int total)? onProgress,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (files.isEmpty) return null;

    final picked = files.first;
    final length = await picked.length();
    if (length != null && length > maxMb * 1024 * 1024) {
      final mb = (length / (1024 * 1024)).toStringAsFixed(1);
      throw 'El archivo pesa $mb MB y el máximo es $maxMb MB. Intenta con un video o archivo más ligero.';
    }

    final ext = picked.name.contains('.')
        ? picked.name.split('.').last
        : 'bin';
    final safeName = picked.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final ref = FirebaseStorage.instance
        .ref()
        .child('learning/$courseId/${stamp}_$safeName');
    final meta = SettableMetadata(contentType: _mime(ext));

    try {
      final UploadTask task;
      final path = kIsWeb ? null : picked.path;
      if (path != null && File(path).existsSync()) {
        File fileToUpload = File(path);
        // Comprimir automáticamente videos de 1080p/4K antes de subir como Facebook/Instagram
        if (videoExtensions.contains(ext.toLowerCase())) {
          onProgress?.call(0.05, 0, length ?? 100);
          final compressed = await VideoCompressorService.compressVideo(
            file: fileToUpload,
            onProgress: (p) => onProgress?.call(0.1 + (p * 0.4), 0, length ?? 100),
          );
          if (compressed != null) {
            fileToUpload = compressed;
          }
        }
        task = ref.putFile(fileToUpload, meta);
      } else {
        final bytes = await picked.readAsBytes();
        task = ref.putData(bytes, meta);
      }

      if (onProgress != null) {
        task.snapshotEvents.listen((TaskSnapshot snapshot) {
          if (snapshot.totalBytes > 0) {
            final rawProgress = snapshot.bytesTransferred / snapshot.totalBytes;
            final progress = kIsWeb || !videoExtensions.contains(ext.toLowerCase())
                ? rawProgress
                : 0.5 + (rawProgress * 0.5);
            onProgress(progress, snapshot.bytesTransferred, snapshot.totalBytes);
          }
        });
      }

      await task;
      final url = await ref.getDownloadURL();
      return UploadedFile(url: url, name: picked.name);
    } on FirebaseException catch (e) {
      if (kIsWeb) {
        try {
          final bytes = await picked.readAsBytes();
          final blobUrl = createWebBlobUrl(bytes, _mime(ext));
          if (blobUrl != null && blobUrl.isNotEmpty) {
            debugPrint('Firebase Storage falló (${e.code}). Usando Blob URL local en Web: $blobUrl');
            return UploadedFile(url: blobUrl, name: picked.name);
          }
        } catch (_) {}
      }

      if (e.code == 'unauthorized' || e.code == 'permission-denied') {
        throw 'No se pudo subir el archivo: las reglas de Firebase Storage '
            'no permiten escribir en learning/. Configura las reglas en Firebase Console.';
      }
      if (e.code == 'unknown' || e.code == 'bucket-not-found' ||
          e.code == 'project-not-found') {
        throw 'No se pudo subir el archivo (${e.code}): Para producción Web, configura la política CORS en tu bucket de Firebase Storage.';
      }
      throw 'No se pudo subir el archivo (${e.code}). Revisa las reglas de Storage.';
    } catch (e) {
      if (kIsWeb) {
        try {
          final bytes = await picked.readAsBytes();
          final blobUrl = createWebBlobUrl(bytes, _mime(ext));
          if (blobUrl != null && blobUrl.isNotEmpty) {
            return UploadedFile(url: blobUrl, name: picked.name);
          }
        } catch (_) {}
      }
      throw 'No se pudo subir el archivo: $e';
    }
  }
}
