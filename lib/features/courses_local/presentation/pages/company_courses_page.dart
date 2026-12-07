import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';
import 'package:red_teso/features/courses/domain/models/course_model.dart'
    as legacy;
import 'package:red_teso/features/courses/presentation/pages/course_catalog_page.dart'
    as legacy_catalog;
import 'package:red_teso/features/courses/presentation/widgets/course_quote_modal.dart'
    as legacy_quote;

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';
import 'certificate_verify_page.dart';
import 'course_detail_page.dart';

/// Catalogo de cursos para empresas: mismo diseno que el del alumno, con
/// rejilla adaptable, filtros y las acciones de empresa (ver contenido y
/// solicitar cotizacion). Las solicitudes se guardan en course_requests,
/// igual que antes, y se pueden consultar en la pestana "Mis solicitudes".
class CompanyCoursesPage extends StatefulWidget {
  const CompanyCoursesPage({super.key});

  @override
  State<CompanyCoursesPage> createState() => _CompanyCoursesPageState();
}

class _CompanyCoursesPageState extends State<CompanyCoursesPage> {
  final TextEditingController _query = TextEditingController();
  String _category = '';
  String _level = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<LocalCourse> _filtered(List<LocalCourse> all) {
    final q = _query.text.trim().toLowerCase();
    return all.where((c) {
      if (!c.published) return false;
      if (_category.isNotEmpty && c.category != _category) return false;
      if (_level.isNotEmpty && c.level != _level) return false;
      if (q.isEmpty) return true;
      final text =
          '${c.title} ${c.description} ${c.summary} ${c.instructor} ${c.category}'
              .toLowerCase();
      return text.contains(q);
    }).toList();
  }

  legacy.CourseModel _toLegacy(LocalCourse c) => legacy.CourseModel(
        id: c.id,
        title: c.title,
        category: c.category,
        description: c.summary.isNotEmpty ? c.summary : c.description,
        duration: c.duration,
        price: c.price > 0
            ? '\$${c.price.toStringAsFixed(0)} ${c.currency} por persona'
            : 'Por cotizar',
        level: c.level,
        bannerUrl: c.coverUrl,
        rating: c.rating > 0 ? c.rating : 5.0,
        featuredStudents: const [],
        clips: const [],
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: DefaultTabController(
        length: 2,
        child: AnimatedBuilder(
          animation: LocalCourseStore.instance,
          builder: (context, _) {
            final store = LocalCourseStore.instance;
            final all = store.courses.where((c) => c.published).toList();
            final categories = all.map((c) => c.category).toSet().toList()
              ..sort();
            final levels = all.map((c) => c.level).toSet().toList();
            final courses = _filtered(all);
            return Scaffold(
              appBar: AppBar(
                title: const Text('Capacitacion para empresas'),
                actions: [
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
                  IconButton(
                    tooltip: 'Catalogo clasico (clips y asistente)',
                    icon: const Icon(Icons.video_library_outlined),
                    onPressed: () => Navigator.push(
                      context,
                      NexusPageRoute(
                        builder: (_) => const legacy_catalog.CourseCatalogPage(),
                      ),
                    ),
                  ),
                ],
                bottom: const TabBar(
                  tabs: [
                    Tab(text: 'Catalogo'),
                    Tab(text: 'Mis solicitudes'),
                  ],
                ),
              ),
              body: TabBarView(
                children: [
                  _catalog(store, courses, categories, levels),
                  _requests(store),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------ catalogo
  Widget _catalog(
    LocalCourseStore store,
    List<LocalCourse> courses,
    List<String> categories,
    List<String> levels,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final pad = width >= 700 ? 24.0 : 16.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, 16, pad, 40),
          children: [
            if (store.loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(),
              ),
            if (store.error != null) CourseErrorBanner(message: store.error!),
            _hero(),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('Todas las categorias', _category.isEmpty,
                      () => setState(() => _category = '')),
                  for (final c in categories)
                    _chip(c, _category == c, () => setState(() => _category = c)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('Todos los niveles', _level.isEmpty,
                      () => setState(() => _level = '')),
                  for (final l in levels)
                    _chip(l, _level == l, () => setState(() => _level = l)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${courses.length} ${courses.length == 1 ? 'curso disponible' : 'cursos disponibles'}',
              style: const TextStyle(
                color: CoursesColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (courses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Column(
                  children: [
                    Icon(Icons.search_off,
                        size: 48, color: CoursesColors.gray400),
                    SizedBox(height: 10),
                    Text(
                      'No hay cursos con esos filtros.',
                      style: TextStyle(color: CoursesColors.muted),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(builder: (context, box) {
                const gap = 16.0;
                final cols = box.maxWidth >= 1000
                    ? 3
                    : (box.maxWidth >= 640 ? 2 : 1);
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < courses.length; i++)
                      SizedBox(
                        width: w,
                        child: NexusReveal(
                          key: ValueKey('e-${courses[i].id}'),
                          index: i,
                          child: NexusTiltCard(child: _card(courses[i])),
                        ),
                      ),
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: CoursesColors.wine200,
          onSelected: (_) => onTap(),
        ),
      );

  Widget _hero() {
    return NexusReveal(
      child: NexusHeroHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NexusShineText(
            'Capacita a tu equipo con TESOEM',
            style: TextStyle(
              color: CoursesColors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Revisa el contenido de cada curso y solicita una cotizacion para tus empleados.',
            style: TextStyle(color: CoursesColors.wine100),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar curso, tema o docente',
              prefixIcon: const Icon(Icons.search_rounded,
                  color: CoursesColors.wine700),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _query.clear();
                        setState(() {});
                      },
                    ),
              filled: true,
              fillColor: CoursesColors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _card(LocalCourse c) {
    final priceText = c.price > 0
        ? '\$${c.price.toStringAsFixed(0)} ${c.currency} por persona'
        : 'Por cotizar';
    return CoursePanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: CourseCover(course: c),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    CoursePill(text: c.category),
                    CoursePill(
                      text: c.level,
                      background: CoursesColors.gray100,
                      foreground: CoursesColors.gray700,
                    ),
                    if (c.certificate) const CertificateBadge(),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  c.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  c.summary.isNotEmpty ? c.summary : c.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: CoursesColors.gray700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _meta(Icons.schedule, c.duration),
                    _meta(Icons.view_module_outlined,
                        '${c.modules.length} modulos'),
                    _meta(Icons.menu_book_outlined,
                        '${c.lessonCount} lecciones'),
                    if (c.instructor.isNotEmpty)
                      _meta(Icons.person_outline, c.instructor),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  priceText,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.wine700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.push(
                          context,
                          NexusPageRoute(
                            builder: (_) => CoursePreviewPage(course: c),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 46),
                          foregroundColor: CoursesColors.wine800,
                          side: const BorderSide(color: CoursesColors.wine300),
                        ),
                        child: const Text('Ver contenido'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CoursePrimaryButton(
                        label: 'Cotizar',
                        icon: Icons.request_quote_outlined,
                        expand: true,
                        onPressed: () => legacy_quote.CourseQuoteModal.show(
                          context,
                          course: _toLegacy(c),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: CoursesColors.muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ),
        ],
      );

  // ----------------------------------------------------------- solicitudes
  Widget _requests(LocalCourseStore store) {
    final uid = store.uid;
    if (uid == null) {
      return const Center(
        child: Text(
          'Inicia sesion para ver tus solicitudes.',
          style: TextStyle(color: CoursesColors.muted),
        ),
      );
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('course_requests')
          .where('companyId', isEqualTo: uid)
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CourseErrorBanner(
                message:
                    'No se pudieron leer tus solicitudes. Revisa las reglas de course_requests (docs/firebase_rules_aprende.md).',
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs.toList()
          ..sort((a, b) {
            final x = a.data()['createdAt'];
            final y = b.data()['createdAt'];
            final xm = x is Timestamp ? x.millisecondsSinceEpoch : 0;
            final ym = y is Timestamp ? y.millisecondsSinceEpoch : 0;
            return ym.compareTo(xm);
          });
        if (docs.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Aun no has solicitado cotizaciones. Elige un curso y toca "Cotizar".',
                textAlign: TextAlign.center,
                style: TextStyle(color: CoursesColors.muted),
              ),
            ),
          );
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final d in docs) _requestTile(d.data()),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _requestTile(Map<String, dynamic> m) {
    final status = (m['status'] ?? 'Pendiente').toString();
    final created = m['createdAt'];
    String date = '';
    if (created is Timestamp) {
      final d = created.toDate();
      date =
          '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    }
    final done = status.toLowerCase().startsWith('aprob') ||
        status.toLowerCase().startsWith('atend') ||
        status.toLowerCase().startsWith('cerr');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CoursePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (m['courseTitle'] ?? 'Curso').toString(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: CoursesColors.ink,
                    ),
                  ),
                ),
                CoursePill(
                  text: status,
                  background:
                      done ? CoursesColors.wine600 : CoursesColors.gray100,
                  foreground:
                      done ? CoursesColors.white : CoursesColors.gray700,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${m['employeeCount'] ?? '-'} empleados - ${m['modality'] ?? ''}',
              style: const TextStyle(color: CoursesColors.gray700),
            ),
            Text(
              'Inicio estimado: ${m['estimatedStartDate'] ?? '-'}${date.isEmpty ? '' : ' - solicitada el $date'}',
              style: const TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
