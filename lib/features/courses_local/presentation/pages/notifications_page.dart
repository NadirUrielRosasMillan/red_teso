import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';

import '../../data/local_course_store.dart';
import '../../data/reminders.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';
import 'assignment_page.dart';
import 'classroom_page.dart';
import 'course_detail_page.dart';
import 'live_sessions_page.dart';
import 'submissions_page.dart';

/// Campana con insignia: cuenta clases y entregas proximas, avisos nuevos y
/// entregas por calificar. Abre la lista de recordatorios.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: LocalCourseStore.instance,
      builder: (context, _) {
        final count =
            buildReminders(LocalCourseStore.instance).where((r) => r.counts).length;
        return IconButton(
          tooltip: 'Recordatorios y avisos',
          onPressed: () => Navigator.push(
            context,
            NexusPageRoute(builder: (_) => const NotificationsPage()),
          ),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined),
              if (count > 0)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: CoursesColors.wine600,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count > 9 ? '9+' : '$count',
                      style: const TextStyle(
                        color: CoursesColors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Recordatorios de clases, tareas y avisos de los cursos.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  IconData _icon(ReminderKind k) {
    switch (k) {
      case ReminderKind.session:
        return Icons.videocam_outlined;
      case ReminderKind.assignment:
        return Icons.assignment_outlined;
      case ReminderKind.news:
        return Icons.campaign_outlined;
      case ReminderKind.grading:
        return Icons.rate_review_outlined;
    }
  }

  void _open(BuildContext context, ReminderItem r) {
    final store = LocalCourseStore.instance;
    Widget? page;
    switch (r.kind) {
      case ReminderKind.session:
        page = LiveSessionsPage(course: r.course);
        break;
      case ReminderKind.assignment:
        page = AssignmentPage(course: r.course, assignment: r.assignment!);
        break;
      case ReminderKind.news:
        page = store.isEnrolled(r.course)
            ? CourseClassroomPage(course: r.course)
            : CoursePreviewPage(course: r.course);
        break;
      case ReminderKind.grading:
        page = SubmissionsPage(course: r.course, assignment: r.assignment!);
        break;
    }
    Navigator.push(context, NexusPageRoute(builder: (_) => page!));
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: LocalCourseStore.instance,
        builder: (context, _) {
          final store = LocalCourseStore.instance;
          final items = buildReminders(store);
          final hasUnread = items.any((r) => r.unread);
          return Scaffold(
            appBar: AppBar(
              title: const Text('Recordatorios y avisos'),
              actions: [
                if (hasUnread)
                  TextButton(
                    onPressed: store.markAllNewsSeen,
                    child: const Text('Marcar avisos como vistos'),
                  ),
              ],
            ),
            body: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Todo al dia. Aqui veras tus proximas clases, entregas y avisos de tus cursos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: CoursesColors.muted),
                      ),
                    ),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          for (final r in items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: CoursePanel(
                                padding: EdgeInsets.zero,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6,
                                  ),
                                  leading: CircleAvatar(
                                    backgroundColor: r.urgent
                                        ? CoursesColors.wine600
                                        : CoursesColors.wine100,
                                    child: Icon(
                                      _icon(r.kind),
                                      color: r.urgent
                                          ? CoursesColors.white
                                          : CoursesColors.wine800,
                                    ),
                                  ),
                                  title: Text(
                                    r.title,
                                    style: TextStyle(
                                      fontWeight: r.unread || r.urgent
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    r.subtitle,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: r.unread
                                      ? const CoursePill(text: 'Nuevo')
                                      : (r.urgent
                                          ? const CoursePill(
                                              text: 'Pronto',
                                              background: CoursesColors.ink,
                                              foreground: CoursesColors.white,
                                            )
                                          : null),
                                  onTap: () => _open(context, r),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
