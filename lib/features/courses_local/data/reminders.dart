import '../models/local_course.dart';
import 'local_course_store.dart';

enum ReminderKind { session, assignment, news, grading }

/// Un recordatorio o novedad que se muestra en la campana.
class ReminderItem {
  ReminderItem({
    required this.kind,
    required this.course,
    required this.title,
    required this.subtitle,
    this.when,
    this.urgent = false,
    this.unread = false,
    this.session,
    this.assignment,
  });

  final ReminderKind kind;
  final LocalCourse course;
  final String title;
  final String subtitle;

  /// Fecha del evento (clase o entrega) o de publicacion (aviso).
  final DateTime? when;

  /// true si ocurre en menos de 48 horas, o ya vencio sin entregar.
  final bool urgent;
  final bool unread;
  final LiveSession? session;
  final CourseAssignment? assignment;

  /// Cuenta para la insignia de la campana.
  bool get counts => urgent || unread || kind == ReminderKind.grading;
}

/// Convierte "dd/MM/yyyy" y "HH:mm" en una fecha, o null si no se puede.
DateTime? parseSessionDate(String date, String time) {
  final d = date.trim().split('/');
  if (d.length != 3) return null;
  final day = int.tryParse(d[0]);
  final month = int.tryParse(d[1]);
  final year = int.tryParse(d[2]);
  if (day == null || month == null || year == null) return null;
  var hour = 0;
  var minute = 0;
  final t = time.trim().split(':');
  if (t.length == 2) {
    hour = int.tryParse(t[0]) ?? 0;
    minute = int.tryParse(t[1]) ?? 0;
  }
  return DateTime(year, month, day, hour, minute);
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatWhen(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Texto relativo: "en 3 horas", "manana", "hace 2 dias".
String relativeWhen(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final diff = d.difference(n);
  final abs = diff.abs();
  String span;
  if (abs.inMinutes < 60) {
    span = '${abs.inMinutes < 1 ? 1 : abs.inMinutes} min';
  } else if (abs.inHours < 24) {
    span = '${abs.inHours} h';
  } else {
    span = '${abs.inDays} d';
  }
  return diff.isNegative ? 'hace $span' : 'en $span';
}

/// Arma los recordatorios del usuario actual a partir de los cursos y su
/// avance. Todo se calcula en el dispositivo: no necesita servidor.
///
/// - Alumno: clases proximas, tareas por entregar o vencidas y avisos.
/// - Profesor/admin: clases proximas de sus cursos y entregas por calificar.
List<ReminderItem> buildReminders(LocalCourseStore store, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final soon = n.add(const Duration(hours: 48));
  final horizon = n.add(const Duration(days: 14));
  final out = <ReminderItem>[];

  final mine = store.canEnroll
      ? store.courses.where(store.isEnrolled).toList()
      : store.manageableCourses;

  for (final c in mine) {
    for (final s in c.sessions) {
      final when = parseSessionDate(s.date, s.time);
      if (when == null) continue;
      if (when.isBefore(n.subtract(const Duration(hours: 1)))) continue;
      if (when.isAfter(horizon)) continue;
      out.add(ReminderItem(
        kind: ReminderKind.session,
        course: c,
        title: s.title.isEmpty ? 'Clase en vivo' : s.title,
        subtitle: '${c.title} - ${formatWhen(when)} (${relativeWhen(when, n)})',
        when: when,
        urgent: when.isBefore(soon),
        session: s,
      ));
    }

    if (store.canEnroll) {
      for (final a in c.assignments) {
        if (a.dueAt <= 0) continue;
        final sub = store.mySubmission(c, a);
        final done = sub != null && sub.status != 'returned';
        if (done) continue;
        final due = DateTime.fromMillisecondsSinceEpoch(a.dueAt);
        final overdue = due.isBefore(n);
        if (!overdue && due.isAfter(horizon)) continue;
        if (overdue && !a.allowLate) continue;
        out.add(ReminderItem(
          kind: ReminderKind.assignment,
          course: c,
          title: overdue ? 'Tarea vencida: ${a.title}' : 'Entrega: ${a.title}',
          subtitle:
              '${c.title} - vence ${formatWhen(due)} (${relativeWhen(due, n)})',
          when: due,
          urgent: overdue || due.isBefore(soon),
          assignment: a,
        ));
      }
      final seen = store.newsSeenAt(c);
      final news = c.news.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      for (final item in news.take(10)) {
        out.add(ReminderItem(
          kind: ReminderKind.news,
          course: c,
          title: item.title,
          subtitle: item.body.isEmpty ? c.title : '${c.title} - ${item.body}',
          when: DateTime.fromMillisecondsSinceEpoch(item.createdAt),
          unread: item.createdAt > seen,
        ));
      }
    } else {
      for (final a in c.assignments) {
        final pending = store.pendingGrading(c, a);
        if (pending <= 0) continue;
        out.add(ReminderItem(
          kind: ReminderKind.grading,
          course: c,
          title: '$pending por calificar: ${a.title}',
          subtitle: c.title,
          assignment: a,
        ));
      }
    }
  }

  int rank(ReminderItem r) {
    if (r.urgent) return 0;
    if (r.unread || r.kind == ReminderKind.grading) return 1;
    return 2;
  }

  out.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    final x = a.when?.millisecondsSinceEpoch ?? 0;
    final y = b.when?.millisecondsSinceEpoch ?? 0;
    return a.kind == ReminderKind.news ? y.compareTo(x) : x.compareTo(y);
  });
  return out;
}
