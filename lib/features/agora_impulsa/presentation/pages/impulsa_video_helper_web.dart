// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'dart:web_audio' as web_audio;
import 'package:flutter/material.dart';
import 'impulsa_video_helper.dart';

int _videoViewCounter = 0;

Future<ImpulsaProcessedVideoResult?> processImpulsaVideoOnWeb({
  required Uint8List rawBytes,
  required String originalMimeType,
  bool Function()? isCancelled,
  void Function(double progress, String status)? onProgress,
}) async {
  onProgress?.call(0.02, 'Analizando duración y audio del video...');

  final sourceBlob = html.Blob([rawBytes], originalMimeType);
  final sourceUrl = html.Url.createObjectUrlFromBlob(sourceBlob);

  // Importante: muted=false y volume=1.0 para que Chrome extraiga el audio real;
  // al enrutarlo solo a MediaStreamDestination (sin conectar a audioCtx.destination)
  // NO suena en las bocinas mientras se procesa.
  final video = html.VideoElement()
    ..src = sourceUrl
    ..muted = false
    ..defaultMuted = false
    ..volume = 1.0
    ..setAttribute('playsinline', 'true')
    ..preload = 'auto'
    ..style.position = 'fixed'
    ..style.left = '-9999px'
    ..style.width = '1px'
    ..style.height = '1px';

  html.document.body?.append(video);
  web_audio.AudioContext? audioCtx;
  web_audio.MediaElementAudioSourceNode? mediaSource;

  try {
    await video.onLoadedMetadata.first.timeout(const Duration(seconds: 15));
    if (isCancelled?.call() == true) return null;

    final double rawDuration = (video.duration.isFinite && video.duration > 0)
        ? video.duration.toDouble()
        : 30.0;
    final bool wasTrimmed = rawDuration > kImpulsaMaxVideoSeconds;
    final double targetDuration =
    wasTrimmed ? kImpulsaMaxVideoSeconds : rawDuration;

    // Si dura <= 3:00 min y pesa <= 2.2 MB, se sube directo conservando audio y calidad original
    const int fastDirectBytesLimit = 2200 * 1024;
    if (!wasTrimmed && rawBytes.length <= fastDirectBytesLimit) {
      onProgress?.call(1.0, 'Video ligero listo');
      return ImpulsaProcessedVideoResult(
        bytes: rawBytes,
        mimeType: originalMimeType,
        durationSec: rawDuration.round(),
        wasTrimmed: false,
      );
    }

    final origW = video.videoWidth > 0 ? video.videoWidth : 480;
    final origH = video.videoHeight > 0 ? video.videoHeight : 270;

    // Escala compacta (440px ancho) para comprimir al máximo manteniendo nitidez
    const int targetW = 440;
    final rawH = ((origH / origW) * targetW).round().clamp(160, 360);
    final targetH = rawH.isEven ? rawH : rawH - 1;

    final canvas = html.CanvasElement(width: targetW, height: targetH);
    final ctx = canvas.context2D;
    final canvasStream = canvas.captureStream(14);
    final tracks = <html.MediaStreamTrack>[...canvasStream.getVideoTracks()];

    // Captura directa de audio desde el <video> mediante Web Audio API (en silencio)
    try {
      onProgress?.call(0.05, 'Conectando pista de audio...');
      audioCtx = web_audio.AudioContext();
      if (audioCtx.state == 'suspended') {
        await audioCtx.resume();
      }
      mediaSource = audioCtx.createMediaElementSource(video);
      final destNode = audioCtx.createMediaStreamDestination();
      mediaSource.connectNode(destNode);
      final audioTracks = destNode.stream?.getAudioTracks() ?? const [];
      tracks.addAll(audioTracks);
    } catch (_) {
      try {
        final dynamic dynVideo = video;
        final html.MediaStream? directStream =
        dynVideo.captureStream() as html.MediaStream?;
        final fallbackAudio = directStream?.getAudioTracks() ?? const [];
        tracks.addAll(fallbackAudio);
      } catch (_) {}
    }

    if (isCancelled?.call() == true) return null;

    final combinedStream = html.MediaStream(tracks);
    final bool hasAudioTrack = combinedStream.getAudioTracks().isNotEmpty;

    String mimeType = 'video/webm';
    if (hasAudioTrack &&
        html.MediaRecorder.isTypeSupported('video/webm;codecs=vp8,opus')) {
      mimeType = 'video/webm;codecs=vp8,opus';
    } else if (hasAudioTrack &&
        html.MediaRecorder.isTypeSupported('video/webm;codecs=vp9,opus')) {
      mimeType = 'video/webm;codecs=vp9,opus';
    } else if (html.MediaRecorder.isTypeSupported('video/webm;codecs=vp8')) {
      mimeType = 'video/webm;codecs=vp8';
    }

    final recorder = html.MediaRecorder(combinedStream, {
      'mimeType': mimeType,
      'videoBitsPerSecond': 145000,
      if (hasAudioTrack) 'audioBitsPerSecond': 32000,
    });

    final chunks = <html.Blob>[];
    final stoppedCompleter = Completer<void>();

    recorder.addEventListener('dataavailable', (html.Event e) {
      final d = (e as html.BlobEvent).data;
      if (d != null && d.size > 0) chunks.add(d);
    });
    recorder.addEventListener('stop', (html.Event _) {
      if (!stoppedCompleter.isCompleted) stoppedCompleter.complete();
    });

    video.currentTime = 0;
    try {
      await video.onSeeked.first.timeout(const Duration(seconds: 2));
    } catch (_) {}

    ctx.drawImageScaled(video, 0, 0, targetW, targetH);

    recorder.start(400);
    await video.play();

    final drawTimer = Timer.periodic(const Duration(milliseconds: 70), (_) {
      if (!video.paused && !video.ended) {
        ctx.drawImageScaled(video, 0, 0, targetW, targetH);
      }
    });

    final finishedCompleter = Completer<void>();
    final progressTimer = Timer.periodic(const Duration(milliseconds: 120), (t) {
      if (isCancelled?.call() == true) {
        t.cancel();
        if (!finishedCompleter.isCompleted) finishedCompleter.complete();
        return;
      }

      final double current = video.currentTime.toDouble();
      final double pct =
      (current / targetDuration).clamp(0.05, 0.98).toDouble();
      final curStr = _fmtClock(current.clamp(0.0, targetDuration).toDouble());
      final totStr = _fmtClock(targetDuration);

      onProgress?.call(
        pct,
        wasTrimmed
            ? 'Recortando a 3:00 min y comprimiendo: ${(pct * 100).round()}% ($curStr / $totStr)'
            : 'Comprimiendo video con audio: ${(pct * 100).round()}% ($curStr / $totStr)',
      );

      if (current >= targetDuration || video.ended) {
        t.cancel();
        if (!finishedCompleter.isCompleted) finishedCompleter.complete();
      }
    });

    final maxWaitSec = (targetDuration + 10).ceil().clamp(15, 210);
    await finishedCompleter.future.timeout(
      Duration(seconds: maxWaitSec),
      onTimeout: () {},
    );

    progressTimer.cancel();
    drawTimer.cancel();
    final double recordedSec =
    video.currentTime.clamp(1.0, targetDuration).toDouble();
    video.pause();

    if (recorder.state != 'inactive') {
      recorder.stop();
    }
    await stoppedCompleter.future.timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );

    if (isCancelled?.call() == true || chunks.isEmpty) return null;

    onProgress?.call(0.99, 'Optimizando controles de reproducción...');
    final outBlob = html.Blob(chunks, 'video/webm');
    final rawOutBytes = await _blobToUint8List(outBlob);
    if (rawOutBytes == null || rawOutBytes.isEmpty) return null;

    final seekableBytes =
    _injectWebmDuration(rawOutBytes, recordedSec * 1000.0);

    return ImpulsaProcessedVideoResult(
      bytes: seekableBytes,
      mimeType: 'video/webm',
      durationSec: recordedSec.round(),
      wasTrimmed: wasTrimmed,
    );
  } catch (_) {
    return null;
  } finally {
    try {
      mediaSource?.disconnect();
    } catch (_) {}
    try {
      await audioCtx?.close();
    } catch (_) {}
    video.remove();
    html.Url.revokeObjectUrl(sourceUrl);
  }
}

String _fmtClock(double seconds) {
  final total = seconds.truncate();
  final min = (total ~/ 60).toString().padLeft(2, '0');
  final sec = (total % 60).toString().padLeft(2, '0');
  return '$min:$sec';
}

Uint8List _injectWebmDuration(Uint8List bytes, double durationMs) {
  try {
    int infoIdx = -1;
    final searchLimit = bytes.length < 4096 ? bytes.length - 8 : 4096;
    for (int i = 0; i < searchLimit; i++) {
      if (bytes[i] == 0x15 &&
          bytes[i + 1] == 0x49 &&
          bytes[i + 2] == 0xA9 &&
          bytes[i + 3] == 0x66) {
        infoIdx = i;
        break;
      }
    }
    if (infoIdx == -1) return bytes;

    final sizePos = infoIdx + 4;
    final firstSizeByte = bytes[sizePos];
    int vintLen = 0;
    int mask = 0;
    if ((firstSizeByte & 0x80) != 0) {
      vintLen = 1;
      mask = 0x7F;
    } else if ((firstSizeByte & 0x40) != 0) {
      vintLen = 2;
      mask = 0x3F;
    } else if ((firstSizeByte & 0x20) != 0) {
      vintLen = 3;
      mask = 0x1F;
    } else if ((firstSizeByte & 0x10) != 0) {
      vintLen = 4;
      mask = 0x0F;
    } else {
      return bytes;
    }

    int infoSize = firstSizeByte & mask;
    for (int j = 1; j < vintLen; j++) {
      infoSize = (infoSize << 8) | bytes[sizePos + j];
    }

    final infoBodyStart = sizePos + vintLen;
    final infoBodyEnd = infoBodyStart + infoSize;
    if (infoBodyEnd > bytes.length) return bytes;

    for (int k = infoBodyStart; k < infoBodyEnd - 2; k++) {
      if (bytes[k] == 0x44 && bytes[k + 1] == 0x89) {
        return bytes;
      }
    }

    final durFloat = ByteData(8)..setFloat64(0, durationMs, Endian.big);
    final durElement = <int>[
      0x44,
      0x89,
      0x88,
      ...durFloat.buffer.asUint8List(),
    ];

    final newInfoSize = infoSize + durElement.length;
    final out = BytesBuilder(copy: false);
    out.add(bytes.sublist(0, sizePos));

    if (vintLen == 1 && newInfoSize <= 0x7E) {
      out.add([0x80 | newInfoSize]);
    } else if (vintLen <= 2 && newInfoSize <= 0x3FFE) {
      out.add([0x40 | ((newInfoSize >> 8) & 0x3F), newInfoSize & 0xFF]);
    } else if (vintLen <= 4 && newInfoSize <= 0x0FFFFFFE) {
      out.add([
        0x10 | ((newInfoSize >> 24) & 0x0F),
        (newInfoSize >> 16) & 0xFF,
        (newInfoSize >> 8) & 0xFF,
        newInfoSize & 0xFF,
      ]);
    } else {
      return bytes;
    }

    out.add(bytes.sublist(infoBodyStart, infoBodyEnd));
    out.add(durElement);
    out.add(bytes.sublist(infoBodyEnd));
    return out.toBytes();
  } catch (_) {
    return bytes;
  }
}

Future<Uint8List?> _blobToUint8List(html.Blob blob) {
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
  reader.readAsArrayBuffer(blob);
  return completer.future;
}

Widget buildImpulsaVideoPlayer({
  required Uint8List videoBytes,
  required String mimeType,
  required String viewId,
}) {
  return _WebImpulsaVideoBox(
    key: ValueKey('$viewId-${videoBytes.length}-$mimeType'),
    videoBytes: videoBytes,
    mimeType: mimeType,
    viewId: viewId,
  );
}

Widget buildImpulsaVideoUrlPlayer({
  required ImpulsaParsedVideoUrl parsed,
  required String viewId,
}) {
  return _WebImpulsaUrlVideoBox(
    key: ValueKey('$viewId-${parsed.embedUrl}'),
    parsed: parsed,
    viewId: viewId,
  );
}

class _WebImpulsaVideoBox extends StatefulWidget {
  final Uint8List videoBytes;
  final String mimeType;
  final String viewId;

  const _WebImpulsaVideoBox({
    super.key,
    required this.videoBytes,
    required this.mimeType,
    required this.viewId,
  });

  @override
  State<_WebImpulsaVideoBox> createState() => _WebImpulsaVideoBoxState();
}

class _WebImpulsaVideoBoxState extends State<_WebImpulsaVideoBox> {
  late final String _registeredType;
  String? _blobUrl;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _registeredType =
    'impulsa-player-${widget.viewId}-${DateTime.now().microsecondsSinceEpoch}-${_videoViewCounter++}';

    try {
      final blob = html.Blob([widget.videoBytes], widget.mimeType);
      final url = html.Url.createObjectUrlFromBlob(blob);
      _blobUrl = url;

      ui_web.platformViewRegistry.registerViewFactory(_registeredType, (int _) {
        return html.VideoElement()
          ..src = url
          ..controls = true
          ..muted = false
          ..defaultMuted = false
          ..volume = 1.0
          ..loop = false
          ..autoplay = false
          ..preload = 'metadata'
          ..setAttribute('playsinline', 'true')
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.objectFit = 'contain'
          ..style.backgroundColor = '#0B1210';
      });
    } catch (_) {
      _hasError = true;
    }
  }

  @override
  void dispose() {
    final url = _blobUrl;
    if (url != null) {
      html.Url.revokeObjectUrl(url);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError || _blobUrl == null || widget.videoBytes.isEmpty) {
      return Container(
        color: const Color(0xFF0B1210),
        alignment: Alignment.center,
        child: const Icon(
          Icons.videocam_off_rounded,
          color: Colors.white54,
          size: 32,
        ),
      );
    }
    return HtmlElementView(viewType: _registeredType);
  }
}

class _WebImpulsaUrlVideoBox extends StatefulWidget {
  final ImpulsaParsedVideoUrl parsed;
  final String viewId;

  const _WebImpulsaUrlVideoBox({
    super.key,
    required this.parsed,
    required this.viewId,
  });

  @override
  State<_WebImpulsaUrlVideoBox> createState() => _WebImpulsaUrlVideoBoxState();
}

class _WebImpulsaUrlVideoBoxState extends State<_WebImpulsaUrlVideoBox> {
  late final String _registeredType;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _registeredType =
    'impulsa-embed-${widget.viewId}-${DateTime.now().microsecondsSinceEpoch}-${_videoViewCounter++}';

    try {
      ui_web.platformViewRegistry.registerViewFactory(_registeredType, (int _) {
        if (widget.parsed.isDirectVideoFile) {
          return html.VideoElement()
            ..src = widget.parsed.embedUrl
            ..controls = true
            ..muted = false
            ..defaultMuted = false
            ..volume = 1.0
            ..setAttribute('playsinline', 'true')
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.objectFit = 'contain'
            ..style.backgroundColor = '#0B1210';
        }

        return html.IFrameElement()
          ..src = widget.parsed.embedUrl
          ..style.border = 'none'
          ..style.width = '100%'
          ..style.height = '100%'
          ..style.backgroundColor = '#0B1210'
          ..setAttribute(
            'allow',
            'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen',
          )
          ..setAttribute('allowfullscreen', 'true');
      });
    } catch (_) {
      _hasError = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: const Color(0xFF0B1210),
        alignment: Alignment.center,
        child: const Icon(
          Icons.videocam_off_rounded,
          color: Colors.white54,
          size: 32,
        ),
      );
    }
    return HtmlElementView(viewType: _registeredType);
  }
}