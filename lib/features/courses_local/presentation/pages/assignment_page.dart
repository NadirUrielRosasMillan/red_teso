import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';

import '../../data/learning_storage.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/assignment_widgets.dart';
import '../widgets/content_viewer.dart';
import '../widgets/course_widgets.dart';
import '../widgets/rubric_widgets.dart';

/// Tarea del alumno: instrucciones, rubrica antes de entregar, formulario de
/// entrega (texto, enlace y archivos) y, al final, calificacion y comentarios.
class AssignmentPage extends StatefulWidget {
  const AssignmentPage({
    super.key,
    required this.course,
    required this.assignment,
  });

  final LocalCourse course;
  final CourseAssignment assignment;

  @override
  State<AssignmentPage> createState() => _AssignmentPageState();
}

class _AssignmentPageState extends State<AssignmentPage> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _link = TextEditingController();
  final List<SubmittedFile> _files = [];
  bool _prefilled = false;
  bool _busy = false;
  bool _uploading = false;

  LocalCourse get _course => widget.course;
  CourseAssignment get _a => widget.assignment;

  @override
  void dispose() {
    _text.dispose();
    _link.dispose();
    super.dispose();
  }

  void _say(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _attach() async {
    final store = LocalCourseStore.instance;
    setState(() => _uploading = true);
    try {
      final up = await LearningStorage.pickAndUpload(
        courseId: '${_course.id}/entregas/${store.uid}',
        extensions: [
          ...LearningStorage.documentExtensions,
          ...LearningStorage.imageExtensions,
          ...LearningStorage.programExtensions,
          ...LearningStorage.videoExtensions,
        ],
        maxMb: 25,
      );
      if (up != null && mounted) {
        setState(() => _files.add(SubmittedFile(name: up.name, url: up.url)));
      }
    } catch (e) {
      if (mounted) _say(e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final err = await LocalCourseStore.instance.submitAssignment(
      _course,
      _a,
      text: _text.text,
      link: _link.text,
      files: List<SubmittedFile>.of(_files),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    _say(err ?? 'Tarea entregada.');
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: LocalCourseStore.instance,
        builder: (context, _) {
          final store = LocalCourseStore.instance;
          final sub = store.mySubmission(_course, _a);
          if (!_prefilled && sub != null) {
            _prefilled = true;
            _text.text = sub.text;
            _link.text = sub.link;
            _files
              ..clear()
              ..addAll(sub.files);
          }
          return Scaffold(
            appBar: AppBar(
              title: Text(_a.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _header(store),
                    if (_a.rubric.isNotEmpty) ...[
                      const CourseSectionTitle('Rubrica de evaluacion'),
                      RubricTable(rubric: _a.rubric),
                    ],
                    if (sub != null) ...[
                      const CourseSectionTitle('Tu entrega'),
                      _statusCard(sub),
                    ],
                    if (store.canEnroll) ...[
                      const CourseSectionTitle('Entregar'),
                      _form(store, sub),
                    ] else if (store.canEdit(_course)) ...[
                      const SizedBox(height: 16),
                      CoursePrimaryButton(
                        label: 'Ver entregas de los alumnos',
                        icon: Icons.inbox_outlined,
                        expand: true,
                        onPressed: () => Navigator.push(
                          context,
                          NexusPageRoute(
                            builder: (_) => SubmissionsPage(
                              course: _course,
                              assignment: _a,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _header(LocalCourseStore store) {
    return CoursePanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _a.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: CoursesColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CoursePill(
                text: '${_a.points} puntos',
                icon: Icons.stars_outlined,
                background: CoursesColors.gray100,
                foreground: CoursesColors.gray700,
              ),
              CoursePill(
                text: _a.dueAt > 0
                    ? 'Vence ${fmtDateTime(_a.dueAt)}'
                    : 'Sin fecha limite',
                icon: Icons.event_outlined,
                background: store.isPastDue(_a)
                    ? CoursesColors.ink
                    : CoursesColors.gray100,
                foreground: store.isPastDue(_a)
                    ? CoursesColors.white
                    : CoursesColors.gray700,
              ),
              if (_a.required)
                const CoursePill(
                  text: 'Requerida para el certificado',
                  icon: Icons.workspace_premium_outlined,
                ),
              if (store.canEnroll)
                AssignmentStatusPill(course: _course, assignment: _a),
            ],
          ),
          if (_a.instructions.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              _a.instructions,
              style: const TextStyle(
                color: CoursesColors.gray700,
                height: 1.55,
                fontSize: 15,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusCard(AssignmentSubmission sub) {
    return CoursePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Entregada el ${fmtDateTime(sub.submittedAt)}${sub.late ? ' (con retraso)' : ''}',
            style: const TextStyle(color: CoursesColors.muted),
          ),
          if (sub.status == 'returned') ...[
            const SizedBox(height: 10),
            const Text(
              'Tu profesor la devolvio para que la corrijas. Puedes volver a entregarla.',
              style: TextStyle(
                color: CoursesColors.gray700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (sub.isGraded || sub.status == 'returned') ...[
            const SizedBox(height: 12),
            if (sub.isGraded)
              Text(
                '${fmtScore(sub.score ?? 0)} de ${_a.points} puntos',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.wine700,
                ),
              ),
            if (sub.isGraded && _a.rubric.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final r in _a.rubric)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.title,
                          style: const TextStyle(color: CoursesColors.gray700),
                        ),
                      ),
                      Text(
                        '${sub.rubricScores[r.id] ?? 0}/${r.points}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
            if (sub.feedback.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CoursesColors.wine50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  sub.feedback,
                  style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _form(LocalCourseStore store, AssignmentSubmission? sub) {
    if (!store.isEnrolled(_course)) {
      return const CoursePanel(
        child: Text(
          'Inscribete al curso para entregar tareas.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      );
    }
    if (sub != null && sub.isGraded) {
      return const CoursePanel(
        child: Text(
          'La tarea ya fue calificada y no se puede modificar.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      );
    }
    if (store.isPastDue(_a) && !_a.allowLate) {
      return const CoursePanel(
        child: Text(
          'La fecha de entrega ya paso y esta tarea no acepta entregas tardias.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      );
    }
    final resubmit = sub != null;
    return CoursePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (store.isPastDue(_a))
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Esta entrega se marcara como tardia.',
                style: TextStyle(color: CoursesColors.muted),
              ),
            ),
          if (_a.allowText)
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 12,
              decoration: const InputDecoration(
                labelText: 'Tu respuesta',
                alignLabelWithHint: true,
              ),
            ),
          if (_a.allowLink) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _link,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Enlace (Drive, GitHub, video...)',
              ),
            ),
          ],
          if (_a.allowFile) ...[
            const SizedBox(height: 14),
            for (var i = 0; i < _files.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.attach_file,
                    color: CoursesColors.wine700),
                title: Text(_files[i].name),
                onTap: () => openLink(context, _files[i].url),
                trailing: IconButton(
                  tooltip: 'Quitar archivo',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _files.removeAt(i)),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _uploading || _files.length >= 5 ? null : _attach,
              icon: _uploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file, size: 18),
              label: Text(_uploading ? 'Subiendo...' : 'Adjuntar archivo'),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Hasta 5 archivos de 25 MB.',
                style: TextStyle(color: CoursesColors.muted, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 16),
          CoursePrimaryButton(
            label: _busy
                ? 'Entregando...'
                : (resubmit ? 'Volver a entregar' : 'Entregar tarea'),
            icon: Icons.send_rounded,
            expand: true,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}
