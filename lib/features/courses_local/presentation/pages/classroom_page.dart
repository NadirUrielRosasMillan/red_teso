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
  bool _outlineOpen = true;
  String _query = '';
  final Set<String> _collapsed = {};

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
        animation: kNexusUi,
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
                bottom: TabBar(
                  isScrollable: MediaQuery.sizeOf(context).width < 600,
                  tabAlignment: MediaQuery.sizeOf(context).width < 600
                      ? TabAlignment.start
                      : null,
                  tabs: const [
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
                Icon(Icons.info_outline,
                    size: 18, color: CoursesColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    store.canEnroll
                        ? 'No estas inscrito: tu avance no se registra.'
                        : 'Vista de consulta: el avance solo lo registran los alumnos.',
                    style: TextStyle(color: CoursesColors.muted),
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
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: _outlineOpen ? 360 : 0,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: 360,
                maxWidth: 360,
                child: _outline(store, selected),
              ),
            ),
          ),
          VerticalDivider(width: 1, color: CoursesColors.line),
          Expanded(
            child: selected == null
                ? _welcome(store)
                : _readerFrame(store, selected),
          ),
        ],
      );
    }
    return selected == null
        ? _outline(store, null)
        : _reader(store, selected, showBack: true);
  }

  /// Barra delgada sobre la leccion (como NetAcad): mostrar u ocultar el
  /// esquema, ubicacion y flechas laterales para avanzar.
  Widget _readerFrame(LocalCourseStore store, CourseLesson lesson) {
    final lessons = _lessons;
    final index = lessons.indexOf(lesson);
    final prev = index > 0 ? lessons[index - 1] : null;
    final next =
        index >= 0 && index < lessons.length - 1 ? lessons[index + 1] : null;
    final done = store.isEnrolled(_course) && store.isLessonDone(_course, lesson.id);
    final blocked = store.isEnrolled(_course) &&
        store.canEnroll &&
        _course.sequential &&
        !done;

    Widget arrow(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
          message: tip,
          child: Material(
            color: CoursesColors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: onTap == null ? CoursesColors.line : CoursesColors.wine500,
                width: 1.4,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap,
              child: SizedBox(
                width: 34,
                height: 64,
                child: Icon(
                  icon,
                  color: onTap == null ? CoursesColors.gray400 : CoursesColors.wine600,
                ),
              ),
            ),
          ),
        );

    return Column(
      children: [
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: CoursesColors.white,
            border: Border(bottom: BorderSide(color: CoursesColors.line)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: _outlineOpen ? 'Ocultar esquema' : 'Mostrar esquema',
                icon: Icon(
                  _outlineOpen ? Icons.menu_open_rounded : Icons.menu_rounded,
                  color: CoursesColors.gray700,
                ),
                onPressed: () => setState(() => _outlineOpen = !_outlineOpen),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${_numberOf(lesson)}  ${lesson.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: CoursesColors.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Text(
                '${index + 1} / ${lessons.length}',
                style: TextStyle(color: CoursesColors.muted, fontSize: 13),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _reader(store, lesson, showBack: false)),
              Positioned(
                left: 10,
                top: 0,
                bottom: 0,
                child: Center(
                  child: arrow(Icons.chevron_left_rounded, 'Leccion anterior',
                      prev == null ? null : () => _open(prev)),
                ),
              ),
              Positioned(
                right: 10,
                top: 0,
                bottom: 0,
                child: Center(
                  child: arrow(
                    Icons.chevron_right_rounded,
                    blocked && next != null
                        ? 'Completa esta leccion para continuar'
                        : 'Siguiente leccion',
                    next == null || blocked
                        ? null
                        : () => _open(next),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Numero de la leccion dentro del curso, por ejemplo "2.3".
  String _numberOf(CourseLesson l) {
    for (var i = 0; i < _course.modules.length; i++) {
      final j = _course.modules[i].lessons.indexOf(l);
      if (j >= 0) return '${i + 1}.${j + 1}';
    }
    return '';
  }

  Widget _reader(
    LocalCourseStore store,
    CourseLesson lesson, {
    required bool showBack,
  }) {
    final lessons = _lessons;
    final index = lessons.indexOf(lesson);
    CourseModule? module;
    var moduleIndex = 0;
    for (var i = 0; i < _course.modules.length; i++) {
      if (_course.modules[i].lessons.contains(lesson)) {
        module = _course.modules[i];
        moduleIndex = i;
      }
    }
    return LessonReader(
      key: ValueKey(lesson.id),
      course: _course,
      lesson: lesson,
      moduleTitle: module?.title ?? '',
      moduleNumber: moduleIndex + 1,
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
      return Center(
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
    final q = _query.trim().toLowerCase();
    return Container(
      color: CoursesColors.white,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: CoursesColors.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.menu_book_rounded,
                        size: 18, color: CoursesColors.wine700),
                    const SizedBox(width: 8),
                    Text(
                      'Esquema del curso',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: CoursesColors.ink,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  height: 3,
                  width: 128,
                  decoration: BoxDecoration(
                    color: CoursesColors.wine600,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Buscar en el esquema',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      filled: true,
                      fillColor: CoursesColors.gray100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                for (var i = 0; i < _course.modules.length; i++)
                  if (q.isEmpty ||
                      _course.modules[i].title.toLowerCase().contains(q) ||
                      _course.modules[i].lessons
                          .any((l) => l.title.toLowerCase().contains(q)))
                    _moduleSection(store, i, selected, enrolled, q),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _moduleSection(
    LocalCourseStore store,
    int i,
    CourseLesson? selected,
    bool enrolled,
    String q,
  ) {
    final m = _course.modules[i];
    final open = q.isNotEmpty || !_collapsed.contains(m.id);
    final percent = enrolled ? store.percentInModule(_course, m) : 0;
    final lessons = [
      for (var j = 0; j < m.lessons.length; j++)
        if (q.isEmpty ||
            m.title.toLowerCase().contains(q) ||
            m.lessons[j].title.toLowerCase().contains(q))
          j,
    ];
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: CoursesColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() {
              if (!_collapsed.remove(m.id)) _collapsed.add(m.id);
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MODULO ${i + 1}',
                              style: TextStyle(
                                color: CoursesColors.wine600,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              m.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: CoursesColors.ink,
                                fontSize: 14.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: open ? CoursesColors.wine600 : CoursesColors.gray100,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: open ? Colors.white : CoursesColors.gray700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: enrolled ? percent / 100 : 0,
                            minHeight: 5,
                            backgroundColor: CoursesColors.gray100,
                            valueColor: AlwaysStoppedAnimation(
                              CoursesColors.wine600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        enrolled
                            ? '$percent%'
                            : '${m.lessons.length} lecc.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: CoursesColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? Column(
                    children: [
                      if (m.lessons.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Text(
                            'Sin lecciones todavia.',
                            style: TextStyle(color: CoursesColors.muted, fontSize: 13),
                          ),
                        ),
                      for (var k = 0; k < lessons.length; k++)
                        _lessonTile(
                          store,
                          m.lessons[lessons[k]],
                          selected,
                          '${i + 1}.${lessons[k] + 1}',
                          first: k == 0,
                          last: k == lessons.length - 1,
                        ),
                      const SizedBox(height: 8),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _lessonTile(
    LocalCourseStore store,
    CourseLesson l,
    CourseLesson? selected,
    String number, {
    bool first = false,
    bool last = false,
  }) {
    final enrolled = store.isEnrolled(_course);
    final done = enrolled && store.isLessonDone(_course, l.id);
    final locked = enrolled && !store.isLessonUnlocked(_course, l);
    final current = selected?.id == l.id;

    Widget node;
    if (done) {
      node = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: CoursesColors.wine600,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
      );
    } else if (locked) {
      node = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: CoursesColors.gray100,
          shape: BoxShape.circle,
          border: Border.all(color: CoursesColors.gray400),
        ),
        child: Icon(Icons.lock_rounded, size: 11, color: CoursesColors.gray400),
      );
    } else {
      node = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: CoursesColors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: current ? CoursesColors.wine600 : CoursesColors.gray400,
            width: current ? 5 : 1.6,
          ),
        ),
      );
    }

    return Material(
      color: current ? CoursesColors.wine50 : Colors.transparent,
      child: InkWell(
        onTap: () => _open(l),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                color: current ? CoursesColors.wine600 : Colors.transparent,
              ),
              const SizedBox(width: 18),
              SizedBox(
                width: 22,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: first ? 22 : 0,
                      bottom: last ? null : 0,
                      height: last ? 22 : null,
                      child: Container(
                        width: 2,
                        color: CoursesColors.line,
                      ),
                    ),
                    node,
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$number  ${l.title}',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                          color: locked ? CoursesColors.muted : CoursesColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        locked ? 'Completa la leccion anterior' : l.duration,
                        style: TextStyle(fontSize: 12, color: CoursesColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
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
            Icon(Icons.school_outlined,
                size: 60, color: CoursesColors.wine500),
            const SizedBox(height: 16),
            Text(
              _course.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: CoursesColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _course.description,
              textAlign: TextAlign.center,
              style: TextStyle(color: CoursesColors.muted),
            ),
            const SizedBox(height: 18),
            if (pending != null)
              FilledButton.icon(
                onPressed: () => _open(pending),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Continuar: ${pending.title}'),
              )
            else
              Text(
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
      return Center(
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
              Row(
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
          Text(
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
                    style: TextStyle(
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
      return Center(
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
                leading: Icon(Icons.assignment_outlined,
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
      return Center(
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
                      Icon(Icons.quiz_outlined,
                          color: CoursesColors.wine700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: CoursesColors.ink,
                              ),
                            ),
                            if (e.description.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                e.description,
                                style: TextStyle(
                                  color: CoursesColors.muted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              '${e.validItems.length} preguntas - aprueba con ${e.passingScore}%',
                              style: TextStyle(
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
                                  CoursePill(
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
                    Padding(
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
          foreground: CoursesColors.onBrand,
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
    return Align(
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
