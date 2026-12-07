import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/assignment_widgets.dart';
import '../widgets/certificate_panel.dart';
import '../widgets/course_widgets.dart';
import '../widgets/lesson_reader.dart';

/// Aula virtual: esquema por modulos con barras de avance, lector de
/// lecciones que detecta lo que el alumno ve, apuntes, evaluaciones y
/// certificado. Mantiene el nombre y constructor originales.
class CourseClassroomPage extends StatefulWidget {
  const CourseClassroomPage({super.key, required this.course});

  final LocalCourse course;

  @override
  State<CourseClassroomPage> createState() => _CourseClassroomPageState();
}

class _CourseClassroomPageState extends State<CourseClassroomPage> {
  CourseLesson? _selected;
  bool _resumeChecked = false;

  LocalCourse get _course => widget.course;

  List<CourseLesson> get _lessons => [
        for (final m in _course.modules)
          for (final l in m.lessons) l,
      ];

  void _open(CourseLesson l) {
    if (!LocalCourseStore.instance.isLessonUnlocked(_course, l)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa la leccion anterior para abrir esta.'),
        ),
      );
      return;
    }
    setState(() => _selected = l);
  }

  @override
  void dispose() {
    LocalCourseStore.instance.flushProgress(_course);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: LocalCourseStore.instance,
        builder: (context, _) {
          final store = LocalCourseStore.instance;

          // Al entrar, retoma la leccion donde se quedo el alumno.
          if (!_resumeChecked && store.isEnrolled(_course)) {
            _resumeChecked = true;
            final id = store.lastLessonId(_course);
            for (final l in _lessons) {
              if (l.id == id && store.isLessonUnlocked(_course, l)) {
                _selected = l;
              }
            }
          }
          final selected = _lessons.contains(_selected) ? _selected : null;

          return DefaultTabController(
            length: 5,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  _course.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  IconButton(
                    tooltip: 'Clases en vivo',
                    icon: const Icon(Icons.videocam_outlined),
                    onPressed: () => Navigator.push(
                      context,
                      NexusPageRoute(
                        builder: (_) => LiveSessionsPage(course: _course),
                      ),
                    ),
                  ),
                ],
                bottom: const TabBar(
                  tabs: [
                    Tab(text: 'Contenido'),
                    Tab(text: 'Evaluaciones'),
                    Tab(text: 'Tareas'),
                    Tab(text: 'Apuntes'),
                    Tab(text: 'Certificado'),
                  ],
                ),
              ),
              body: Column(
                children: [
                  _progressStrip(store),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _contentTab(store, selected),
                        _evaluationsTab(),
                        _assignmentsTab(store),
                        _notesTab(store),
                        _certificateTab(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------- progreso

  Widget _progressStrip(LocalCourseStore store) {
    final enrolled = store.isEnrolled(_course);
    final percent = store.percentFor(_course);
    return Container(
      width: double.infinity,
      color: CoursesColors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: enrolled
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CourseProgressBar(
                  value: percent / 100,
                  label:
                      'Avance del curso: $percent% (${store.completedLessons(_course)} de ${_course.lessonCount} lecciones)',
                ),
                const SizedBox(height: 8),
                if (_course.certificate)
                  CertificateStatusChip(
                    state: store.certificateStateFor(_course),
                  ),
              ],
            )
          : Row(
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: CoursesColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    store.canEnroll
                        ? 'No estas inscrito: tu avance no se registra.'
                        : 'Vista de consulta: el avance solo lo registran los alumnos.',
                    style: const TextStyle(color: CoursesColors.muted),
                  ),
                ),
                if (store.canEnroll)
                  TextButton(
                    onPressed: () => store.enroll(_course),
                    child: const Text('Inscribirme'),
                  ),
              ],
            ),
    );
  }

  // ------------------------------------------------------------ contenido

  Widget _contentTab(LocalCourseStore store, CourseLesson? selected) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Row(
        children: [
          SizedBox(width: 360, child: _outline(store, selected)),
          const VerticalDivider(width: 1, color: CoursesColors.line),
          Expanded(
            child: selected == null
                ? _welcome(store)
                : _reader(store, selected, showBack: false),
          ),
        ],
      );
    }
    return selected == null
        ? _outline(store, null)
        : _reader(store, selected, showBack: true);
  }

  Widget _reader(
    LocalCourseStore store,
    CourseLesson lesson, {
    required bool showBack,
  }) {
    final lessons = _lessons;
    final index = lessons.indexOf(lesson);
    CourseModule? module;
    for (final m in _course.modules) {
      if (m.lessons.contains(lesson)) module = m;
    }
    return LessonReader(
      key: ValueKey(lesson.id),
      course: _course,
      lesson: lesson,
      moduleTitle: module?.title ?? '',
      lessonNumber: module == null ? 0 : module.lessons.indexOf(lesson) + 1,
      lessonTotal: module?.lessons.length ?? 0,
      track: store.isEnrolled(_course) && store.canEnroll,
      onBack: showBack ? () => setState(() => _selected = null) : null,
      previous: index > 0 ? lessons[index - 1] : null,
      next: index >= 0 && index < lessons.length - 1
          ? lessons[index + 1]
          : null,
      onOpenLesson: _open,
    );
  }

  Widget _outline(LocalCourseStore store, CourseLesson? selected) {
    if (_course.modules.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'El profesor aun no agrega modulos.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        ),
      );
    }
    final enrolled = store.isEnrolled(_course);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'ESQUEMA DEL CURSO',
          style: TextStyle(
            color: CoursesColors.muted,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        for (final m in _course.modules)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CoursePanel(
              padding: EdgeInsets.zero,
              child: Theme(
                data: ThemeData(
                  dividerColor: Colors.transparent,
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: CoursesColors.primary,
                  ),
                ),
                child: ExpansionTile(
                  initiallyExpanded: true,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    m.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: CoursesColors.ink,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        enrolled
                            ? '${store.completedInModule(_course, m)} de ${m.lessons.length} lecciones'
                            : '${m.lessons.length} lecciones',
                      ),
                      if (enrolled) ...[
                        const SizedBox(height: 6),
                        CourseProgressBar(
                          value: store.percentInModule(_course, m) / 100,
                        ),
                      ],
                    ],
                  ),
                  children: [
                    for (final l in m.lessons) _lessonTile(store, l, selected),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _lessonTile(
    LocalCourseStore store,
    CourseLesson l,
    CourseLesson? selected,
  ) {
    final enrolled = store.isEnrolled(_course);
    final done = enrolled && store.isLessonDone(_course, l.id);
    final locked = enrolled && !store.isLessonUnlocked(_course, l);
    return ListTile(
      dense: true,
      selected: selected?.id == l.id,
      selectedTileColor: CoursesColors.wine50,
      leading: Icon(
        done
            ? Icons.check_circle_rounded
            : (locked ? Icons.lock_outline : Icons.play_circle_outline),
        color: done ? CoursesColors.wine600 : CoursesColors.gray400,
      ),
      title: Text(l.title),
      subtitle: Text(
        locked ? 'Completa la leccion anterior' : l.duration,
      ),
      onTap: () => _open(l),
    );
  }

  Widget _welcome(LocalCourseStore store) {
    final enrolled = store.isEnrolled(_course) && store.canEnroll;
    final pending = enrolled ? store.nextPendingLesson(_course) : null;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.school_outlined,
                size: 60, color: CoursesColors.wine500),
            const SizedBox(height: 16),
            Text(
              _course.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: CoursesColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _course.description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: CoursesColors.muted),
            ),
            const SizedBox(height: 18),
            if (pending != null)
              FilledButton.icon(
                onPressed: () => _open(pending),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Continuar: ${pending.title}'),
              )
            else
              const Text(
                'Selecciona una leccion del esquema para comenzar.',
                style: TextStyle(
                  color: CoursesColors.wine700,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- apuntes

  Widget _notesTab(LocalCourseStore store) {
    if (!store.isEnrolled(_course)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Inscribete al curso para guardar tus apuntes.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        ),
      );
    }
    final withNotes = _lessons
        .where((l) => store.noteFor(_course, l.id).trim().isNotEmpty)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CoursePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.edit_note_rounded, color: CoursesColors.wine700),
                  SizedBox(width: 8),
                  Text(
                    'Apuntes rapidos del curso',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: CoursesColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              NoteField(
                key: const ValueKey('note_general'),
                initial: store.noteFor(_course, kGeneralNoteKey),
                hint: 'Ideas, dudas o pendientes del curso...',
                onChanged: (v) => store.setNote(_course, kGeneralNoteKey, v),
              ),
            ],
          ),
        ),
        const CourseSectionTitle('Apuntes por leccion'),
        if (withNotes.isEmpty)
          const Text(
            'Aun no tienes apuntes en lecciones. Abre una leccion y usa "Mis apuntes".',
            style: TextStyle(color: CoursesColors.muted),
          ),
        for (final l in withNotes)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: CoursePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: CoursesColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  NoteField(
                    key: ValueKey('note_${l.id}'),
                    initial: store.noteFor(_course, l.id),
                    minLines: 2,
                    onChanged: (v) => store.setNote(_course, l.id, v),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Builder(
                      builder: (tabContext) => TextButton(
                        onPressed: () {
                          _open(l);
                          DefaultTabController.of(tabContext).animateTo(0);
                        },
                        child: const Text('Abrir leccion'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // --------------------------------------------------------- evaluaciones

  Widget _assignmentsTab(LocalCourseStore store) {
    if (_course.assignments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Este curso no tiene tareas.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final a in _course.assignments)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CoursePanel(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: const Icon(Icons.assignment_outlined,
                    color: CoursesColors.wine700),
                title: Text(
                  a.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      CoursePill(
                        text: a.dueAt > 0
                            ? 'Vence ${fmtDateTime(a.dueAt)}'
                            : 'Sin fecha',
                        icon: Icons.event_outlined,
                        background: CoursesColors.gray100,
                        foreground: CoursesColors.gray700,
                      ),
                      if (a.required)
                        const CoursePill(
                          text: 'Requerida',
                          icon: Icons.workspace_premium_outlined,
                        ),
                      if (store.canEnroll)
                        AssignmentStatusPill(course: _course, assignment: a),
                    ],
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  NexusPageRoute(
                    builder: (_) =>
                        AssignmentPage(course: _course, assignment: a),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _evaluationsTab() {
    if (_course.evaluations.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Este curso no tiene evaluaciones.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        ),
      );
    }
    final store = LocalCourseStore.instance;
    final enrolled = store.isEnrolled(_course);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final e in _course.evaluations)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CoursePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.quiz_outlined,
                          color: CoursesColors.wine700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: CoursesColors.ink,
                              ),
                            ),
                            if (e.description.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                e.description,
                                style: const TextStyle(
                                  color: CoursesColors.muted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              '${e.validItems.length} preguntas - aprueba con ${e.passingScore}%',
                              style: const TextStyle(
                                color: CoursesColors.muted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (e.timeLimitMinutes > 0)
                                  CoursePill(
                                    text: '${e.timeLimitMinutes} min',
                                    icon: Icons.timer_outlined,
                                    background: CoursesColors.gray100,
                                    foreground: CoursesColors.gray700,
                                  ),
                                CoursePill(
                                  text: store.attemptsLeft(_course, e) == null
                                      ? 'Intentos ilimitados'
                                      : 'Intentos: ${store.attemptsUsed(_course, e)} de ${e.maxAttempts}',
                                  icon: Icons.repeat_rounded,
                                  background: CoursesColors.gray100,
                                  foreground: CoursesColors.gray700,
                                ),
                                if (e.rubric.isNotEmpty)
                                  const CoursePill(
                                    text: 'Con rubrica',
                                    icon: Icons.fact_check_outlined,
                                    background: CoursesColors.gray100,
                                    foreground: CoursesColors.gray700,
                                  ),
                                if (e.proctored)
                                  const CoursePill(
                                    text: 'Supervisada',
                                    icon: Icons.shield_outlined,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (e.required) ...[
                        const SizedBox(width: 8),
                        const CoursePill(text: 'Requerida'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _evalStatus(store, e)),
                      FilledButton(
                        onPressed: enrolled &&
                                e.validItems.isNotEmpty &&
                                store.attemptsLeft(_course, e) != 0
                            ? () => Navigator.push(
                                  context,
                                  NexusPageRoute(
                                    builder: (_) => EvaluationPage(
                                      course: _course,
                                      evaluation: e,
                                    ),
                                  ),
                                )
                            : null,
                        child: Text(
                          store.attemptsLeft(_course, e) == 0
                              ? 'Sin intentos'
                              : (store.attemptsUsed(_course, e) == 0
                                  ? 'Comenzar'
                                  : 'Nuevo intento'),
                        ),
                      ),
                    ],
                  ),
                  if (!enrolled)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Inscribete al curso para resolver las evaluaciones.',
                        style: TextStyle(
                          color: CoursesColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _evalStatus(LocalCourseStore store, CourseEvaluation e) {
    final best = store.bestScore(_course, e);
    if (store.isEvaluationPassed(_course, e)) {
      return Align(
        alignment: Alignment.centerLeft,
        child: CoursePill(
          text: 'Aprobada ($best%)',
          icon: Icons.check_circle_rounded,
          background: CoursesColors.wine600,
          foreground: CoursesColors.white,
        ),
      );
    }
    if (best != null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: CoursePill(
          text: 'Mejor resultado: $best%',
          background: CoursesColors.gray100,
          foreground: CoursesColors.gray700,
        ),
      );
    }
    return const Align(
      alignment: Alignment.centerLeft,
      child: CoursePill(
        text: 'Sin intentar',
        background: CoursesColors.gray100,
        foreground: CoursesColors.gray700,
      ),
    );
  }

  // ---------------------------------------------------------- certificado

  Widget _certificateTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CertificatePanel(course: _course),
      ],
    );
  }
}
