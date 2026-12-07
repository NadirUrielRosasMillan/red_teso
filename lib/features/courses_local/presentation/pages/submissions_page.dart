import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import '../widgets/assignment_widgets.dart';
import '../widgets/content_viewer.dart';
import '../widgets/course_widgets.dart';

/// Entregas de los alumnos para una tarea (vista del profesor).
class SubmissionsPage extends StatelessWidget {
  const SubmissionsPage({
    super.key,
    required this.course,
    required this.assignment,
  });

  final LocalCourse course;
  final CourseAssignment assignment;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: LocalCourseStore.instance,
        builder: (context, _) {
          final store = LocalCourseStore.instance;
          final subs = store.submissionsOf(course, assignment);
          final graded = subs.where((s) => s.isGraded).length;
          final pending = subs.where((s) => s.status == 'submitted').length;
          return Scaffold(
            appBar: AppBar(title: Text('Entregas: ${assignment.title}')),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CoursePill(
                          text: '${subs.length} entregas',
                          icon: Icons.inbox_outlined,
                          background: CoursesColors.gray100,
                          foreground: CoursesColors.gray700,
                        ),
                        CoursePill(
                          text: '$pending por calificar',
                          icon: Icons.pending_actions_outlined,
                          background: pending > 0
                              ? CoursesColors.wine200
                              : CoursesColors.gray100,
                          foreground: pending > 0
                              ? CoursesColors.wine900
                              : CoursesColors.gray700,
                        ),
                        CoursePill(
                          text: '$graded calificadas',
                          icon: Icons.check_circle_outline,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (subs.isEmpty)
                      const CoursePanel(
                        child: Text(
                          'Aun no hay entregas.',
                          style: TextStyle(color: CoursesColors.muted),
                        ),
                      ),
                    for (final s in subs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CoursePanel(
                          padding: EdgeInsets.zero,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: CoursesColors.wine100,
                              child: Text(
                                s.userName.isEmpty
                                    ? '?'
                                    : s.userName.trim()[0].toUpperCase(),
                                style: const TextStyle(
                                  color: CoursesColors.wine800,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              s.userName.isEmpty ? 'Alumno' : s.userName,
                            ),
                            subtitle: Text(
                              '${fmtDateTime(s.submittedAt)}${s.late ? ' - con retraso' : ''}',
                            ),
                            trailing: CoursePill(
                              text: s.isGraded
                                  ? '${fmtScore(s.score ?? 0)}/${assignment.points}'
                                  : (s.status == 'returned'
                                      ? 'Devuelta'
                                      : 'Por calificar'),
                              background: s.isGraded
                                  ? CoursesColors.wine600
                                  : CoursesColors.gray100,
                              foreground: s.isGraded
                                  ? CoursesColors.white
                                  : CoursesColors.gray700,
                            ),
                            onTap: () => Navigator.push(
                              context,
                              NexusPageRoute(
                                builder: (_) => GradeSubmissionPage(
                                  assignment: assignment,
                                  submission: s,
                                ),
                              ),
                            ),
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

/// Revision y calificacion de una entrega, con rubrica y comentarios.
class GradeSubmissionPage extends StatefulWidget {
  const GradeSubmissionPage({
    super.key,
    required this.assignment,
    required this.submission,
  });

  final CourseAssignment assignment;
  final AssignmentSubmission submission;

  @override
  State<GradeSubmissionPage> createState() => _GradeSubmissionPageState();
}

class _GradeSubmissionPageState extends State<GradeSubmissionPage> {
  late final TextEditingController _feedback;
  late final TextEditingController _score;
  final Map<String, TextEditingController> _crit = {};
  bool _busy = false;

  CourseAssignment get _a => widget.assignment;
  AssignmentSubmission get _s => widget.submission;

  @override
  void initState() {
    super.initState();
    _feedback = TextEditingController(text: _s.feedback);
    _score = TextEditingController(
      text: _s.score == null ? '' : fmtScore(_s.score!),
    );
    for (final r in _a.rubric) {
      final v = _s.rubricScores[r.id];
      _crit[r.id] = TextEditingController(text: v == null ? '' : '$v');
    }
  }

  @override
  void dispose() {
    _feedback.dispose();
    _score.dispose();
    for (final c in _crit.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _criterionValue(RubricCriterion r) {
    final v = int.tryParse(_crit[r.id]!.text.trim()) ?? 0;
    return v < 0 ? 0 : (v > r.points ? r.points : v);
  }

  double get _total {
    if (_a.rubric.isEmpty) {
      final v = double.tryParse(_score.text.trim().replaceAll(',', '.')) ?? 0;
      return v < 0 ? 0 : (v > _a.points ? _a.points.toDouble() : v);
    }
    final sum = _a.rubric.fold<int>(0, (acc, r) => acc + _criterionValue(r));
    final max = _a.rubricPoints;
    return max == 0 ? 0 : sum / max * _a.points;
  }

  Future<void> _save({required bool returned}) async {
    setState(() => _busy = true);
    final err = await LocalCourseStore.instance.gradeSubmission(
      _s,
      score: _total,
      rubricScores: {for (final r in _a.rubric) r.id: _criterionValue(r)},
      feedback: _feedback.text.trim(),
      returned: returned,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err == null) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(_s.userName.isEmpty ? 'Entrega' : _s.userName),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CoursePanel(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Entregada el ${fmtDateTime(_s.submittedAt)}${_s.late ? ' (con retraso)' : ''}',
                        style: const TextStyle(color: CoursesColors.muted),
                      ),
                      if (_s.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SelectableText(
                          _s.text,
                          style: const TextStyle(
                            color: CoursesColors.gray700,
                            height: 1.5,
                          ),
                        ),
                      ],
                      if (_s.link.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => openLink(context, _s.link),
                          icon: const Icon(Icons.link, size: 18),
                          label: Text(
                            _s.link,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      for (final f in _s.files)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.attach_file,
                              color: CoursesColors.wine700),
                          title: Text(f.name),
                          onTap: () => openLink(context, f.url),
                        ),
                    ],
                  ),
                ),
                const CourseSectionTitle('Calificacion'),
                CoursePanel(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_a.rubric.isEmpty)
                        TextField(
                          controller: _score,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Puntos (0 a ${_a.points})',
                          ),
                        )
                      else
                        for (final r in _a.rubric)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: CoursesColors.ink,
                                        ),
                                      ),
                                      if (r.description.trim().isNotEmpty)
                                        Text(
                                          r.description,
                                          style: const TextStyle(
                                            color: CoursesColors.muted,
                                            fontSize: 13,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 96,
                                  child: TextField(
                                    controller: _crit[r.id],
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: 'de ${r.points}',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      const SizedBox(height: 4),
                      Text(
                        'Calificacion: ${fmtScore(_total)} de ${_a.points}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: CoursesColors.wine700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _feedback,
                        minLines: 3,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          labelText: 'Comentarios para el alumno',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                CoursePrimaryButton(
                  label: _busy ? 'Guardando...' : 'Guardar calificacion',
                  icon: Icons.check_rounded,
                  expand: true,
                  onPressed: _busy ? null : () => _save(returned: false),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _save(returned: true),
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Devolver para que la corrija'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
