import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'impulsa_video_helper_stub.dart'
if (dart.library.html) 'impulsa_video_helper_web.dart' as impl;

const double kImpulsaMaxVideoSeconds = 180.0; // Máximo 3 minutos (180 s)

class ImpulsaStoredVideo {
  final Uint8List bytes;
  final String mimeType;
  final int sizeKb;
  final int durationSec;

  const ImpulsaStoredVideo({
    required this.bytes,
    required this.mimeType,
    required this.sizeKb,
    this.durationSec = 0,
  });
}

class ImpulsaProcessedVideoResult {
  final Uint8List bytes;
  final String mimeType;
  final int durationSec;
  final bool wasTrimmed;

  const ImpulsaProcessedVideoResult({
    required this.bytes,
    required this.mimeType,
    required this.durationSec,
    required this.wasTrimmed,
  });
}

class ImpulsaParsedVideoUrl {
  final String embedUrl;
  final bool isDirectVideoFile;
  final String providerLabel;

  const ImpulsaParsedVideoUrl({
    required this.embedUrl,
    required this.isDirectVideoFile,
    required this.providerLabel,
  });
}

ImpulsaParsedVideoUrl? parseImpulsaVideoUrl(String? rawUrl) {
  final trimmed = (rawUrl ?? '').trim();
  if (trimmed.isEmpty) return null;

  final normalized =
  trimmed.startsWith('http://') || trimmed.startsWith('https://')
      ? trimmed
      : 'https://$trimmed';

  final uri = Uri.tryParse(normalized);
  if (uri == null || uri.host.isEmpty) return null;

  final host = uri.host.toLowerCase();

  // 1. YouTube (watch, youtu.be, shorts, embed)
  if (host.contains('youtube.com') || host.contains('youtu.be')) {
    String? videoId;
    if (host.contains('youtu.be')) {
      if (uri.pathSegments.isNotEmpty) {
        videoId = uri.pathSegments.first;
      }
    } else if (uri.pathSegments.contains('watch')) {
      videoId = uri.queryParameters['v'];
    } else if (uri.pathSegments.length >= 2 &&
        (uri.pathSegments[0] == 'embed' ||
            uri.pathSegments[0] == 'shorts' ||
            uri.pathSegments[0] == 'v')) {
      videoId = uri.pathSegments[1];
    }

    if (videoId != null && videoId.trim().isNotEmpty) {
      return ImpulsaParsedVideoUrl(
        embedUrl: 'https://www.youtube.com/embed/${videoId.trim()}?rel=0',
        isDirectVideoFile: false,
        providerLabel: 'YouTube',
      );
    }
  }

  // 2. Google Drive (/file/d/ID/view, /open?id=ID, /uc?id=ID)
  if (host.contains('drive.google.com')) {
    String? fileId;
    final dIdx = uri.pathSegments.indexOf('d');
    if (dIdx != -1 && dIdx + 1 < uri.pathSegments.length) {
      fileId = uri.pathSegments[dIdx + 1];
    } else {
      fileId = uri.queryParameters['id'];
    }

    if (fileId != null && fileId.trim().isNotEmpty) {
      return ImpulsaParsedVideoUrl(
        embedUrl: 'https://drive.google.com/file/d/${fileId.trim()}/preview',
        isDirectVideoFile: false,
        providerLabel: 'Google Drive',
      );
    }
  }

  // 3. Vimeo
  if (host.contains('vimeo.com')) {
    final numericSeg = uri.pathSegments.firstWhere(
          (s) => RegExp(r'^\d+$').hasMatch(s),
      orElse: () => '',
    );
    if (numericSeg.isNotEmpty) {
      return ImpulsaParsedVideoUrl(
        embedUrl: 'https://player.vimeo.com/video/$numericSeg',
        isDirectVideoFile: false,
        providerLabel: 'Vimeo',
      );
    }
  }

  // 4. Video directo (.mp4, .webm, .ogg)
  final lowerPath = uri.path.toLowerCase();
  if (lowerPath.endsWith('.mp4') ||
      lowerPath.endsWith('.webm') ||
      lowerPath.endsWith('.ogg') ||
      lowerPath.endsWith('.ogv')) {
    return ImpulsaParsedVideoUrl(
      embedUrl: normalized,
      isDirectVideoFile: true,
      providerLabel: 'Video MP4/WebM',
    );
  }

  return null;
}

String detectImpulsaVideoMimeType(String? fileName) {
  final lower = (fileName ?? '').toLowerCase().trim();
  if (lower.endsWith('.webm')) return 'video/webm';
  if (lower.endsWith('.ogg') || lower.endsWith('.ogv')) return 'video/ogg';
  return 'video/mp4';
}

Future<ImpulsaProcessedVideoResult?> processImpulsaVideoOnWeb({
  required Uint8List rawBytes,
  required String originalMimeType,
  bool Function()? isCancelled,
  void Function(double progress, String status)? onProgress,
}) {
  return impl.processImpulsaVideoOnWeb(
    rawBytes: rawBytes,
    originalMimeType: originalMimeType,
    isCancelled: isCancelled,
    onProgress: onProgress,
  );
}

class ImpulsaFullVideoRepo {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const int _chunkSize = 550000;

  static Future<void> saveFullVideo({
    required String projectId,
    required Uint8List videoBytes,
    required String mimeType,
    required int durationSec,
  }) async {
    final base64Data = base64Encode(videoBytes);
    final docRef = _db.collection('agora_impulsa_videos').doc(projectId);
    final chunksCol = docRef.collection('chunks');

    final oldChunks = await chunksCol.get();
    if (oldChunks.docs.isNotEmpty) {
      await Future.wait(oldChunks.docs.map((d) => d.reference.delete()));
    }

    if (base64Data.length <= _chunkSize) {
      await docRef.set({
        'videoBase64': base64Data,
        'mimeType': mimeType,
        'durationSec': durationSec,
        'totalChunks': 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return;
    }

    final totalChunks = (base64Data.length / _chunkSize).ceil();
    await docRef.set({
      'videoBase64': '',
      'mimeType': mimeType,
      'durationSec': durationSec,
      'totalChunks': totalChunks,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    const int batchSize = 5;
    for (int startIdx = 0; startIdx < totalChunks; startIdx += batchSize) {
      final endIdx = (startIdx + batchSize < totalChunks)
          ? startIdx + batchSize
          : totalChunks;
      final futures = <Future<void>>[];
      for (int i = startIdx; i < endIdx; i++) {
        final start = i * _chunkSize;
        final end = (start + _chunkSize < base64Data.length)
            ? start + _chunkSize
            : base64Data.length;
        futures.add(
          chunksCol.doc('$i').set({
            'index': i,
            'data': base64Data.substring(start, end),
          }),
        );
      }
      await Future.wait(futures);
    }
  }

  static Future<ImpulsaStoredVideo?> loadFullVideo(String projectId) async {
    final docRef = _db.collection('agora_impulsa_videos').doc(projectId);
    final doc = await docRef.get();
    if (!doc.exists) return null;

    final data = doc.data() ?? const <String, dynamic>{};
    final mimeType = (data['mimeType'] ?? 'video/mp4').toString();
    final durationSec =
    (data['durationSec'] is num) ? (data['durationSec'] as num).toInt() : 0;
    final totalChunks =
    (data['totalChunks'] is num) ? (data['totalChunks'] as num).toInt() : 1;

    String fullB64 = '';
    if (totalChunks <= 1) {
      fullB64 = (data['videoBase64'] ?? '').toString();
    } else {
      final chunkSnap = await docRef.collection('chunks').orderBy('index').get();
      final buffer = StringBuffer();
      for (final c in chunkSnap.docs) {
        buffer.write((c.data()['data'] ?? '').toString());
      }
      fullB64 = buffer.toString();
    }

    if (fullB64.isEmpty) return null;
    final decodedBytes = base64Decode(fullB64);
    return ImpulsaStoredVideo(
      bytes: decodedBytes,
      mimeType: mimeType,
      sizeKb: (decodedBytes.length / 1024).ceil(),
      durationSec: durationSec,
    );
  }

  static Future<void> deleteFullVideo(String projectId) async {
    final docRef = _db.collection('agora_impulsa_videos').doc(projectId);
    final oldChunks = await docRef.collection('chunks').get();
    if (oldChunks.docs.isNotEmpty) {
      await Future.wait(oldChunks.docs.map((d) => d.reference.delete()));
    }
    await docRef.delete();
  }
}

class ImpulsaVideoPlayer extends StatelessWidget {
  final Uint8List? videoBytes;
  final String mimeType;
  final String? videoUrl;
  final String viewId;

  const ImpulsaVideoPlayer({
    super.key,
    this.videoBytes,
    this.mimeType = 'video/mp4',
    this.videoUrl,
    required this.viewId,
  });

  @override
  Widget build(BuildContext context) {
    final parsed = parseImpulsaVideoUrl(videoUrl);
    if (parsed != null) {
      return impl.buildImpulsaVideoUrlPlayer(
        parsed: parsed,
        viewId: viewId,
      );
    }

    if (videoBytes != null && videoBytes!.isNotEmpty) {
      return impl.buildImpulsaVideoPlayer(
        videoBytes: videoBytes!,
        mimeType: mimeType,
        viewId: viewId,
      );
    }

    return Container(
      color: const Color(0xFF0B1210),
      alignment: Alignment.center,
      child: const Text(
        'Enlace o archivo de video no disponible',
        style: TextStyle(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}