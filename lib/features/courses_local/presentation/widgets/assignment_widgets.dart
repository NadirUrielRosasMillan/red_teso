import 'package:flutter/material.dart';

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'course_widgets.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// Fecha y hora legibles a partir de milisegundos.
String fmtDateTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';
}

String fmtScore(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Estado de una tarea para el alumno: pendiente, vencida, entregada,
/// devuelta o calificada.
class AssignmentStatusPill extends StatelessWidget {
  const AssignmentStatusPill({
    super.key,
    required this.course,
    required this.assignment,
  });

  final LocalCourse course;
  final CourseAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final store = LocalCourseStore.instance;
    final sub = store.mySubmission(course, assignment);
    if (sub == null) {
      return store.isPastDue(assignment)
          ? const CoursePill(
              text: 'Vencida',
              icon: Icons.event_busy_outlined,
              background: CoursesColors.ink,
              foreground: CoursesColors.white,
            )
          : const CoursePill(
              text: 'Pendiente',
              icon: Icons.assignment_outlined,
              background: CoursesColors.gray100,
              foreground: CoursesColors.gray700,
            );
    }
    switch (sub.status) {
      case 'graded':
        return CoursePill(
          text: 'Calificada: ${fmtScore(sub.score ?? 0)}/${assignment.points}',
          icon: Icons.check_circle_rounded,
          background: CoursesColors.green600,
          foreground: CoursesColors.white,
        );
      case 'returned':
        return const CoursePill(
          text: 'Devuelta para corregir',
          icon: Icons.undo_rounded,
          background: CoursesColors.gray100,
          foreground: CoursesColors.gray700,
        );
      default:
        return CoursePill(
          text: sub.late ? 'Entregada con retraso' : 'Entregada',
          icon: Icons.task_alt_rounded,
          background: CoursesColors.green100,
          foreground: CoursesColors.green800,
        );
    }
  }
}
