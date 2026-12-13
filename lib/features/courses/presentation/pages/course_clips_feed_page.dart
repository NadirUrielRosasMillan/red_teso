import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:red_teso/core/theme/app_theme.dart';
import 'package:red_teso/features/courses/domain/models/course_model.dart';
import 'package:red_teso/features/courses/presentation/pages/course_detail_page.dart';
import 'package:red_teso/features/courses/presentation/pages/course_xray_player_page.dart';
import 'package:red_teso/features/courses/presentation/widgets/ethical_hacking_reel_scene.dart';
import 'package:red_teso/features/company/presentation/pages/student_detail_view_page.dart';
import 'package:red_teso/features/courses_local/data/local_course_store.dart';
import 'package:red_teso/features/courses_local/models/local_course.dart';

/// Feed de Cortos / Clips verticales estilo TikTok / Netflix Fast Laughs
/// Permite a las empresas deslizar de forma rápida e interactiva por demostraciones
/// de los cursos de la universidad y proyectos creados por los alumnos.
class CourseClipsFeedPage extends StatefulWidget {
  final List<CourseModel> courses;

  const CourseClipsFeedPage({
    super.key,
    required this.courses,
  });

  @override
  State<CourseClipsFeedPage> createState() => _CourseClipsFeedPageState();
}

class _CourseClipsFeedPageState extends State<CourseClipsFeedPage> {
  late List<_ClipItemData> _allClips;
  int _currentClipIndex = 0;

  @override
  void initState() {
    super.initState();
    _allClips = [];

    final sourceCourses = widget.courses.isNotEmpty
        ? widget.courses
        : [
            for (final c in LocalCourseStore.instance.courses)
              CourseModel(
                id: c.id,
                title: c.title,
                category: c.category,
                description: c.summary.isNotEmpty ? c.summary : c.description,
                duration: c.duration,
                price: c.price > 0
                    ? '\$${c.price.toStringAsFixed(0)} ${c.currency}'
                    : 'Gratis',
                level: c.level,
                bannerUrl: c.coverUrl,
                featuredStudents: const [],
                clips: c.clips.isNotEmpty
                    ? [
                        for (final clip in c.clips)
                          CourseClip(
                            id: clip.id,
                            title: clip.title,
                            subtitle: clip.subtitle,
                            videoUrl: clip.videoUrl,
                            thumbnailUrl: clip.thumbnailUrl,
                            courseId: c.id,
                            courseTitle: c.title,
                            likes: clip.likes,
                          )
                      ]
                    : [
                        CourseClip(
                          id: 'clip_${c.id}',
                          title: c.title,
                          subtitle: c.summary.isNotEmpty
                              ? c.summary
                              : c.description,
                          videoUrl: c.videoUrl.trim(),
                          thumbnailUrl: c.coverUrl,
                          courseId: c.id,
                          courseTitle: c.title,
                        )
                      ],
              )
          ];

    for (var course in sourceCourses) {
      if (course.clips.isNotEmpty) {
        for (var clip in course.clips) {
          _allClips.add(_ClipItemData(clip: clip, course: course));
        }
      } else {
        // Si el curso no tiene clip explícito, crea un clip automático con su video
        _allClips.add(
          _ClipItemData(
            clip: CourseClip(
              id: 'clip_${course.id}',
              title: course.title,
              subtitle: course.description,
              videoUrl: course.bannerUrl,
              thumbnailUrl: course.bannerUrl,
              courseId: course.id,
              courseTitle: course.title,
            ),
            course: course,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _ReelsVideoManager.disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_allClips.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(
          child: Text('No hay clips disponibles actualmente', style: GoogleFonts.inter(color: Colors.white)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: PageView.builder(
        scrollDirection: Axis.vertical,
        itemCount: _allClips.length,
        onPageChanged: (index) {
          setState(() {
            _currentClipIndex = index;
          });
          _ReelsVideoManager.onPageChange(
            currentIndex: index,
            allClips: _allClips,
          );
        },
        itemBuilder: (context, index) {
          final item = _allClips[index];
          return _SingleClipVideoWidget(
            key: ValueKey(item.clip.id),
            item: item,
            isCurrentPage: index == _currentClipIndex,
          );
        },
      ),
    );
  }
}

class _SingleClipVideoWidget extends StatefulWidget {
  final _ClipItemData item;
  final bool isCurrentPage;

  const _SingleClipVideoWidget({
    super.key,
    required this.item,
    required this.isCurrentPage,
  });

  @override
  State<_SingleClipVideoWidget> createState() => _SingleClipVideoWidgetState();
}

class _SingleClipVideoWidgetState extends State<_SingleClipVideoWidget> {
  VideoPlayerController? _videoController;
  bool _isInitialized = false;
  bool _showEthicalHackingScene = false;
  bool _fitCover = true;

  bool get _isHorizontal =>
      _isInitialized &&
      _videoController != null &&
      _videoController!.value.aspectRatio > 1.2;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    final clip = widget.item.clip;
    final url = clip.videoUrl;

    if (url.trim().isEmpty ||
        url.contains('youtube.com') ||
        url.contains('youtu.be')) {
      if (mounted) setState(() => _showEthicalHackingScene = true);
      return;
    }

    final cachedController = _ReelsVideoManager.getController(clip.id);
    if (cachedController != null) {
      _videoController = cachedController;
      if (mounted) {
        setState(() {
          _isInitialized = cachedController.value.isInitialized;
          _showEthicalHackingScene = !cachedController.value.isInitialized;
        });
      }
      if (widget.isCurrentPage && cachedController.value.isInitialized) {
        cachedController.play();
      }
      return;
    }

    final controller = await _ReelsVideoManager.getOrInitController(
      clip: clip,
      autoPlay: widget.isCurrentPage,
    );

    if (mounted) {
      if (controller != null && controller.value.isInitialized) {
        setState(() {
          _videoController = controller;
          _isInitialized = true;
          _showEthicalHackingScene = false;
        });
      } else {
        setState(() {
          _showEthicalHackingScene = true;
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant _SingleClipVideoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCurrentPage != oldWidget.isCurrentPage && _videoController != null && _isInitialized) {
      if (widget.isCurrentPage) {
        _videoController!.play();
      } else {
        _videoController!.pause();
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.item.clip;
    final course = widget.item.course;

    return Stack(
      children: [
        // 1. REPRODUCCIÓN DE VIDEO REAL EN PANTALLA COMPLETA VERTICAL / HORIZONTAL
        Positioned.fill(
          child: _isInitialized && _videoController != null
              ? FittedBox(
                  fit: _fitCover ? BoxFit.cover : BoxFit.contain,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: _videoController!.value.size.width,
                    height: _videoController!.value.size.height,
                    child: VideoPlayer(_videoController!),
                  ),
                )
              : _showEthicalHackingScene
                  ? EthicalHackingReelScene(title: clip.title)
                  : Stack(
                      children: [
                        Positioned.fill(child: _buildFallbackThumbnail(clip.thumbnailUrl)),
                        const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 12),
                              Text(
                                'Cargando Reel de video...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
        ),

        // Botón flotante para videos horizontales 16:9 estilo TikTok / Shorts
        if (_isHorizontal)
          Positioned(
            bottom: 120,
            left: 20,
            child: InkWell(
              onTap: () => setState(() => _fitCover = !_fitCover),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white38),
                  boxShadow: const [
                    BoxShadow(color: Colors.black45, blurRadius: 10),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _fitCover ? Icons.fullscreen_rounded : Icons.crop_free_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _fitCover ? '🔄 Ver en horizontal (16:9)' : '📐 Rellenar pantalla',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 2. DEGRADADO OSCURO INFERIOR Y SUPERIOR TIPO TIKTOK
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.5),
                  Colors.transparent,
                  Colors.black.withOpacity(0.85),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.4, 0.95],
              ),
            ),
          ),
        ),

        // 3. BADGE DEL CURSO TESOEM Y CONTROLES SUPERIORES
        Positioned(
          top: 50,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.school_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'CURSO TESOEM • ${course.category}',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.swipe_vertical_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      'Desliza',
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 4. BARRA DE ACCIONES LATERALES (LIKES, X-RAY, COMPARTIR)
        Positioned(
          right: 16,
          bottom: 110,
          child: Column(
            children: [
              _buildActionButton(
                icon: Icons.favorite_rounded,
                color: Colors.redAccent,
                label: clip.likes.toString(),
                onTap: () {},
              ),
              const SizedBox(height: 20),

              // Botón X-Ray Talento
              _buildActionButton(
                icon: Icons.blur_on_rounded,
                color: AppTheme.accentColor,
                label: 'X-Ray',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CourseXRayPlayerPage(course: course),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),

              // Botón Compartir
              _buildActionButton(
                icon: Icons.share_rounded,
                color: Colors.white,
                label: 'Enviar',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enlace de curso copiado')),
                  );
                },
              ),
            ],
          ),
        ),

        // 5. INFORMACIÓN DEL CLIP, TÍTULO Y REDIRECCIÓN A DETALLES DEL CURSO
        Positioned(
          left: 16,
          right: 80,
          bottom: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (course.featuredStudents.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    final student = course.featuredStudents.first;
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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircleAvatar(
                          radius: 10,
                          backgroundColor: AppTheme.guinda,
                          child: Icon(Icons.person, size: 12, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Talento: ${course.featuredStudents.first.name}',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 10),
                      ],
                    ),
                  ),
                ),

              // Título del Corto
              Text(
                clip.title,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),

              const SizedBox(height: 6),

              // Subtítulo / Descripción
              Text(
                clip.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),

              const SizedBox(height: 16),

              // REDIRECCIÓN A INFORMACIÓN Y DETALLES DEL CURSO (Ficha Técnica + Cotización)
              GestureDetector(
                onTap: () {
                  _videoController?.pause();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CourseDetailPage(course: course),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.dorado,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withOpacity(0.5),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'VER INFORMACIÓN DEL CURSO 🎓',
                        style: GoogleFonts.outfit(
                          color: Colors.black,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.black, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackThumbnail(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[900]),
      );
    } else if (!kIsWeb && url.isNotEmpty && File(url).existsSync()) {
      return Image.file(
        File(url),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[900]),
      );
    }
    return Container(color: Colors.grey[900]);
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.4),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClipItemData {
  final CourseClip clip;
  final CourseModel course;

  _ClipItemData({required this.clip, required this.course});
}

class _ReelsVideoManager {
  static final Map<String, VideoPlayerController> _cache = {};
  static final Map<String, bool> _initialized = {};

  static VideoPlayerController? getController(String clipId) => _cache[clipId];

  static Future<VideoPlayerController?> getOrInitController({
    required CourseClip clip,
    required bool autoPlay,
  }) async {
    final clipId = clip.id;
    final url = clip.videoUrl;

    if (url.trim().isEmpty ||
        url.contains('youtube.com') ||
        url.contains('youtu.be')) {
      return null;
    }

    if (_cache.containsKey(clipId)) {
      final controller = _cache[clipId]!;
      if (autoPlay && controller.value.isInitialized) {
        controller.play();
      } else {
        controller.pause();
      }
      return controller;
    }

    try {
      VideoPlayerController controller;
      if (url.startsWith('http://') || url.startsWith('https://')) {
        controller = VideoPlayerController.networkUrl(Uri.parse(url));
      } else if (!kIsWeb && url.isNotEmpty && File(url).existsSync()) {
        controller = VideoPlayerController.file(File(url));
      } else {
        return null;
      }

      _cache[clipId] = controller;
      await controller.initialize();
      controller.setLooping(false);

      final startMs = clip.startSeconds * 1000;
      final durMs = clip.durationSeconds > 0 ? clip.durationSeconds * 1000 : 15000;
      final maxMs = startMs + durMs;

      if (startMs > 0) {
        await controller.seekTo(Duration(milliseconds: startMs));
      }

      controller.addListener(() {
        if (controller.value.isInitialized && controller.value.isPlaying) {
          final pos = controller.value.position.inMilliseconds;
          if (pos >= maxMs || pos < startMs) {
            controller.seekTo(Duration(milliseconds: startMs));
          }
        }
      });

      _initialized[clipId] = true;

      if (autoPlay) {
        await controller.play();
      }
      return controller;
    } catch (e) {
      debugPrint('Error en cache de video reel: $e');
      _cache.remove(clipId)?.dispose();
      _initialized.remove(clipId);
      return null;
    }
  }

  static void onPageChange({
    required int currentIndex,
    required List<_ClipItemData> allClips,
  }) {
    for (var i = 0; i < allClips.length; i++) {
      final clipId = allClips[i].clip.id;
      final controller = _cache[clipId];

      if (i == currentIndex) {
        if (controller != null && controller.value.isInitialized) {
          controller.play();
        }
      } else {
        controller?.pause();
      }

      if (i == currentIndex + 1 || i == currentIndex - 1) {
        if (!hasController(clipId)) {
          getOrInitController(clip: allClips[i].clip, autoPlay: false);
        }
      }

      if ((i - currentIndex).abs() > 3) {
        _cache.remove(clipId)?.dispose();
        _initialized.remove(clipId);
      }
    }
  }

  static bool hasController(String clipId) => _cache.containsKey(clipId);

  static void disposeAll() {
    for (final controller in _cache.values) {
      controller.dispose();
    }
    _cache.clear();
    _initialized.clear();
  }
}
