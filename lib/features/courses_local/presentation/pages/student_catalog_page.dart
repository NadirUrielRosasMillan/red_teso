import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import '../../data/local_course_store.dart';
import '../../models/careers.dart';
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

  int get _activeFilters =>
      [_career, _modality, _level, _price].where((v) => v.isNotEmpty).length;

  List<LocalCourse> _filtered(List<LocalCourse> all) {
    final q = _query.text.trim().toLowerCase();
    final result = all.where((c) {
      if (!c.published) return false;
      if (q.isNotEmpty) {
        final text = '${c.title} ${c.description} ${c.summary} ${c.instructor} '
                '${c.category} ${c.career}'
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
          final store = LocalCourseStore.instance;
          final all = store.courses;
          final published = all.where((c) => c.published).toList();
          final courses = _filtered(all);
          final categories = published.map((c) => c.category).toSet().toList()
            ..sort();
          final width = MediaQuery.sizeOf(context).width;
          final desktop = width >= 1100;
          final pad = width >= 640 ? 24.0 : 14.0;

          final content = <Widget>[
            if (store.loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(),
              ),
            if (store.error != null) CourseErrorBanner(message: store.error!),
            _hero(published, compact: width < 640),
            const SizedBox(height: 18),
            _careerStrip(published),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _categoryChip('Todas las areas', ''),
                        for (final c in categories) _categoryChip(c, c),
                      ],
                    ),
                  ),
                ),
                if (!desktop) ...[
                  const SizedBox(width: 8),
                  _filterButton(all),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _resultsBar(courses.length),
            const SizedBox(height: 12),
            if (courses.isEmpty)
              _EmptyCatalog(onClear: _hasAnyFilter ? _clearAll : null)
            else
              _grid(courses),
          ];

          return Scaffold(
            appBar: _appBar(context, compact: width < 640),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1480),
                child: desktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 288,
                            child: _Sidebar(
                              padding: EdgeInsets.fromLTRB(pad, 8, 0, 32),
                              children: _sidebarFilters(published),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: EdgeInsets.fromLTRB(24, 8, pad, 48),
                              children: content,
                            ),
                          ),
                        ],
                      )
                    : ListView(
                        padding: EdgeInsets.fromLTRB(pad, 4, pad, 40),
                        children: content,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  bool get _hasAnyFilter =>
      _activeFilters > 0 || _category.isNotEmpty || _query.text.isNotEmpty;

  void _clearAll() {
    _query.clear();
    _clearFilters();
  }

  // ------------------------------------------------------------ barra

  PreferredSizeWidget _appBar(BuildContext context, {required bool compact}) {
    final store = LocalCourseStore.instance;
    return AppBar(
      toolbarHeight: compact ? 54 : 62,
      titleSpacing: compact ? 12 : 20,
      title: Row(
        children: [
          const _BrandMark(size: 30),
          const SizedBox(width: 10),
          const Flexible(
            child: Text(
              'Nexus Aprende',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 14),
            Container(width: 1, height: 22, color: CoursesColors.line),
            const SizedBox(width: 14),
            Image.asset(kAprendeLogoTesoem, height: 22, cacheHeight: 66),
          ],
        ],
      ),
      actions: [
        const NotificationBell(),
        IconButton(
          tooltip: 'Verificar certificado',
          icon: const Icon(Icons.verified_outlined),
          onPressed: () => Navigator.push(
            context,
            NexusPageRoute(builder: (_) => const CertificateVerifyPage()),
          ),
        ),
        if (store.isTeacher)
          IconButton(
            tooltip: 'Panel del profesor',
            icon: const Icon(Icons.school_outlined),
            onPressed: () => Navigator.push(
              context,
              NexusPageRoute(builder: (_) => const TeacherCoursesPage()),
            ),
          ),
        const SizedBox(width: 4),
      ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: CoursesColors.line),
      ),
    );
  }

  // ------------------------------------------------------------- hero

  Widget _hero(List<LocalCourse> published, {required bool compact}) {
    final store = LocalCourseStore.instance;
    final mine = published.where(store.isEnrolled).length;
    final certs = published.where((c) => c.certificate).length;

    final search = TextField(
      controller: _query,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 15),
      decoration: InputDecoration(
        isDense: true,
        hintText: compact
            ? 'Buscar cursos, temas o docentes'
            : 'Buscar por curso, tema, carrera o docente',
        prefixIcon:
            const Icon(Icons.search_rounded, color: CoursesColors.wine700),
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
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: CoursesColors.wine300, width: 2),
        ),
      ),
    );

    final stats = Text.rich(
      TextSpan(
        style: const TextStyle(color: CoursesColors.wine100, fontSize: 12.5),
        children: [
          _statSpan(published.length, 'cursos'),
          const TextSpan(text: '   ·   '),
          _statSpan(mine, 'inscritos'),
          const TextSpan(text: '   ·   '),
          _statSpan(certs, 'con certificado'),
        ],
      ),
    );

    return NexusReveal(
      child: NexusHeroHeader(
        radius: compact ? 22 : 26,
        padding: compact
            ? const EdgeInsets.fromLTRB(16, 16, 16, 16)
            : const EdgeInsets.fromLTRB(26, 22, 22, 22),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Ilustracion del TESOEM asomando por la derecha (solo en
            // pantallas medianas y grandes, para no robar espacio).
            if (!compact)
              Positioned(
                right: -22,
                top: -22,
                bottom: -22,
                child: _HeroCollage(),
              ),
            Padding(
              padding: EdgeInsets.only(right: compact ? 0 : 250),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NexusShineText(
                    'Aprende sin limites',
                    style: TextStyle(
                      color: CoursesColors.white,
                      fontSize: compact ? 22 : 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cursos con constancia TESOEM para todas las carreras.',
                    style: TextStyle(
                      color: CoursesColors.wine100,
                      fontSize: compact ? 13 : 14.5,
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 16),
                  search,
                  const SizedBox(height: 12),
                  stats,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextSpan _statSpan(int value, String label) => TextSpan(children: [
        TextSpan(
          text: '$value ',
          style: const TextStyle(
            color: CoursesColors.white,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        TextSpan(text: label),
      ]);

  // ---------------------------------------------------- carreras

  Map<String, int> _careerCounts(List<LocalCourse> published) => {
        for (final c in kTesoemCareers)
          c.name: published.where((x) => x.targetsCareer(c.name)).length,
      };

  Widget _careerStrip(List<LocalCourse> published) {
    final counts = _careerCounts(published);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Explora por carrera',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: CoursesColors.ink,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: kTesoemCareers.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final c = kTesoemCareers[i];
              return NexusReveal(
                index: i,
                offset: const Offset(24, 0),
                child: _CareerTile(
                  career: c,
                  count: counts[c.name] ?? 0,
                  selected: _career == c.name,
                  onTap: () => setState(
                    () => _career = _career == c.name ? '' : c.name,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------- lateral (PC)

  List<Widget> _sidebarFilters(List<LocalCourse> published) {
    final counts = _careerCounts(published);
    Widget title(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(
            t.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: CoursesColors.muted,
            ),
          ),
        );

    return [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Filtros',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: CoursesColors.ink,
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: _hasAnyFilter ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: TextButton(
              onPressed: _hasAnyFilter ? _clearAll : null,
              child: const Text('Limpiar'),
            ),
          ),
        ],
      ),
      title('Carrera'),
      for (final c in kTesoemCareers)
        _SidebarCareerRow(
          career: c,
          count: counts[c.name] ?? 0,
          selected: _career == c.name,
          onTap: () =>
              setState(() => _career = _career == c.name ? '' : c.name),
        ),
      title('Tipo de curso'),
      _sideChips(_kModalityLabels, _modality, (v) => _modality = v),
      title('Nivel'),
      _sideChips({for (final l in _kLevels) l: l}, _level, (v) => _level = v),
      title('Precio'),
      _sideChips(_kPriceLabels, _price, (v) => _price = v),
      const SizedBox(height: 22),
      const _InstitutionCard(),
    ];
  }

  Widget _sideChips(
    Map<String, String> options,
    String selected,
    void Function(String) assign,
  ) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in options.entries)
          _FilterPill(
            label: e.value,
            selected: selected == e.key,
            onTap: () => setState(
              () => assign(selected == e.key ? '' : e.key),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------- resultados

  Widget _resultsBar(int count) {
    final chips = <Widget>[
      if (_career.isNotEmpty)
        _activeChip(
            careerByName(_career)?.short ?? _career, () => _career = ''),
      if (_category.isNotEmpty) _activeChip(_category, () => _category = ''),
      if (_modality.isNotEmpty)
        _activeChip(
            _kModalityLabels[_modality] ?? _modality, () => _modality = ''),
      if (_level.isNotEmpty) _activeChip(_level, () => _level = ''),
      if (_price.isNotEmpty)
        _activeChip(_kPriceLabels[_price] ?? _price, () => _price = ''),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
                  .animate(a),
              child: child,
            ),
          ),
          child: Text(
            '$count ${count == 1 ? 'curso' : 'cursos'}',
            key: ValueKey(count),
            style: const TextStyle(
              color: CoursesColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        ...chips,
        PopupMenuButton<String>(
          tooltip: 'Ordenar',
          initialValue: _order,
          onSelected: (v) => setState(() => _order = v),
          itemBuilder: (_) => [
            for (final e in _kOrderLabels.entries)
              PopupMenuItem(value: e.key, child: Text(e.value)),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.swap_vert_rounded,
                    size: 18, color: CoursesColors.wine700),
                const SizedBox(width: 4),
                Text(
                  _kOrderLabels[_order] ?? 'Ordenar',
                  style: const TextStyle(
                    color: CoursesColors.wine700,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _activeChip(String label, VoidCallback clear) {
    return InputChip(
      label: Text(label),
      labelStyle: const TextStyle(
        color: CoursesColors.wine900,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      backgroundColor: CoursesColors.wine50,
      side: const BorderSide(color: CoursesColors.wine200),
      deleteIconColor: CoursesColors.wine700,
      visualDensity: VisualDensity.compact,
      onDeleted: () => setState(clear),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
      final cols = box.maxWidth >= 1180
          ? 4
          : box.maxWidth >= 860
              ? 3
              : box.maxWidth >= 560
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
                      text:
                          course.isLive ? 'En linea con clases' : 'Por modulos',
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
  const _EmptyCatalog({this.onClear});

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return NexusEmptyState(
      icon: Icons.search_off_rounded,
      message: 'No encontramos cursos con esos filtros.',
      action: onClear == null
          ? null
          : OutlinedButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Quitar filtros'),
            ),
    );
  }
}

// =================================================================
// Piezas visuales del catalogo
// =================================================================

/// Monograma compacto de Nexus Aprende para la barra superior.
class _BrandMark extends StatelessWidget {
  const _BrandMark({this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: CoursesColors.heroGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: CoursesColors.wine700.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        'N',
        style: TextStyle(
          color: CoursesColors.white,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.55,
          height: 1,
        ),
      ),
    );
  }
}

/// Collage de ilustraciones de carreras que asoma a la derecha del hero.
class _HeroCollage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final picks = [kTesoemCareers[5], kTesoemCareers[0], kTesoemCareers[2]];
    Widget card(TesoemCareer c, double angle, double size) => Transform.rotate(
          angle: angle,
          child: Container(
            width: size,
            height: size * 1.05,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: CoursesColors.white.withValues(alpha: 0.7),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.asset(
                c.asset,
                fit: BoxFit.cover,
                cacheWidth: 320,
              ),
            ),
          ),
        );
    return IgnorePointer(
      child: SizedBox(
        width: 290,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              right: 150,
              top: 46,
              child: NexusReveal(
                delay: const Duration(milliseconds: 350),
                offset: const Offset(30, 0),
                child: card(picks[1], -0.12, 108),
              ),
            ),
            Positioned(
              right: 18,
              top: 16,
              child: NexusReveal(
                delay: const Duration(milliseconds: 250),
                offset: const Offset(30, 0),
                child: card(picks[0], 0.08, 136),
              ),
            ),
            Positioned(
              right: 90,
              bottom: 8,
              child: NexusReveal(
                delay: const Duration(milliseconds: 450),
                offset: const Offset(30, 0),
                child: card(picks[2], -0.04, 96),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta ilustrada de carrera para el carrusel "Explora por carrera".
class _CareerTile extends StatelessWidget {
  const _CareerTile({
    required this.career,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final TesoemCareer career;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${career.name}, $count cursos',
      child: NexusPressable(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: NexusCurves.out,
            width: 124,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? CoursesColors.wine600 : CoursesColors.line,
                width: selected ? 2.5 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: CoursesColors.wine700.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                        spreadRadius: -4,
                      ),
                    ]
                  : CoursesColors.depth(0.1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(selected ? 17.5 : 19),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    career.asset,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.4),
                    cacheWidth: 260,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.35, 1],
                        colors: [
                          Colors.transparent,
                          CoursesColors.wine900.withValues(alpha: 0.92),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          career.short,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: CoursesColors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          '$count ${count == 1 ? 'curso' : 'cursos'}',
                          style: const TextStyle(
                            color: CoursesColors.wine100,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 300),
                      curve: NexusCurves.spring,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: CoursesColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_rounded,
                            size: 14, color: CoursesColors.wine700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Columna lateral de filtros en PC: tarjeta blanca que se desplaza por
/// separado del catalogo.
class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.children, required this.padding});

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CoursesColors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: CoursesColors.line),
          boxShadow: CoursesColors.depth(0.12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
            children: children,
          ),
        ),
      ),
    );
  }
}

class _SidebarCareerRow extends StatelessWidget {
  const _SidebarCareerRow({
    required this.career,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final TesoemCareer career;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: NexusCurves.out,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? CoursesColors.wine50 : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          selected ? CoursesColors.wine600 : CoursesColors.line,
                      width: 2,
                    ),
                    image: DecorationImage(
                      image: ResizeImage(AssetImage(career.asset), width: 96),
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.6),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    career.short,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected
                          ? CoursesColors.wine900
                          : CoursesColors.gray700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: selected
                        ? CoursesColors.wine700
                        : CoursesColors.gray100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color:
                          selected ? CoursesColors.white : CoursesColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NexusPressable(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: NexusCurves.out,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? CoursesColors.wine700 : CoursesColors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: selected ? CoursesColors.wine700 : CoursesColors.line,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? CoursesColors.white : CoursesColors.gray700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta institucional al pie de la columna de filtros.
class _InstitutionCard extends StatelessWidget {
  const _InstitutionCard();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: NexusAurora(
        showGrid: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: CoursesColors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Image.asset(kAprendeLogoTesoem,
                    height: 22, cacheHeight: 66),
              ),
              const SizedBox(height: 12),
              Image.asset(kAprendeLogoTecnm, height: 30, cacheHeight: 90),
              const SizedBox(height: 12),
              const Text(
                'Constancias con validez del Tecnologico de Estudios '
                'Superiores del Oriente del Estado de Mexico.',
                style: TextStyle(
                  color: CoursesColors.wine100,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
