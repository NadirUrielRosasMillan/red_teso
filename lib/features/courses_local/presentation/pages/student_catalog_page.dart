import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';

const List<String> _kLevels = [kLevelBasic, 'Intermedio', 'Avanzado'];

const Map<String, String> _kModalityLabels = {
  'modulos': 'Por modulos',
  'en_linea': 'En linea con clases',
};

const Map<String, String> _kPriceLabels = {
  'gratis': 'Solo gratis',
  'pago': 'Solo de pago',
};

const Map<String, String> _kOrderLabels = {
  'recientes': 'Mas recientes',
  'valorados': 'Mejor valorados',
  'precio_asc': 'Precio: menor a mayor',
  'precio_desc': 'Precio: mayor a menor',
};

/// Catalogo de cursos del estudiante (mobile first).
class StudentCoursesPage extends StatefulWidget {
  const StudentCoursesPage({super.key});

  @override
  State<StudentCoursesPage> createState() => _StudentCoursesPageState();
}

class _StudentCoursesPageState extends State<StudentCoursesPage> {
  final TextEditingController _query = TextEditingController();
  String _category = '';
  String _career = '';
  String _modality = '';
  String _level = '';
  String _price = '';
  String _order = 'recientes';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  int get _activeFilters => [_career, _modality, _level, _price]
      .where((v) => v.isNotEmpty)
      .length;

  List<LocalCourse> _filtered(List<LocalCourse> all) {
    final q = _query.text.trim().toLowerCase();
    final result = all.where((c) {
      if (!c.published) return false;
      if (q.isNotEmpty) {
        final text =
            '${c.title} ${c.description} ${c.summary} ${c.instructor}'
                .toLowerCase();
        if (!text.contains(q)) return false;
      }
      if (_category.isNotEmpty && c.category != _category) return false;
      if (_career.isNotEmpty && !c.targetsCareer(_career)) return false;
      if (_modality.isNotEmpty && c.modality != _modality) return false;
      if (_level.isNotEmpty && c.level != _level) return false;
      if (_price == 'gratis' && c.price != 0) return false;
      if (_price == 'pago' && c.price <= 0) return false;
      return true;
    }).toList();

    if (_order == 'precio_asc') {
      result.sort((a, b) => a.price.compareTo(b.price));
    } else if (_order == 'precio_desc') {
      result.sort((a, b) => b.price.compareTo(a.price));
    } else if (_order == 'valorados') {
      result.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return result;
  }

  void _clearFilters() {
    setState(() {
      _category = '';
      _career = '';
      _modality = '';
      _level = '';
      _price = '';
      _order = 'recientes';
    });
  }

  void _openFilters(List<LocalCourse> all) {
    final published = all.where((c) => c.published).toList();
    final careers = published
        .expand((c) => c.careerList)
        .where((n) => n != 'Todas las carreras')
        .toSet()
        .toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CoursesColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(builder: (context, setSheet) {
          void pick(VoidCallback change) {
            setState(change);
            setSheet(() {});
          }

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.8,
            minChildSize: 0.4,
            maxChildSize: 0.95,
            builder: (context, scroll) => ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CoursesColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filtros',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: CoursesColors.ink,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _clearFilters();
                        setSheet(() {});
                      },
                      child: const Text('Limpiar'),
                    ),
                  ],
                ),
                _group(
                  'Carrera',
                  {for (final c in careers) c: c},
                  _career,
                  (v) => pick(() => _career = v),
                ),
                _group(
                  'Tipo de curso',
                  _kModalityLabels,
                  _modality,
                  (v) => pick(() => _modality = v),
                ),
                _group(
                  'Nivel',
                  {for (final l in _kLevels) l: l},
                  _level,
                  (v) => pick(() => _level = v),
                ),
                _group(
                  'Precio',
                  _kPriceLabels,
                  _price,
                  (v) => pick(() => _price = v),
                ),
                _group(
                  'Ordenar por',
                  _kOrderLabels,
                  _order,
                  (v) => pick(() => _order = v.isEmpty ? 'recientes' : v),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Ver resultados'),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  /// Grupo de chips de seleccion unica. Tocar el chip activo lo desmarca.
  Widget _group(
    String title,
    Map<String, String> options,
    String selected,
    ValueChanged<String> onPick,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: CoursesColors.gray700,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in options.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: selected == entry.key,
                showCheckmark: false,
                selectedColor: CoursesColors.wine200,
                backgroundColor: CoursesColors.white,
                side: const BorderSide(color: CoursesColors.line),
                labelStyle: TextStyle(
                  color: selected == entry.key
                      ? CoursesColors.wine900
                      : CoursesColors.gray700,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) =>
                    onPick(selected == entry.key ? '' : entry.key),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: AnimatedBuilder(
        animation: LocalCourseStore.instance,
        builder: (context, _) {
          final all = LocalCourseStore.instance.courses;
          final courses = _filtered(all);
          final categories = all
              .where((c) => c.published)
              .map((c) => c.category)
              .toSet()
              .toList();
          final wide = MediaQuery.sizeOf(context).width >= 640;
          final pad = wide ? 24.0 : 16.0;

          return Scaffold(
            appBar: AppBar(
              title: const Text('Cursos TESOEM'),
              actions: [
                const NotificationBell(),
                IconButton(
                  tooltip: 'Verificar certificado',
                  icon: const Icon(Icons.verified_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    NexusPageRoute(
                      builder: (_) => const CertificateVerifyPage(),
                    ),
                  ),
                ),
                if (LocalCourseStore.instance.isTeacher)
                  IconButton(
                    tooltip: 'Panel del profesor',
                    icon: const Icon(Icons.school_outlined),
                    onPressed: () => Navigator.push(
                      context,
                      NexusPageRoute(
                        builder: (_) => const TeacherCoursesPage(),
                      ),
                    ),
                  ),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(pad, 12, pad, 40),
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
                    _hero(all),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _categoryChip('Todos', ''),
                                for (final c in categories)
                                  _categoryChip(c, c),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _filterButton(all),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${courses.length} ${courses.length == 1 ? 'curso' : 'cursos'}',
                      style: const TextStyle(
                        color: CoursesColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (courses.isEmpty)
                      const _EmptyCatalog()
                    else
                      _grid(courses),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hero(List<LocalCourse> all) {
    final store = LocalCourseStore.instance;
    final published = all.where((c) => c.published).toList();
    final mine = published.where(store.isEnrolled).length;
    final certs = published.where((c) => c.certificate).length;
    return NexusReveal(
      child: NexusHeroHeader(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NexusReveal(
              delay: const Duration(milliseconds: 120),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: CoursesColors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: CoursesColors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        size: 14, color: CoursesColors.wine200),
                    SizedBox(width: 6),
                    Text(
                      'NEXUS APRENDE',
                      style: TextStyle(
                        color: CoursesColors.wine100,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const NexusReveal(
              delay: Duration(milliseconds: 200),
              child: NexusShineText(
                'Aprende sin limites',
                style: TextStyle(
                  color: CoursesColors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                  height: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 6),
            const NexusReveal(
              delay: Duration(milliseconds: 280),
              child: Text(
                'Busca por nombre o elige una categoria.',
                style: TextStyle(color: CoursesColors.wine100, fontSize: 15),
              ),
            ),
            const SizedBox(height: 18),
            NexusReveal(
              delay: const Duration(milliseconds: 360),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _heroStat(published.length, 'cursos'),
                  _heroStat(mine, 'inscritos'),
                  _heroStat(certs, 'con certificado'),
                ],
              ),
            ),
            const SizedBox(height: 18),
            NexusReveal(
              delay: const Duration(milliseconds: 440),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: CoursesColors.ink.withValues(alpha: 0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                      spreadRadius: -6,
                    ),
                  ],
                ),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar por titulo, descripcion o docente',
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: CoursesColors.wine700),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _query.clear();
                              setState(() {});
                            },
                          ),
                    filled: true,
                    fillColor: CoursesColors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                          color: CoursesColors.wine300, width: 2),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroStat(int value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: CoursesColors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CoursesColors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          NexusCountUp(
            value: value,
            style: const TextStyle(
              color: CoursesColors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(color: CoursesColors.wine100, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(String label, String value) {
    final selected = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: NexusPressable(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => setState(() => _category = value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              curve: NexusCurves.out,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: selected
                    ? const LinearGradient(
                        colors: [CoursesColors.wine800, CoursesColors.wine600],
                      )
                    : null,
                color: selected ? null : CoursesColors.white,
                border: Border.all(
                  color: selected ? Colors.transparent : CoursesColors.line,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: CoursesColors.wine700.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                          spreadRadius: -3,
                        ),
                      ]
                    : null,
              ),
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  color: selected ? CoursesColors.white : CoursesColors.gray700,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterButton(List<LocalCourse> all) {
    final n = _activeFilters;
    return OutlinedButton.icon(
      onPressed: () => _openFilters(all),
      icon: const Icon(Icons.tune_rounded, size: 18),
      label: Text(n == 0 ? 'Filtros' : 'Filtros ($n)'),
      style: OutlinedButton.styleFrom(
        foregroundColor: CoursesColors.wine800,
        backgroundColor: n == 0 ? CoursesColors.white : CoursesColors.wine50,
        side: BorderSide(
          color: n == 0 ? CoursesColors.line : CoursesColors.wine300,
        ),
        minimumSize: const Size(48, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    );
  }

  Widget _grid(List<LocalCourse> courses) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 16.0;
      final cols = box.maxWidth >= 1000
          ? 3
          : box.maxWidth >= 640
              ? 2
              : 1;
      final cardWidth = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < courses.length; i++)
            SizedBox(
              width: cardWidth,
              child: NexusReveal(
                key: ValueKey('reveal-${courses[i].id}'),
                index: i,
                child: NexusTiltCard(
                  child: CourseCatalogCard(course: courses[i]),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Tarjeta de curso: portada, insignia de certificado, instructor, datos
/// clave, valoracion, progreso (si esta inscrito) y precio.
class CourseCatalogCard extends StatelessWidget {
  const CourseCatalogCard({super.key, required this.course});

  final LocalCourse course;

  void _open(BuildContext context) {
    Navigator.push(
      context,
      NexusPageRoute(
        builder: (_) => CoursePreviewPage(course: course, studentMode: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = LocalCourseStore.instance;
    final enrolled = store.isEnrolled(course);
    final percent = store.percentFor(course);

    return Material(
      color: CoursesColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: CoursesColors.line),
      ),
      child: InkWell(
        onTap: () => _open(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 168,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'nexus-cover-${course.id}',
                    child: CourseCover(course: course),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0x66140A0E)],
                        stops: [0.45, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: CoursePill(
                      text: course.level,
                      background: CoursesColors.white,
                      foreground: CoursesColors.wine900,
                    ),
                  ),
                  if (course.certificate)
                    const Positioned(
                      right: 12,
                      top: 12,
                      child: CertificateBadge(onDark: true),
                    ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: CoursePill(
                      text: course.isLive
                          ? 'En linea con clases'
                          : 'Por modulos',
                      background: CoursesColors.ink,
                      foreground: CoursesColors.white,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoursePill(text: course.category),
                  const SizedBox(height: 10),
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: CoursesColors.ink,
                    ),
                  ),
                  if (course.instructor.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      course.instructor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: CoursesColors.wine700,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    course.summary.isEmpty
                        ? course.description
                        : course.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: CoursesColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _meta(Icons.schedule_outlined, course.duration),
                      _meta(
                        Icons.menu_book_outlined,
                        '${course.lessonCount} lecciones',
                      ),
                      _rating(),
                    ],
                  ),
                  if (enrolled) ...[
                    const SizedBox(height: 14),
                    CourseProgressBar(
                      value: percent / 100,
                      label: '$percent% completado',
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          course.isFree
                              ? 'Gratis'
                              : '${course.currency} ${course.price.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: CoursesColors.wine700,
                          ),
                        ),
                      ),
                      CoursePrimaryButton(
                        small: true,
                        icon: enrolled
                            ? Icons.play_arrow_rounded
                            : Icons.arrow_forward_rounded,
                        label: enrolled ? 'Continuar' : 'Ver curso',
                        onPressed: () => _open(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: CoursesColors.wine600),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(color: CoursesColors.muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _rating() {
    if (course.ratingCount <= 0) {
      return _meta(Icons.star_outline_rounded, 'Sin resenas');
    }
    return _meta(
      Icons.star_rounded,
      '${course.rating.toStringAsFixed(1)} (${course.ratingCount})',
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog();

  @override
  Widget build(BuildContext context) {
    return const NexusEmptyState(
      icon: Icons.search_off_rounded,
      message: 'No encontramos cursos con esos filtros.',
    );
  }
}
