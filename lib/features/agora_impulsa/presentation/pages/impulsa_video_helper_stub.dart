import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'impulsa_video_helper.dart';

Future<ImpulsaProcessedVideoResult?> processImpulsaVideoOnWeb({
  required Uint8List rawBytes,
  required String originalMimeType,
  bool Function()? isCancelled,
  void Function(double progress, String status)? onProgress,
}) async {
  return null;
}

Widget buildImpulsaVideoPlayer({
  required Uint8List videoBytes,
  required String mimeType,
  required String viewId,
}) {
  return Container(
    color: const Color(0xFF0B1210),
    alignment: Alignment.center,
    child: const Icon(Icons.videocam_rounded, color: Colors.white70, size: 32),
  );
}

Widget buildImpulsaVideoUrlPlayer({
  required ImpulsaParsedVideoUrl parsed,
  required String viewId,
}) {
  return Container(
    color: const Color(0xFF0B1210),
    alignment: Alignment.center,
    child: Text(
      'Video (${parsed.providerLabel}): ${parsed.embedUrl}',
      style: const TextStyle(color: Colors.white70, fontSize: 12),
      textAlign: TextAlign.center,
    ),
  );
}