import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import '../../data/demo_courses.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';
import '../widgets/nexus_chrome.dart';

/// Panel del profesor: resumen, lista de cursos y acciones rapidas
/// (editar, vista previa, publicar o dejar en borrador, eliminar).
class TeacherCoursesPage extends StatelessWidget {
  const TeacherCoursesPage({super.key});

  Future<void> _confirmDelete(BuildContext context, LocalCourse c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar curso'),
        content: Text(
          'Se eliminara "${c.title}" con sus modulos y lecciones. Esta accion no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: CoursesColors.inkFixed,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok == true) LocalCourseStore.instance.removeCourse(c);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: kNexusUi,
        builder: (context, _) {
          final courses = LocalCourseStore.instance.manageableCourses;
          final published = courses.where((c) => c.published).length;
          final lessons = courses.fold<int>(0, (s, c) => s + c.lessonCount);
          final enrolled = courses.fold<int>(0, (s, c) => s + c.enrolled);
          final width = MediaQuery.sizeOf(context).width;
          final pad = width >= 640 ? 24.0 : 16.0;

          return Scaffold(
            appBar: nexusTopBar(
              context,
              title: 'Panel del profesor',
              subtitle: 'ConectaTEC Aprende',
              actions: [
                const NotificationBell(),
                NexusIconAction(
                  icon: Icons.visibility_outlined,
                  tooltip: 'Vista alumno',
                  onPressed: () => Navigator.push(
                    context,
                    NexusPageRoute(
                      builder: (_) => const StudentCoursesPage(),
                    ),
                  ),
                ),
              ],
              menu: [
                NexusMenuEntry(
                  Icons.playlist_add_rounded,
                  'Cargar cursos de prueba',
                  () => _demo(context, true),
                ),
                NexusMenuEntry(
                  Icons.delete_sweep_outlined,
                  'Quitar cursos de prueba',
                  () => _demo(context, false),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: CoursesColors.wine700,
              foregroundColor: CoursesColors.onBrand,
              onPressed: () => Navigator.push(
                context,
                NexusPageRoute(builder: (_) => const CourseEditorPage()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Crear curso'),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1560),
                child: _layout(
                  context,
                  pad: pad,
                  rail: _sideRail(context, courses, published, enrolled, pad),
                  children: [
                    if (LocalCourseStore.instance.loading)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: LinearProgressIndicator(),
                      ),
                    if (LocalCourseStore.instance.error != null)
                      CourseErrorBanner(
                        message: LocalCourseStore.instance.error!,
                      ),
                    NexusReveal(
                      child: NexusHeroHeader(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const NexusShineText(
                              'Tu estudio de cursos',
                              style: TextStyle(
                                color: CoursesColors.onBrand,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Crea, publica y sigue el avance de tus alumnos.',
                              style: TextStyle(
                                color: CoursesColors.brand100,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 18),
                            LayoutBuilder(builder: (context, box) {
                              const gap = 10.0;
                              final cols = box.maxWidth >= 600 ? 5 : 3;
                              final w =
                                  (box.maxWidth - gap * (cols - 1)) / cols;
                              return Wrap(
                                spacing: gap,
                                runSpacing: gap,
                                children: [
                                  _stat(courses.length, 'Cursos', w),
                                  _stat(published, 'Publicados', w),
                                  _stat(courses.length - published,
                                      'Borradores', w),
                                  _stat(lessons, 'Lecciones', w),
                                  _stat(enrolled, 'Inscritos', w),
                                ],
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (courses.isEmpty)
                      const _EmptyTeacher()
                    else
                      LayoutBuilder(builder: (context, box) {
                        const gap = 14.0;
                        final cols = box.maxWidth >= 1250
                            ? 3
                            : (box.maxWidth >= 720 ? 2 : 1);
                        final w = (box.maxWidth - gap * (cols - 1)) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (var i = 0; i < courses.length; i++)
                              SizedBox(
                                width: w,
                                child: NexusReveal(
                                  key: ValueKey('t-${courses[i].id}'),
                                  index: i + 1,
                                  child: NexusTiltCard(
                                    maxTilt: 0.03,
                                    lift: 4,
                                    child: _courseCard(context, courses[i]),
                                  ),
                                ),
                              ),
                          ],
                        );
                      }),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _demo(BuildContext context, bool load) {
    final store = LocalCourseStore.instance;
    final n = load ? loadDemoCourses(store) : removeDemoCourses(store);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(load
          ? (n == 0
              ? 'Los cursos de prueba ya estaban cargados.'
              : 'Se agregaron $n cursos de prueba.')
          : 'Se quitaron $n cursos de prueba.'),
    ));
  }

  /// En PC: columna lateral + contenido. En celular y tableta: lista.
  Widget _layout(
    BuildContext context, {
    required double pad,
    required Widget rail,
    required List<Widget> children,
  }) {
    final desktop = MediaQuery.sizeOf(context).width >= 1180;
    if (!desktop) {
      return ListView(
        padding: EdgeInsets.fromLTRB(pad, 16, pad, 96),
        children: children,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 300, child: rail),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(24, 20, pad, 96),
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _sideRail(
    BuildContext context,
    List<LocalCourse> courses,
    int published,
    int enrolled,
    double pad,
  ) {
    final top = [...courses]..sort((a, b) => b.enrolled.compareTo(a.enrolled));
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, 20, 0, 40),
      children: [
        NexusReveal(
          child: NexusProfileCard(stats: [
            (courses.length, 'cursos'),
            (published, 'publicados'),
            (enrolled, 'alumnos'),
          ]),
        ),
        const SizedBox(height: 14),
        NexusReveal(
          index: 1,
          child: NexusSideCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Acciones rapidas',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 10),
                _quick(context, Icons.add_circle_outline_rounded,
                    'Crear curso', () {
                  Navigator.push(
                    context,
                    NexusPageRoute(builder: (_) => const CourseEditorPage()),
                  );
                }),
                _quick(context, Icons.visibility_outlined, 'Ver como alumno',
                    () {
                  Navigator.push(
                    context,
                    NexusPageRoute(builder: (_) => const StudentCoursesPage()),
                  );
                }),
                _quick(context, Icons.science_outlined,
                    'Cargar cursos de prueba', () => _demo(context, true)),
              ],
            ),
          ),
        ),
        if (top.isNotEmpty) ...[
          const SizedBox(height: 14),
          NexusReveal(
            index: 2,
            child: NexusSideCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mas solicitados',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: CoursesColors.ink,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final c in top.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: CourseCover(course: c),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              c.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: CoursesColors.ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          CoursePill(text: '${c.enrolled}'),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        NexusReveal(
          index: 3,
          child: NexusSideCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lo que reciben tus alumnos',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Medallas por su avance y un certificado verificable al '
                  'terminar.',
                  style: TextStyle(color: CoursesColors.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    for (final m in nexusMedals().take(3))
                      NexusMedalBadge(
                        size: 52,
                        medal: NexusMedal(
                          title: m.title,
                          detail: m.detail,
                          icon: m.icon,
                          progress: m.goal,
                          goal: m.goal,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const NexusCertificateMini(
                  example: true,
                  studentName: 'Nombre del alumno',
                  courseTitle: 'Titulo de tu curso',
                  folio: 'TESOEM-0000',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const NexusReveal(index: 4, child: NexusInstitutionCard()),
      ],
    );
  }

  Widget _quick(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: CoursesColors.wine50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: CoursesColors.wine700),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: CoursesColors.gray700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: CoursesColors.gray400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(int value, String label, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: CoursesColors.onBrand.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CoursesColors.onBrand.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexusCountUp(
            value: value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: CoursesColors.onBrand,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: CoursesColors.brand100, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _courseCard(BuildContext context, LocalCourse c) {
    final store = LocalCourseStore.instance;
    return CoursePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CourseCover(course: c),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: CoursesColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${c.modules.length} modulos - ${c.lessonCount} lecciones - ${c.isLive ? 'En linea' : 'Por modulos'}${store.isAdmin && c.ownerName.isNotEmpty ? ' - ${c.ownerName}' : ''}',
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
                        CoursePill(
                          text: c.published ? 'Publicado' : 'Borrador',
                          background: c.published
                              ? CoursesColors.wine600
                              : CoursesColors.gray100,
                          foreground: c.published
                              ? CoursesColors.onBrand
                              : CoursesColors.gray700,
                        ),
                        if (c.certificate) const CertificateBadge(),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  NexusPageRoute(
                    builder: (_) => CourseEditorPage(course: c),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  foregroundColor: CoursesColors.wine800,
                  side: BorderSide(color: CoursesColors.wine300),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  NexusPageRoute(
                    builder: (_) => CourseStatsPage(course: c),
                  ),
                ),
                icon: const Icon(Icons.insights_outlined, size: 18),
                label: const Text('Seguimiento'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  foregroundColor: CoursesColors.wine800,
                  side: BorderSide(color: CoursesColors.wine300),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  NexusPageRoute(
                    builder: (_) => CoursePreviewPage(course: c),
                  ),
                ),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Vista previa'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  foregroundColor: CoursesColors.gray700,
                  side: BorderSide(color: CoursesColors.line),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Switch(
                value: c.published,
                activeTrackColor: CoursesColors.wine600,
                onChanged: (v) {
                  c.published = v;
                  store.changed();
                },
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Publicado en el catalogo',
                  style: TextStyle(color: CoursesColors.gray700),
                ),
              ),
              IconButton(
                tooltip: 'Eliminar curso',
                icon: Icon(
                  Icons.delete_outline,
                  color: CoursesColors.muted,
                ),
                onPressed: () => _confirmDelete(context, c),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyTeacher extends StatelessWidget {
  const _EmptyTeacher();

  @override
  Widget build(BuildContext context) {
    return const NexusEmptyState(
      icon: Icons.library_books_outlined,
      message: 'Aun no tienes cursos. Crea el primero con el boton "Crear curso".',
    );
  }
}
