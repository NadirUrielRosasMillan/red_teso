import '../models/local_course.dart';

/// Un alumno del curso con su avance ya calculado.
class StudentRow {
  StudentRow(this.course, this.progress) {
    final ids = <String>{
      for (final m in course.modules) for (final l in m.lessons) l.id,
    };
    final done = progress.completedLessonIds.where(ids.contains).length;
    percent = ids.isEmpty ? 0 : (done * 100 / ids.length).floor();
  }

  final LocalCourse course;
  final CourseProgress progress;
  int percent = 0;

  String get name =>
      progress.userName.isEmpty ? 'Alumno' : progress.userName;
  String get email => progress.userEmail;

  bool get finished => percent >= 100;
  bool get hasCertificate => progress.certificateIssued;
  bool get started => percent > 0 || progress.lessons.isNotEmpty;

  /// Promedio de las mejores calificaciones en evaluaciones (o null).
  double? get avgScore {
    if (progress.evaluationScores.isEmpty) return null;
    final v = progress.evaluationScores.values;
    return v.fold<int>(0, (a, b) => a + b) / v.length;
  }

  int get attemptsCount =>
      progress.attempts.values.fold(0, (a, l) => a + l.length);

  int get violations => progress.attempts.values
      .fold(0, (a, l) => a + l.fold(0, (b, r) => b + r.violations));

  /// 'terminado', 'en curso' o 'sin iniciar'.
  String get status {
    if (finished || hasCertificate) return 'terminado';
    return started ? 'en curso' : 'sin iniciar';
  }
}

/// Estadisticas de un curso a partir de la lista de alumnos.
class CourseStats {
  CourseStats(this.course, List<CourseProgress> progress)
      : rows = [for (final p in progress) StudentRow(course, p)] {
    rows.sort((a, b) => b.percent.compareTo(a.percent));
  }

  final LocalCourse course;
  final List<StudentRow> rows;

  int get enrolled => rows.length;
  int get finished => rows.where((r) => r.finished || r.hasCertificate).length;
  int get inProgress => rows.where((r) => r.status == 'en curso').length;
  int get notStarted => rows.where((r) => r.status == 'sin iniciar').length;
  int get certificates => rows.where((r) => r.hasCertificate).length;

  double get completionRate => enrolled == 0 ? 0 : finished * 100 / enrolled;

  double get avgProgress => enrolled == 0
      ? 0
      : rows.fold<int>(0, (a, r) => a + r.percent) / enrolled;

  double? get avgScore {
    final s = [for (final r in rows) if (r.avgScore != null) r.avgScore!];
    if (s.isEmpty) return null;
    return s.fold<double>(0, (a, b) => a + b) / s.length;
  }

  int get totalViolations => rows.fold(0, (a, r) => a + r.violations);

  /// Cuantos alumnos completaron cada leccion (para ver donde se atoran).
  List<MapEntry<CourseLesson, int>> get lessonCompletion => [
        for (final m in course.modules)
          for (final l in m.lessons)
            MapEntry(
              l,
              rows.where((r) => r.progress.completedLessonIds.contains(l.id)).length,
            ),
      ];

  /// Resumen por evaluacion: intentos, promedio y aprobados.
  List<EvalStats> get evalStats => [
        for (final e in course.evaluations) EvalStats(e, rows),
      ];

  /// Texto CSV (separado por comas) con una fila por alumno.
  String toCsv() {
    String q(String s) => '"${s.replaceAll('"', '""')}"';
    final b = StringBuffer(
      'nombre,correo,avance,estado,promedio_evaluaciones,intentos,salidas_de_pantalla,certificado\n',
    );
    for (final r in rows) {
      b.writeln([
        q(r.name),
        q(r.email),
        r.percent,
        q(r.status),
        r.avgScore == null ? '' : r.avgScore!.round(),
        r.attemptsCount,
        r.violations,
        q(r.progress.certificateFolio),
      ].join(','));
    }
    return b.toString();
  }
}

class EvalStats {
  EvalStats(this.evaluation, List<StudentRow> rows) {
    for (final r in rows) {
      final list = r.progress.attempts[evaluation.id] ?? const <AttemptRecord>[];
      attempts += list.length;
      for (final a in list) {
        violations += a.violations;
        if (a.auto) autoSubmitted += 1;
      }
      final best = r.progress.evaluationScores[evaluation.id];
      if (best != null) {
        takers += 1;
        sum += best;
        if (r.progress.passedEvaluationIds.contains(evaluation.id)) passed += 1;
      }
    }
  }

  final CourseEvaluation evaluation;
  int attempts = 0;
  int takers = 0;
  int passed = 0;
  int violations = 0;
  int autoSubmitted = 0;
  int sum = 0;

  double? get avg => takers == 0 ? null : sum / takers;
}
