import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import 'package:flutter/services.dart';

import '../../data/course_stats.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import '../widgets/assignment_widgets.dart';
import '../widgets/course_widgets.dart';

/// Panel de seguimiento de un curso para el profesor: quien termino, avance
/// de cada alumno, estadisticas de evaluaciones y salidas de pantalla.
class CourseStatsPage extends StatefulWidget {
  const CourseStatsPage({super.key, required this.course});

  final LocalCourse course;

  @override
  State<CourseStatsPage> createState() => _CourseStatsPageState();
}

class _CourseStatsPageState extends State<CourseStatsPage> {
  CourseStats? _stats;
  bool _loading = true;
  String? _error;
  String _filter = 'todos';
  String _query = '';

  LocalCourse get _course => widget.course;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await LocalCourseStore.instance.loadRoster(_course);
      if (!mounted) return;
      setState(() {
        _stats = CourseStats(_course, list);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo leer el avance de los alumnos: $e';
        _loading = false;
      });
    }
  }

  Future<void> _copyCsv() async {
    final s = _stats;
    if (s == null) return;
    await Clipboard.setData(ClipboardData(text: s.toCsv()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('CSV copiado. Pegalo en Excel o Google Sheets.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              'Seguimiento: ${_course.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: 'Copiar CSV',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: _stats == null ? null : _copyCsv,
              ),
              IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
                onPressed: _loading ? null : _load,
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Resumen'),
                Tab(text: 'Alumnos'),
                Tab(text: 'Evaluaciones'),
              ],
            ),
          ),
          body: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CourseErrorBanner(message: _error!),
        ),
      );
    }
    final s = _stats!;
    return TabBarView(
      children: [_summary(s), _students(s), _evaluations(s)],
    );
  }

  Widget _wrap(List<Widget> children) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: children,
          ),
        ),
      );

  Widget _tile(String value, String label) => Container(
        width: 150,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: CoursesColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CoursesColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: CoursesColors.wine700,
              ),
            ),
            Text(
              label,
              style: const TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ],
        ),
      );

  String _pct(double v) => '${v.round()}%';

  // ------------------------------------------------------------ resumen
  Widget _summary(CourseStats s) {
    final lessons = s.lessonCompletion;
    return _wrap([
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _tile('${s.enrolled}', 'Inscritos'),
          _tile('${s.finished}', 'Terminaron'),
          _tile(_pct(s.completionRate), 'Tasa de termino'),
          _tile(_pct(s.avgProgress), 'Avance promedio'),
          _tile('${s.inProgress}', 'En curso'),
          _tile('${s.notStarted}', 'Sin iniciar'),
          _tile('${s.certificates}', 'Certificados'),
          _tile(
            s.avgScore == null ? '-' : s.avgScore!.round().toString(),
            'Promedio evaluaciones',
          ),
          _tile('${s.totalViolations}', 'Salidas de pantalla'),
        ],
      ),
      const CourseSectionTitle('Alumnos que completaron cada leccion'),
      if (lessons.isEmpty)
        const Text(
          'El curso aun no tiene lecciones.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      for (final e in lessons)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CourseProgressBar(
            value: s.enrolled == 0 ? 0 : e.value / s.enrolled,
            label: '${e.key.title} - ${e.value} de ${s.enrolled}',
          ),
        ),
    ]);
  }

  // ------------------------------------------------------------ alumnos
  Widget _students(CourseStats s) {
    final q = _query.trim().toLowerCase();
    final rows = s.rows.where((r) {
      if (_filter != 'todos' && r.status != _filter) return false;
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) || r.email.toLowerCase().contains(q);
    }).toList();
    return _wrap([
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Buscar por nombre o correo',
        ),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          for (final f in const ['todos', 'terminado', 'en curso', 'sin iniciar'])
            ChoiceChip(
              label: Text(f),
              selected: _filter == f,
              showCheckmark: false,
              selectedColor: CoursesColors.wine200,
              onSelected: (_) => setState(() => _filter = f),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        const CoursePanel(
          child: Text(
            'No hay alumnos con ese filtro.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        ),
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CoursePanel(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              title: Text(
                r.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (r.email.isNotEmpty)
                      Text(
                        r.email,
                        style: const TextStyle(
                          color: CoursesColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 6),
                    CourseProgressBar(
                      value: r.percent / 100,
                      label: '${r.percent}%',
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        CoursePill(
                          text: r.status,
                          background: r.status == 'terminado'
                              ? CoursesColors.wine600
                              : CoursesColors.gray100,
                          foreground: r.status == 'terminado'
                              ? CoursesColors.white
                              : CoursesColors.gray700,
                        ),
                        if (r.hasCertificate)
                          const CoursePill(
                            text: 'Certificado',
                            icon: Icons.workspace_premium_rounded,
                          ),
                        if (r.violations > 0)
                          CoursePill(
                            text: '${r.violations} salidas',
                            icon: Icons.visibility_off_outlined,
                            background: CoursesColors.ink,
                            foreground: CoursesColors.white,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                NexusPageRoute(
                  builder: (_) => StudentDetailPage(course: _course, row: r),
                ),
              ),
            ),
          ),
        ),
    ]);
  }

  // -------------------------------------------------------- evaluaciones
  Widget _evaluations(CourseStats s) {
    final list = s.evalStats;
    if (list.isEmpty) {
      return const Center(
        child: Text(
          'Este curso no tiene evaluaciones.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      );
    }
    return _wrap([
      for (final e in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CoursePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.evaluation.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _tile('${e.takers}', 'Alumnos que la hicieron'),
                    _tile('${e.passed}', 'Aprobaron'),
                    _tile(
                      e.avg == null ? '-' : e.avg!.round().toString(),
                      'Promedio (mejor intento)',
                    ),
                    _tile('${e.attempts}', 'Intentos'),
                    _tile('${e.violations}', 'Salidas de pantalla'),
                    _tile('${e.autoSubmitted}', 'Entregas automaticas'),
                  ],
                ),
              ],
            ),
          ),
        ),
    ]);
  }
}

/// Detalle de un alumno: avance por leccion, intentos de examen con su
/// bitacora y entregas de tareas.
class StudentDetailPage extends StatelessWidget {
  const StudentDetailPage({super.key, required this.course, required this.row});

  final LocalCourse course;
  final StudentRow row;

  String _mins(int seconds) {
    final m = (seconds / 60).round();
    return m < 1 ? '${seconds}s' : '$m min';
  }

  @override
  Widget build(BuildContext context) {
    final store = LocalCourseStore.instance;
    final p = row.progress;
    return Theme(
      data: coursesTheme(),
      child: Scaffold(
        appBar: AppBar(title: Text(row.name)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CoursePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (row.email.isNotEmpty) Text(row.email),
                      const SizedBox(height: 8),
                      CourseProgressBar(
                        value: row.percent / 100,
                        label: 'Avance ${row.percent}%',
                      ),
                      const SizedBox(height: 8),
                      if (p.enrolledAt > 0)
                        Text(
                          'Inscrito el ${fmtDateTime(p.enrolledAt)}',
                          style: const TextStyle(color: CoursesColors.muted),
                        ),
                      if (p.updatedAt > 0)
                        Text(
                          'Ultima actividad: ${fmtDateTime(p.updatedAt)}',
                          style: const TextStyle(color: CoursesColors.muted),
                        ),
                      if (row.hasCertificate)
                        Text(
                          'Certificado ${p.certificateFolio}',
                          style: const TextStyle(
                            color: CoursesColors.wine700,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                const CourseSectionTitle('Lecciones'),
                CoursePanel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final m in course.modules)
                        for (final l in m.lessons)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              p.completedLessonIds.contains(l.id)
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked,
                              color: p.completedLessonIds.contains(l.id)
                                  ? CoursesColors.wine600
                                  : CoursesColors.gray400,
                            ),
                            title: Text(l.title),
                            subtitle: Text(m.title),
                            trailing: Text(
                              _mins(p.lessons[l.id]?.seconds ?? 0),
                              style: const TextStyle(
                                color: CoursesColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                if (course.evaluations.isNotEmpty) ...[
                  const CourseSectionTitle('Evaluaciones'),
                  for (final e in course.evaluations)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CoursePanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: CoursesColors.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              p.evaluationScores.containsKey(e.id)
                                  ? 'Mejor calificacion: ${p.evaluationScores[e.id]}'
                                  : 'Sin intentos',
                              style: const TextStyle(color: CoursesColors.muted),
                            ),
                            for (final a in p.attempts[e.id] ?? const <AttemptRecord>[])
                              ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                title: Text(
                                  '${fmtDateTime(a.startedAt)} - ${a.score} pts'
                                  '${a.violations > 0 ? ' - ${a.violations} salidas' : ''}'
                                  '${a.auto ? ' - entrega automatica' : ''}',
                                  style: const TextStyle(fontSize: 14),
                                ),
                                children: [
                                  if (a.log.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        'Sin eventos registrados.',
                                        style: TextStyle(color: CoursesColors.muted),
                                      ),
                                    ),
                                  for (final line in a.log)
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          line,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: CoursesColors.gray700,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (course.assignments.isNotEmpty) ...[
                  const CourseSectionTitle('Tareas'),
                  for (final a in course.assignments)
                    _assignmentRow(store, a),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _assignmentRow(LocalCourseStore store, CourseAssignment a) {
    AssignmentSubmission? sub;
    for (final s in store.submissionsOf(course, a)) {
      if (s.userId == row.progress.userId) sub = s;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CoursePanel(
        child: Row(
          children: [
            Expanded(
              child: Text(
                a.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            CoursePill(
              text: sub == null
                  ? 'Sin entrega'
                  : (sub.isGraded
                      ? '${fmtScore(sub.score ?? 0)}/${a.points}'
                      : 'Por calificar'),
              background:
                  sub != null && sub.isGraded ? CoursesColors.wine600 : CoursesColors.gray100,
              foreground:
                  sub != null && sub.isGraded ? CoursesColors.white : CoursesColors.gray700,
            ),
          ],
        ),
      ),
    );
  }
}
