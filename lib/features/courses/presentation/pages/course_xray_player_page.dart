import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:red_teso/core/theme/app_theme.dart';
import 'package:red_teso/features/courses/domain/models/course_model.dart';
import 'package:red_teso/features/courses/presentation/widgets/course_quote_modal.dart';
import 'package:red_teso/features/courses/presentation/widgets/ethical_hacking_reel_scene.dart';
import 'package:red_teso/features/company/presentation/pages/student_detail_view_page.dart';

/// Reproductor de Video Interactivo con interfaz X-Ray estilo Apple TV+
class CourseXRayPlayerPage extends StatefulWidget {
  final CourseModel course;

  const CourseXRayPlayerPage({
    super.key,
    required this.course,
  });

  @override
  State<CourseXRayPlayerPage> createState() => _CourseXRayPlayerPageState();
}

class _CourseXRayPlayerPageState extends State<CourseXRayPlayerPage> {
  VideoPlayerController? _videoController;
  bool _isInitialized = false;
  bool _isPlaying = true;
  bool _showXRay = true;
  bool _showEthicalHackingScene = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    final videoPathOrUrl = widget.course.clips.isNotEmpty
        ? widget.course.clips.first.videoUrl
        : '';

    if (videoPathOrUrl.trim().isEmpty) {
      if (mounted) setState(() => _showEthicalHackingScene = true);
      return;
    }

    try {
      if (videoPathOrUrl.startsWith('http://') || videoPathOrUrl.startsWith('https://')) {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(videoPathOrUrl));
      } else if (!kIsWeb && videoPathOrUrl.isNotEmpty && File(videoPathOrUrl).existsSync()) {
        _videoController = VideoPlayerController.file(File(videoPathOrUrl));
      } else {
        if (mounted) setState(() => _showEthicalHackingScene = true);
        return;
      }

      await _videoController!.initialize();
      _videoController!.setLooping(true);
      await _videoController!.play();

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isPlaying = true;
        });
      }
    } catch (e) {
      debugPrint('Error al inicializar el reproductor de video: $e');
      await _videoController?.dispose();
      _videoController = null;
      if (mounted) setState(() => _showEthicalHackingScene = true);
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimaryLight,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.course.title,
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryLight,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Reproductor Interactivo X-Ray • TESOEM',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppTheme.nexusTextMuted,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.request_quote_rounded, color: AppTheme.nexusGreen),
            tooltip: 'Solicitar Cotización',
            onPressed: () {
              CourseQuoteModal.show(context, course: widget.course);
            },
          ),
          IconButton(
            icon: Icon(
              _showXRay ? Icons.subtitles_rounded : Icons.subtitles_outlined,
              color: _showXRay ? AppTheme.nexusGreen : AppTheme.nexusTextMuted,
            ),
            tooltip: 'Modo X-Ray Talento',
            onPressed: () {
              setState(() {
                _showXRay = !_showXRay;
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. ÁREA DE REPRODUCCIÓN DE VIDEO CON MARCO REAL
            Expanded(
              flex: 5,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _isInitialized && _videoController != null
                      ? SizedBox.expand(
                          child: FittedBox(
                            fit: BoxFit.cover,
                            clipBehavior: Clip.hardEdge,
                            child: SizedBox(
                              width: _videoController!.value.size.width,
                              height: _videoController!.value.size.height,
                              child: VideoPlayer(_videoController!),
                            ),
                          ),
                        )
                      : _showEthicalHackingScene
                          ? EthicalHackingReelScene(title: widget.course.title)
                          : _buildFallbackBanner(),

                  // Overlay oscuro de reproducción
                  if (!_showEthicalHackingScene) Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withOpacity(0.2),
                          Colors.black.withOpacity(0.65),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),

                  // Botón central Play/Pause interactivo
                  if (!_showEthicalHackingScene) GestureDetector(
                    onTap: () {
                      if (_videoController != null && _isInitialized) {
                        setState(() {
                          if (_videoController!.value.isPlaying) {
                            _videoController!.pause();
                            _isPlaying = false;
                            _showXRay = true;
                          } else {
                            _videoController!.play();
                            _isPlaying = true;
                          }
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.25),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withOpacity(0.5), width: 2),
                      ),
                      child: Icon(
                        _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                    ),
                  ),

                  // Badge de Apple TV+ Style X-Ray
                  Positioned(
                    top: 16,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.accentColor, width: 1),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.blur_on_rounded, color: AppTheme.accentColor, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'X-RAY TALENTO',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Barra de progreso interactiva
                  if (_isInitialized && _videoController != null)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: ValueListenableBuilder<VideoPlayerValue>(
                        valueListenable: _videoController!,
                        builder: (context, value, child) {
                          final duration = value.duration.inMilliseconds;
                          final position = value.position.inMilliseconds;
                          double progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;

                          return SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                              activeTrackColor: AppTheme.primaryColor,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: progress,
                              onChanged: (val) {
                                final newPosition = (val * duration).toInt();
                                _videoController!.seekTo(Duration(milliseconds: newPosition));
                              },
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),

            // 2. PANEL INTERACTIVO APPLE TV+ X-RAY (TALENTO EN ESCENA)
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              height: _showXRay ? 280 : 60,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: const Border(top: BorderSide(color: AppTheme.borderLight)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppTheme.nexusGreenLight.withOpacity(0.4),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.people_alt_rounded,
                                  color: AppTheme.nexusGreen,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'TALENTO EN ESTA ESCENA (${widget.course.featuredStudents.length})',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryLight,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: Icon(
                              _showXRay ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded,
                              color: AppTheme.nexusTextMuted,
                            ),
                            onPressed: () {
                              setState(() {
                                _showXRay = !_showXRay;
                              });
                            },
                          ),
                        ],
                      ),

                      if (_showXRay) ...[
                        const SizedBox(height: 14),

                        if (widget.course.featuredStudents.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'Este curso corporativo es impartido por el cuerpo docente verificado del TESOEM.',
                              style: GoogleFonts.inter(color: AppTheme.nexusTextMuted, fontSize: 13),
                            ),
                          )
                        else
                          SizedBox(
                            height: 170,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: widget.course.featuredStudents.length,
                              itemBuilder: (context, index) {
                                final student = widget.course.featuredStudents[index];

                                return Container(
                                  width: 260,
                                  margin: const EdgeInsets.only(right: 14),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceLight,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: AppTheme.borderLight,
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 22,
                                            backgroundImage: student.avatarUrl.isNotEmpty
                                                ? NetworkImage(student.avatarUrl)
                                                : null,
                                            child: student.avatarUrl.isEmpty
                                                ? Text(student.name[0])
                                                : null,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  student.name,
                                                  style: GoogleFonts.outfit(
                                                    color: AppTheme.textPrimaryLight,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  student.roleInCourse,
                                                  style: GoogleFonts.inter(
                                                    color: AppTheme.nexusGreen,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: AppTheme.borderLight),
                                        ),
                                        child: Text(
                                          '🎓 ${student.career} • GPA: ${student.gpa}',
                                          style: GoogleFonts.inter(
                                            color: AppTheme.nexusTextMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),

                                      GestureDetector(
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => StudentDetailViewPage(
                                                student: {
                                                  'name': student.name,
                                                  'modality': 'Residencias',
                                                  'gpa': student.gpa,
                                                  'gender': 'Femenino',
                                                  'speaksEnglish': true,
                                                  'career': student.career,
                                                  'role': student.roleInCourse,
                                                },
                                              ),
                                            ),
                                          );
                                        },
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          decoration: BoxDecoration(
                                            color: AppTheme.nexusGreenLight,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Center(
                                            child: Text(
                                              'Ver Perfil Completo 👤',
                                              style: GoogleFonts.outfit(
                                                color: Colors.black,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackBanner() {
    final url = widget.course.bannerUrl;
    ImageProvider? imageProvider;

    if (url.startsWith('http://') || url.startsWith('https://')) {
      imageProvider = NetworkImage(url);
    } else if (!kIsWeb && url.isNotEmpty && File(url).existsSync()) {
      imageProvider = FileImage(File(url));
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.textPrimaryLight,
        image: imageProvider != null
            ? DecorationImage(
                image: imageProvider,
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: const Center(
        child: CircularProgressIndicator(color: AppTheme.accentColor),
      ),
    );
  }
}
