import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart';

/// Servicio para comprimir videos pesados (1080p/4K) a resolución optimizada (720p/480p)
/// reduce archivos de 200 MB a ~10-15 MB como Facebook/Instagram.
class VideoCompressorService {
  VideoCompressorService._();

  /// Comprime un archivo de video local antes de subirlo a Firebase Storage.
  /// Retorna el archivo comprimido [File], o el archivo original si no se pudo comprimir.
  static Future<File?> compressVideo({
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    if (kIsWeb) {
      // En Web el navegador maneja la carga por streaming de bytes
      return file;
    }

    Subscription? subscription;
    try {
      if (onProgress != null) {
        subscription = VideoCompress.compressProgress$.subscribe((progress) {
          onProgress(progress / 100.0);
        });
      }

      final info = await VideoCompress.compressVideo(
        file.path,
        quality: VideoQuality.MediumQuality, // 720p / 480p optimizado para móviles
        deleteOrigin: false,
        includeAudio: true,
      );

      if (info != null && info.file != null) {
        final origMb = (file.lengthSync() / (1024 * 1024)).toStringAsFixed(1);
        final compMb = (info.file!.lengthSync() / (1024 * 1024)).toStringAsFixed(1);
        debugPrint('🎬 Video comprimido exitosamente: de $origMb MB a $compMb MB');
        return info.file;
      }
    } catch (e) {
      debugPrint('Error durante la compresión del video: $e. Usando archivo original.');
    } finally {
      subscription?.unsubscribe();
    }
    return file;
  }

  /// Cancela cualquier proceso de compresión activo.
  static Future<void> cancelCompression() async {
    try {
      await VideoCompress.cancelCompression();
    } catch (_) {}
  }
}
