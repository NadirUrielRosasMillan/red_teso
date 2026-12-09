import 'package:flutter/material.dart';

import '../../data/local_course_store.dart';
import '../../data/nexus_prefs.dart';
import '../../models/careers.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_discovery_actions.dart';
import '../widgets/course_widgets.dart';
import '../widgets/nexus_chrome.dart';
import '../widgets/nexus_motion.dart';

const List<String> _kLevels = [kLevelBasic, 'Intermedio', 'Avanzado'];

const Map<String, String> _kModalityLabels = {
  'modulos': 'Por modulos',
  'en_linea': 'En linea con clases',
};

const Map<String, String> _kPriceLabels = {
  'gratis': 'Gratis',
  'pago': 'De pago',
  'hasta500': 'Hasta \$500',
  '500a1000': '\$500 a \$1,000',
  'mas1000': 'Mas de \$1,000',
};

const Map<String, String> _kOrderLabels = {
  'recientes': 'Mas recientes',
  'valorados': 'Mejor valorados',
  'solicitados': 'Mas solicitados',
  'precio_asc': 'Precio: menor a mayor',
  'precio_desc': 'Precio: mayor a menor',
};

/// Catalogo de cursos del estudiante (mobile first, adaptable a PC).
class StudentCoursesPage extends StatefulWidget {
  const StudentCoursesPage({super.key});

  @override
  State<StudentCoursesPage> createState() => _StudentCoursesPageState();
}

class _StudentCoursesPageState extends State<StudentCoursesPage> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _category = '';
  String _career = '';
  String _modality = '';
  String _level = '';
  String _price = '';
  String _order = 'recientes';
  bool _onlyFavorites = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _hasAnyFilter =>
      _career.isNotEmpty ||
      _category.isNotEmpty ||
      _modality.isNotEmpty ||
      _level.isNotEmpty ||
      _price.isNotEmpty ||
      _onlyFavorites ||
      _query.text.isNotEmpty ||
      _order != 'recientes';

  /// Firma de los filtros: al cambiar, la rejilla hace su transicion.
  String get _signature =>
      '$_career|$_category|$_modality|$_level|$_price|$_order|$_onlyFavorites';

  void _clearAll() {
    _query.clear();
    setState(() {
      _category = '';
      _career = '';
      _modality = '';
      _level = '';
      _price = '';
      _order = 'recientes';
      _onlyFavorites = false;
    });
  }

  bool _priceMatches(LocalCourse c) {
    switch (_price) {
      case 'gratis':
        return c.price == 0;
      case 'pago':
        return c.price > 0;
      case 'hasta500':
        return c.price <= 500;
      case '500a1000':
        return c.price >= 500 && c.price <= 1000;
      case 'mas1000':
        return c.price > 1000;
      default:
        return true;
    }
  }

  List<LocalCourse> _filtered(List<LocalCourse> all) {
    final q = _query.text.trim().toLowerCase();
    final prefs = NexusPrefs.instance;
    final result = all.where((c) {
      if (!c.published) return false;
      if (q.isNotEmpty) {
        final text = '${c.title} ${c.description} ${c.summary} '
                '${c.instructor} ${c.category} ${c.career}'
            .toLowerCase();
        if (!text.contains(q)) return false;
      }
      if (_onlyFavorites && !prefs.isFavorite(c.id)) return false;
      if (_category.isNotEmpty && c.category != _category) return false;
      if (_career.isNotEmpty && !c.targetsCareer(_career)) return false;
      if (_modality.isNotEmpty && c.modality != _modality) return false;
      if (_level.isNotEmpty && c.level != _level) return false;
      if (!_priceMatches(c)) return false;
      return true;
    }).toList();

    switch (_order) {
      case 'precio_asc':
        result.sort((a, b) => a.price.compareTo(b.price));
      case 'precio_desc':
        result.sort((a, b) => b.price.compareTo(a.price));
      case 'valorados':
        result.sort((a, b) => b.rating.compareTo(a.rating));
      case 'solicitados':
        result.sort((a, b) => b.enrolled.compareTo(a.enrolled));
      default:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return result;
  }

  // =============================================================== build

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: kNexusUi,
      builder: (context, _) {
        final store = LocalCourseStore.instance;
        final all = store.courses;
        final published = all.where((c) => c.published).toList();
        final courses = _filtered(all);
        final width = MediaQuery.sizeOf(context).width;
        final compact = width < 640;
        final desktop = width >= 1180;
        final pad = compact ? 14.0 : 24.0;
        final loadingFirst = store.loading && published.isEmpty;

        final content = <Widget>[
          if (store.error != null) CourseErrorBanner(message: store.error!),
          _hero(published, compact: compact),
          const SizedBox(height: 14),
          CourseDiscoveryActions(courses: published),
          SizedBox(height: compact ? 18 : 24),
          _CareerCarousel(
            published: published,
            selected: _career,
            onSelect: (name) =>
                setState(() => _career = _career == name ? '' : name),
          ),
          const SizedBox(height: 18),
          _filterBar(published),
          const SizedBox(height: 14),
          _resultsHeader(courses.length),
          const SizedBox(height: 14),
          if (loadingFirst)
            _skeletonGrid()
          else
            AnimatedSwitcher(
              duration: nexusReduceMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              switchInCurve: NexusCurves.out,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.03),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, if (current != null) current],
              ),
              child: KeyedSubtree(
                key: ValueKey(_signature),
                child: courses.isEmpty
                    ? _EmptyCatalog(onClear: _hasAnyFilter ? _clearAll : null)
                    : _grid(courses),
              ),
            ),
        ];

        return Theme(
          data: coursesTheme(),
          child: Scaffold(
            appBar: nexusTopBar(
              context,
              title: 'ConectaTEC Aprende',
              subtitle: 'Cursos y constancias TESOEM',
              actions: [
                const NotificationBell(),
                if (!compact)
                  NexusIconAction(
                    icon: Icons.verified_outlined,
                    tooltip: 'Verificar certificado',
                    onPressed: () => _push(const CertificateVerifyPage()),
                  ),
              ],
              menu: [
                NexusMenuEntry(
                  Icons.favorite_border_rounded,
                  'Mis favoritos',
                  () => setState(() => _onlyFavorites = true),
                ),
                NexusMenuEntry(
                  Icons.military_tech_outlined,
                  'Mis logros',
                  () => _push(const NexusAchievementsPage()),
                ),
                NexusMenuEntry(
                  Icons.verified_outlined,
                  'Verificar certificado',
                  () => _push(const CertificateVerifyPage()),
                ),
                if (store.isTeacher)
                  NexusMenuEntry(
                    Icons.school_outlined,
                    'Panel del profesor',
                    () => _push(const TeacherCoursesPage()),
                  ),
              ],
            ),
            body: Stack(
              children: [
                if (store.loading)
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1560),
                    child: desktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 300,
                                child: _sideRail(published, pad),
                              ),
                              Expanded(
                                child: ListView(
                                  padding: EdgeInsets.fromLTRB(24, 20, pad, 56),
                                  children: content,
                                ),
                              ),
                            ],
                          )
                        : ListView(
                            padding: EdgeInsets.fromLTRB(
                                pad, compact ? 12 : 18, pad, 40),
                            children: content,
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _push(Widget page) =>
      Navigator.push(context, NexusPageRoute(builder: (_) => page));

  // ============================================================ lateral

  Widget _sideRail(List<LocalCourse> published, double pad) {
    final store = LocalCourseStore.instance;
    final mine = published.where(store.isEnrolled).toList();
    final done = mine.where((c) => store.percentFor(c) >= 100).length;
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, 20, 0, 40),
      children: [
        NexusReveal(
          child: NexusProfileCard(stats: [
            (mine.length, 'inscritos'),
            (done, 'terminados'),
            (NexusPrefs.instance.favorites.length, 'favoritos'),
          ]),
        ),
        const SizedBox(height: 14),
        if (mine.isNotEmpty) ...[
          NexusReveal(index: 1, child: _continueCard(mine)),
          const SizedBox(height: 14),
        ],
        const NexusReveal(
          index: 2,
          child: NexusSideCard(child: NexusAchievementsPanel(medalSize: 48)),
        ),
        const SizedBox(height: 14),
        const NexusReveal(index: 3, child: NexusInstitutionCard()),
      ],
    );
  }

  Widget _continueCard(List<LocalCourse> mine) {
    final store = LocalCourseStore.instance;
    final list = [...mine]
      ..sort((a, b) => store.percentFor(b).compareTo(store.percentFor(a)));
    return NexusSideCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Continua donde te quedaste',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: CoursesColors.ink,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          for (final c in list.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () =>
                    _push(CoursePreviewPage(course: c, studentMode: true)),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: CourseCover(course: c),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: CoursesColors.ink,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          CourseProgressBar(value: store.percentFor(c) / 100),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =============================================================== hero

  Widget _hero(List<LocalCourse> published, {required bool compact}) {
    final store = LocalCourseStore.instance;
    final certs = published.where((c) => c.certificate).length;
    final free = published.where((c) => c.isFree).length;
    final titles =
        (published.map((c) => c.title).toList()..shuffle()).take(8).toList();
    final areas = published.map((c) => c.category).toSet().toList();

    final searchHint = TextStyle(
      color: CoursesColors.muted,
      fontSize: compact ? 14 : 15,
    );
    final search = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
            spreadRadius: -8,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          TextField(
            controller: _query,
            focusNode: _searchFocus,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: TextStyle(fontSize: 15, color: CoursesColors.ink),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon:
                  Icon(Icons.search_rounded, color: CoursesColors.wine700),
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
              contentPadding: EdgeInsets.symmetric(
                vertical: compact ? 14 : 17,
              ),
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
                borderSide:
                    const BorderSide(color: CoursesColors.brand300, width: 2),
              ),
            ),
          ),
          if (_query.text.isEmpty)
            Positioned(
              left: 48,
              right: 16,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _searchFocus.hasFocus ? 0.55 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: NexusTypingHint(words: titles, style: searchHint),
                ),
              ),
            ),
        ],
      ),
    );

    final message = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NexusReveal(
          delay: const Duration(milliseconds: 80),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: CoursesColors.onBrand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: CoursesColors.onBrand.withValues(alpha: 0.2),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 13, color: CoursesColors.brand200),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'TESOEM  ·  EDUCACION CONTINUA',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: CoursesColors.brand100,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 10 : 16),
        NexusReveal(
          delay: const Duration(milliseconds: 160),
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Aprende hoy.\n'),
              TextSpan(
                text: 'Destaca manana.',
                style: TextStyle(
                  foreground: Paint()
                    ..shader = const LinearGradient(
                      colors: [CoursesColors.brand200, CoursesColors.brand300],
                    ).createShader(const Rect.fromLTWH(0, 0, 320, 40)),
                ),
              ),
            ]),
            style: TextStyle(
              color: CoursesColors.onBrand,
              fontSize: compact ? 27 : 42,
              fontWeight: FontWeight.w900,
              letterSpacing: compact ? -0.8 : -1.4,
              height: 1.05,
            ),
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        NexusReveal(
          delay: const Duration(milliseconds: 240),
          child: Text(
            'Cursos con constancia oficial para todas las carreras: '
            'tecnologia, industria, negocios, cocina y mas.',
            style: TextStyle(
              color: CoursesColors.brand100,
              fontSize: compact ? 13.5 : 16,
              height: 1.4,
            ),
          ),
        ),
        SizedBox(height: compact ? 14 : 22),
        NexusReveal(delay: const Duration(milliseconds: 320), child: search),
        SizedBox(height: compact ? 12 : 16),
        NexusReveal(
          delay: const Duration(milliseconds: 400),
          child: Wrap(
            spacing: compact ? 14 : 22,
            runSpacing: 6,
            children: [
              _heroStat(published.length, 'cursos'),
              _heroStat(certs, 'con certificado'),
              _heroStat(free, 'gratis'),
              _heroStat(published.where(store.isEnrolled).length, 'tuyos'),
            ],
          ),
        ),
      ],
    );

    return NexusReveal(
      child: NexusHeroHeader(
        radius: compact ? 22 : 30,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(18, 18, 18, 14)
                  : const EdgeInsets.fromLTRB(36, 34, 28, 22),
              child: LayoutBuilder(builder: (context, box) {
                final showArt = box.maxWidth >= 760;
                if (!showArt) return message;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 11, child: message),
                    const SizedBox(width: 24),
                    const Expanded(flex: 8, child: _HeroArt()),
                  ],
                );
              }),
            ),
            if (areas.isNotEmpty) _AreaMarquee(areas: areas, compact: compact),
          ],
        ),
      ),
    );
  }

  Widget _heroStat(int value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        NexusCountUp(
          value: value,
          style: const TextStyle(
            color: CoursesColors.onBrand,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: CoursesColors.brand200, fontSize: 12.5),
        ),
      ],
    );
  }

  // ============================================================ filtros

  Widget _filterBar(List<LocalCourse> published) {
    final areas = published.map((c) => c.category).toSet().toList()..sort();
    final careerCounts = {
      for (final c in kTesoemCareers)
        c.name: published.where((x) => x.targetsCareer(c.name)).length,
    };
    final areaCounts = <String, int>{};
    for (final c in published) {
      areaCounts[c.category] = (areaCounts[c.category] ?? 0) + 1;
    }

    final pills = <Widget>[
      NexusDropdownPill(
        label: 'Carrera',
        icon: Icons.school_outlined,
        allLabel: 'Todas las carreras',
        options: {for (final c in kTesoemCareers) c.name: c.short},
        counts: careerCounts,
        value: _career,
        onChanged: (v) => setState(() => _career = v),
      ),
      NexusDropdownPill(
        label: 'Area',
        icon: Icons.category_outlined,
        allLabel: 'Todas las areas',
        options: {for (final a in areas) a: a},
        counts: areaCounts,
        value: _category,
        onChanged: (v) => setState(() => _category = v),
      ),
      NexusDropdownPill(
        label: 'Tipo',
        icon: Icons.view_module_outlined,
        allLabel: 'Todos los tipos',
        options: _kModalityLabels,
        value: _modality,
        onChanged: (v) => setState(() => _modality = v),
      ),
      NexusDropdownPill(
        label: 'Nivel',
        icon: Icons.signal_cellular_alt_rounded,
        allLabel: 'Todos los niveles',
        options: {for (final l in _kLevels) l: l},
        value: _level,
        onChanged: (v) => setState(() => _level = v),
      ),
      NexusDropdownPill(
        label: 'Precio',
        icon: Icons.sell_outlined,
        allLabel: 'Cualquier precio',
        options: _kPriceLabels,
        value: _price,
        onChanged: (v) => setState(() => _price = v),
      ),
      NexusDropdownPill(
        label: 'Ordenar',
        icon: Icons.swap_vert_rounded,
        options: _kOrderLabels,
        value: _order == 'recientes' ? '' : _order,
        allLabel: 'Mas recientes',
        onChanged: (v) => setState(() => _order = v.isEmpty ? 'recientes' : v),
      ),
      _FavoritesToggle(
        on: _onlyFavorites,
        count: NexusPrefs.instance.favorites.length,
        onTap: () => setState(() => _onlyFavorites = !_onlyFavorites),
      ),
    ];

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: pills.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => Center(child: pills[i]),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: NexusCurves.out,
          child: _hasAnyFilter
              ? Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: TextButton.icon(
                    onPressed: _clearAll,
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                    label: const Text('Limpiar filtros'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _resultsHeader(int count) {
    String? where;
    if (_career.isNotEmpty) where = careerByName(_career)?.short ?? _career;
    if (_onlyFavorites) where = 'tus favoritos';
    return Row(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.5), end: Offset.zero)
                  .animate(a),
              child: child,
            ),
          ),
          child: Text(
            '$count ${count == 1 ? 'curso' : 'cursos'}'
            '${where == null ? '' : ' en $where'}',
            key: ValueKey('$count-$where'),
            style: TextStyle(
              color: CoursesColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 17,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const Spacer(),
        Text(
          _kOrderLabels[_order] ?? '',
          style: TextStyle(color: CoursesColors.muted, fontSize: 12.5),
        ),
      ],
    );
  }

  // ============================================================= rejilla

  int _cols(double w) => w >= 1180
      ? 4
      : w >= 860
          ? 3
          : w >= 560
              ? 2
              : 1;

  Widget _grid(List<LocalCourse> courses) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 18.0;
      final cols = _cols(box.maxWidth);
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
                  maxTilt: 0.035,
                  child: CourseCatalogCard(course: courses[i]),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _skeletonGrid() {
    return LayoutBuilder(builder: (context, box) {
      const gap = 18.0;
      final cols = _cols(box.maxWidth);
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < cols * 2; i++)
            SizedBox(width: w, child: const NexusSkeletonCard()),
        ],
      );
    });
  }
}

// =================================================================
// Tarjeta de curso
// =================================================================

/// Tarjeta de curso: portada, favoritos, insignia de certificado,
/// instructor, datos clave, valoracion, progreso (si esta inscrito) y precio.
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
        side: BorderSide(color: CoursesColors.line),
      ),
      child: InkWell(
        onTap: () => _open(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 164,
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
                  Positioned(
                    right: 8,
                    top: 8,
                    child: _FavoriteButton(courseId: course.id),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: CoursePill(
                      text:
                          course.isLive ? 'En linea con clases' : 'Por modulos',
                      background: CoursesColors.inkFixed,
                      foreground: CoursesColors.onBrand,
                      icon: course.isLive
                          ? Icons.videocam_rounded
                          : Icons.view_module_rounded,
                    ),
                  ),
                  if (course.certificate)
                    const Positioned(
                      right: 12,
                      bottom: 12,
                      child: CertificateBadge(onDark: true),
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
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.25,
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
                      style: TextStyle(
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
                    style: TextStyle(color: CoursesColors.muted, height: 1.35),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _meta(Icons.schedule_outlined, course.duration),
                      _meta(
                        Icons.group_outlined,
                        '${course.enrolled} inscritos',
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
                          style: TextStyle(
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
          style: TextStyle(color: CoursesColors.muted, fontSize: 13),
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

/// Corazon para guardar el curso en favoritos, con latido al marcarlo.
class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({required this.courseId});

  final String courseId;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = NexusPrefs.instance;
    final on = prefs.isFavorite(widget.courseId);
    return Semantics(
      button: true,
      toggled: on,
      label: on ? 'Quitar de favoritos' : 'Agregar a favoritos',
      child: GestureDetector(
        onTap: () {
          prefs.toggleFavorite(widget.courseId);
          if (!on && !nexusReduceMotion(context)) _beat.forward(from: 0);
        },
        child: AnimatedBuilder(
          animation: _beat,
          builder: (context, child) {
            final t = _beat.value;
            final s = 1 + 0.35 * (t < 0.4 ? t / 0.4 : (1 - t) / 0.6);
            return Transform.scale(scale: s, child: child);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on
                  ? CoursesColors.onBrand
                  : CoursesColors.inkFixed.withValues(alpha: 0.35),
              border: Border.all(
                color: CoursesColors.onBrand.withValues(alpha: on ? 1 : 0.4),
              ),
            ),
            child: Icon(
              on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 20,
              color: on ? CoursesColors.brand600 : CoursesColors.onBrand,
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoritesToggle extends StatelessWidget {
  const _FavoritesToggle({
    required this.on,
    required this.count,
    required this.onTap,
  });

  final bool on;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NexusPressable(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: NexusCurves.out,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: on ? CoursesColors.wine100 : CoursesColors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: on ? CoursesColors.wine600 : CoursesColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 16,
                color: CoursesColors.wine600,
              ),
              const SizedBox(width: 6),
              Text(
                count == 0 ? 'Favoritos' : 'Favoritos ($count)',
                style: TextStyle(
                  color: on ? CoursesColors.wine900 : CoursesColors.gray700,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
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
              label: const Text('Limpiar filtros'),
            ),
    );
  }
}

// =================================================================
// Banner: ilustracion integrada y cinta de areas
// =================================================================

/// Ilustracion del banner hecha con piezas de la propia interfaz: una
/// tarjeta de curso, una medalla y un certificado que flotan suavemente.
class _HeroArt extends StatefulWidget {
  const _HeroArt();

  @override
  State<_HeroArt> createState() => _HeroArtState();
}

class _HeroArtState extends State<_HeroArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (nexusReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _float(double phase, double amp, Widget child) {
    return AnimatedBuilder(
      animation: _c,
      child: child,
      builder: (context, child) {
        final v = Curves.easeInOut.transform((_c.value + phase) % 1.0);
        return Transform.translate(
          offset: Offset(0, -amp * (v - 0.5) * 2),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: 300,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Halo de luz detras de las piezas.
              Positioned(
                left: w * 0.1,
                top: 20,
                child: Container(
                  width: w * 0.8,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      CoursesColors.brand300.withValues(alpha: 0.35),
                      CoursesColors.brand300.withValues(alpha: 0),
                    ]),
                  ),
                ),
              ),
              // Certificado.
              Positioned(
                right: 0,
                top: 6,
                width: w * 0.58,
                child: _float(
                  0.0,
                  6,
                  NexusReveal(
                    delay: const Duration(milliseconds: 300),
                    offset: const Offset(40, 0),
                    child: Transform.rotate(
                      angle: 0.06,
                      child: const NexusCertificateMini(
                        example: false,
                        studentName: 'Tu nombre aqui',
                        courseTitle: 'Cocina mexicana contemporanea',
                        folio: 'TESOEM-2026',
                      ),
                    ),
                  ),
                ),
              ),
              // Tarjeta de curso de vidrio.
              Positioned(
                left: 0,
                top: 96,
                width: w * 0.6,
                child: _float(
                  0.35,
                  8,
                  NexusReveal(
                    delay: const Duration(milliseconds: 420),
                    offset: const Offset(-30, 20),
                    child: Transform.rotate(
                      angle: -0.05,
                      child: const _GlassCourseCard(),
                    ),
                  ),
                ),
              ),
              // Medalla.
              Positioned(
                right: w * 0.12,
                bottom: 0,
                child: _float(
                  0.7,
                  10,
                  NexusReveal(
                    delay: const Duration(milliseconds: 540),
                    scale: 0.6,
                    child: Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFFFFF), CoursesColors.brand200],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.military_tech_rounded,
                        size: 40,
                        color: CoursesColors.brand700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _GlassCourseCard extends StatelessWidget {
  const _GlassCourseCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CoursesColors.onBrand.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CoursesColors.onBrand.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: CoursesColors.onBrand,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.restaurant_rounded,
                    size: 20, color: CoursesColors.brand700),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gastronomia',
                      style: TextStyle(
                        color: CoursesColors.brand100,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Reposteria profesional',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: CoursesColors.onBrand,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 6,
              color: CoursesColors.onBrand.withValues(alpha: 0.2),
              alignment: Alignment.centerLeft,
              child: const FractionallySizedBox(
                widthFactor: 0.72,
                child: ColoredBox(color: CoursesColors.onBrand),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '72% completado',
            style: TextStyle(color: CoursesColors.brand100, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

/// Cinta inferior del banner con las areas que se desplazan despacio.
class _AreaMarquee extends StatefulWidget {
  const _AreaMarquee({required this.areas, required this.compact});

  final List<String> areas;
  final bool compact;

  @override
  State<_AreaMarquee> createState() => _AreaMarqueeState();
}

class _AreaMarqueeState extends State<_AreaMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: 6 * widget.areas.length.clamp(4, 14)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (nexusReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in widget.areas) ...[
          const Icon(Icons.circle, size: 5, color: CoursesColors.brand300),
          const SizedBox(width: 10),
          Text(
            a,
            style: const TextStyle(
              color: CoursesColors.brand100,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 22),
        ],
      ],
    );
    return Container(
      height: widget.compact ? 36 : 42,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.14),
        border: Border(
          top: BorderSide(color: CoursesColors.onBrand.withValues(alpha: 0.1)),
        ),
      ),
      child: ClipRect(
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, 0.06, 0.94, 1],
          ).createShader(r),
          child: LayoutBuilder(builder: (context, box) {
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) => _MarqueeTrack(
                progress: _c.value,
                child: row,
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Repite el contenido dos veces y lo desplaza en bucle continuo.
class _MarqueeTrack extends StatelessWidget {
  const _MarqueeTrack({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      alignment: Alignment.centerLeft,
      maxWidth: double.infinity,
      child: _MeasuredLoop(progress: progress, child: child),
    );
  }
}

class _MeasuredLoop extends StatefulWidget {
  const _MeasuredLoop({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  State<_MeasuredLoop> createState() => _MeasuredLoopState();
}

class _MeasuredLoopState extends State<_MeasuredLoop> {
  final GlobalKey _key = GlobalKey();
  double _w = 0;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      final w = box?.size.width ?? 0;
      if (mounted && w != _w) setState(() => _w = w);
    });
    return Transform.translate(
      offset: Offset(-_w * widget.progress, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          KeyedSubtree(key: _key, child: widget.child),
          widget.child,
          widget.child,
        ],
      ),
    );
  }
}

// =================================================================
// Carrusel de carreras con flechas
// =================================================================

class _CareerCarousel extends StatefulWidget {
  const _CareerCarousel({
    required this.published,
    required this.selected,
    required this.onSelect,
  });

  final List<LocalCourse> published;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  State<_CareerCarousel> createState() => _CareerCarouselState();
}

class _CareerCarouselState extends State<_CareerCarousel> {
  final ScrollController _scroll = ScrollController();
  bool _canLeft = false;
  bool _canRight = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  void _update() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final l = p.pixels > 4;
    final r = p.pixels < p.maxScrollExtent - 4;
    if (l != _canLeft || r != _canRight) {
      setState(() {
        _canLeft = l;
        _canRight = r;
      });
    }
  }

  void _go(int dir) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final target = (p.pixels + dir * p.viewportDimension * 0.8)
        .clamp(0.0, p.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 650),
      curve: NexusCurves.inOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counts = {
      for (final c in kTesoemCareers)
        c.name: widget.published.where((x) => x.targetsCareer(c.name)).length,
    };
    final compact = MediaQuery.sizeOf(context).width < 640;
    final tileW = compact ? 118.0 : 140.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Explora por carrera',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.ink,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            _ArrowButton(
              icon: Icons.chevron_left_rounded,
              enabled: _canLeft,
              onTap: () => _go(-1),
            ),
            const SizedBox(width: 8),
            _ArrowButton(
              icon: Icons.chevron_right_rounded,
              enabled: _canRight,
              onTap: () => _go(1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: compact ? 142 : 168,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _update();
              return false;
            },
            child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              physics: const BouncingScrollPhysics(),
              itemCount: kTesoemCareers.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final c = kTesoemCareers[i];
                return NexusReveal(
                  index: i,
                  offset: const Offset(30, 0),
                  child: _CareerTile(
                    career: c,
                    width: tileW,
                    count: counts[c.name] ?? 0,
                    selected: widget.selected == c.name,
                    onTap: () => widget.onSelect(c.name),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: enabled ? 1 : 0.35,
      child: NexusPressable(
        scale: 0.88,
        child: Material(
          color: enabled ? CoursesColors.white : CoursesColors.gray100,
          shape: CircleBorder(side: BorderSide(color: CoursesColors.line)),
          elevation: enabled ? 2 : 0,
          shadowColor: Colors.black26,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, color: CoursesColors.wine700),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta ilustrada de carrera (la ilustracion solo se usa aqui, para
/// identificar la carrera; las portadas de los cursos no la usan).
class _CareerTile extends StatefulWidget {
  const _CareerTile({
    required this.career,
    required this.width,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final TesoemCareer career;
  final double width;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_CareerTile> createState() => _CareerTileState();
}

class _CareerTileState extends State<_CareerTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final lift = _hover || selected;
    return Semantics(
      button: true,
      selected: selected,
      label: '${widget.career.name}, ${widget.count} cursos',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: NexusPressable(
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 360),
              curve: NexusCurves.out,
              width: widget.width,
              transform: Matrix4.translationValues(0, lift ? -4 : 0, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? CoursesColors.wine600 : CoursesColors.line,
                  width: selected ? 2.5 : 1,
                ),
                boxShadow: lift
                    ? [
                        BoxShadow(
                          color: CoursesColors.brand700.withValues(alpha: 0.3),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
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
                    AnimatedScale(
                      scale: _hover ? 1.08 : 1,
                      duration: const Duration(milliseconds: 500),
                      curve: NexusCurves.out,
                      child: Image.asset(
                        widget.career.asset,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.4),
                        cacheWidth: 280,
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.3, 1],
                          colors: [
                            Colors.transparent,
                            CoursesColors.brand900.withValues(alpha: 0.94),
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
                            widget.career.short,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: CoursesColors.onBrand,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '${widget.count} ${widget.count == 1 ? 'curso' : 'cursos'}',
                            style: const TextStyle(
                              color: CoursesColors.brand100,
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
                            color: CoursesColors.onBrand,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded,
                              size: 14, color: CoursesColors.brand700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
