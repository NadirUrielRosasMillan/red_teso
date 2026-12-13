import 'package:flutter/material.dart';
import 'package:red_teso/features/courses/domain/models/course_model.dart' as legacy;
import 'package:red_teso/features/courses/presentation/pages/course_clips_feed_page.dart';
import 'package:red_teso/features/courses/presentation/widgets/ai_course_assistant_modal.dart';

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'nexus_motion.dart';

/// Accesos al asistente de cursos y a sus reels para alumnos y empresas.
class CourseDiscoveryActions extends StatelessWidget {
  const CourseDiscoveryActions({super.key, required this.courses});

  final List<LocalCourse> courses;

  List<legacy.CourseModel> _legacyCourses() {
    final targetList = courses.isNotEmpty
        ? courses
        : LocalCourseStore.instance.courses;
    return [
      for (final course in targetList)
        legacy.CourseModel(
          id: course.id,
          title: course.title,
          category: course.category,
          description: course.summary.isNotEmpty
              ? course.summary
              : course.description,
          duration: course.duration,
          price: course.price > 0
              ? '\$${course.price.toStringAsFixed(0)} ${course.currency}'
              : 'Gratis',
          level: course.level,
          bannerUrl: course.coverUrl,
          rating: course.rating > 0 ? course.rating : 5.0,
          featuredStudents: const [],
          clips: course.clips.isNotEmpty
              ? [
                  for (final c in course.clips)
                    legacy.CourseClip(
                      id: c.id,
                      title: c.title,
                      subtitle: c.subtitle,
                      videoUrl: c.videoUrl,
                      thumbnailUrl: c.thumbnailUrl.isNotEmpty
                          ? c.thumbnailUrl
                          : course.coverUrl,
                      courseId: course.id,
                      courseTitle: course.title,
                      likes: c.likes,
                      startSeconds: c.startSeconds,
                      durationSeconds: c.durationSeconds,
                    )
                ]
              : [
                  legacy.CourseClip(
                    id: 'reel_${course.id}',
                    title: course.title,
                    subtitle: course.summary.isNotEmpty
                        ? course.summary
                        : course.description,
                    videoUrl: course.videoUrl.trim(),
                    thumbnailUrl: course.coverUrl,
                    courseId: course.id,
                    courseTitle: course.title,
                  ),
                ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final legacyCourses = _legacyCourses();

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => AiCourseAssistantModal.show(
              context,
              courses: legacyCourses,
            ),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: const Text('Asistente IA'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: CoursesColors.wine800,
              backgroundColor: CoursesColors.white,
              side: BorderSide(color: CoursesColors.wine300),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              NexusPageRoute<void>(
                builder: (_) => CourseClipsFeedPage(courses: legacyCourses),
              ),
            ),
            icon: const Icon(Icons.movie_filter_rounded, size: 18),
            label: const Text('Reels de cursos'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: CoursesColors.brand700,
              foregroundColor: CoursesColors.onBrand,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
