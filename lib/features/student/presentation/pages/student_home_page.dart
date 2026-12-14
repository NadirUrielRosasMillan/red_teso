
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';

import 'package:red_teso/core/widgets/conectatec_logo.dart';
import 'package:red_teso/core/widgets/notification_bell.dart';
import 'package:red_teso/features/student/presentation/pages/vacancy_detail_page.dart';
import 'package:red_teso/features/student/presentation/widgets/ai_vacancy_assistant_modal.dart';
import 'package:red_teso/features/courses_local/presentation/widgets/nexus_motion.dart';
import 'package:red_teso/features/courses_local/presentation/widgets/nexus_splash.dart';

class StudentHomePage extends StatefulWidget {
  const StudentHomePage({super.key});

  @override
  State<StudentHomePage> createState() => _StudentHomePageState();
}

class _StudentHomePageState extends State<StudentHomePage> {
  final TextEditingController _searchController = TextEditingController();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String _selectedCategory = 'Todos';
  final Set<String> _savedVacancyIds = <String>{};
  bool _showSavedVacancies = false;

  static const Color _primaryBlue = Color(0xFF691C32); // _nexusGreen
  static const Color _cyan = Color(0xFF9F2241); // _nexusGreenSecondary
  static const Color _mint = Color(0xFFDDC9A3); // _nexusGreenLight
  static const Color _text = Color(0xFF141214);
  static const Color _muted = Color(0xFF6E6A6C); // _nexusTextMuted
  static const Color _border = Color(0xFFE6E3E4);

  final List<String> _categories = const [
    'Todos',
    'Servicio Social',
    'Residencias',
    'Empleo Egresados',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final displayName = (user?.displayName ?? '').trim().split(' ').first;

    return NexusIntroSplash(
      experience: 'TALENTO',
      greeting: displayName.isEmpty
          ? 'Conecta con tu siguiente oportunidad'
          : 'Hola, $displayName',
      child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        title: Row(
          children: [
            const ConectaTecLogo(
              size: 32,
              showBadgeBackground: true,
            ),
            const SizedBox(width: 11),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ConectaTEC',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: _primaryBlue,
                    height: 1.1,
                  ),
                ),
                Text(
                  'BOLSA DE TRABAJO TESOEM',
                  style: GoogleFonts.inter(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.7,
                    color: _cyan,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: const [
          ThemeToggleButton(),
          NotificationBell(color: _primaryBlue),
          SizedBox(width: 15),
        ],
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 90),
        child: Tooltip(
          message: 'Abre el asistente de IA para explorar oportunidades',
          child: FloatingActionButton.extended(
            heroTag: 'student_ai_assistant',
            onPressed: () => AiVacancyAssistantModal.show(context),
            backgroundColor: _primaryBlue,
            foregroundColor: Colors.white,
            elevation: 4,
            icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
            label: Text(
              'Asistente IA',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ).animate().scale(
            delay: 200.ms,
            duration: 400.ms,
            curve: Curves.easeOutBack,
          ),

      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _AmbientPainter(isDark: Theme.of(context).brightness == Brightness.dark),
            ),
          ),
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 850;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      children: [
                        NexusReveal(
                          index: 0,
                          child: _buildStudentHeader(user?.uid, wide),
                        ),

                        NexusReveal(
                          index: 1,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              wide ? 28 : 18,
                              17,
                              wide ? 28 : 18,
                              10,
                            ),
                            child: _buildSearch(),
                          ),
                        ),

                        NexusReveal(
                          index: 2,
                          offset: const Offset(18, 0),
                          child: SizedBox(
                            height: 43,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.symmetric(
                                horizontal: wide ? 28 : 18,
                              ),
                              children: _categories
                                  .map(_buildCategoryChip)
                                  .toList(),
                            ),
                          ),
                        ),

                        NexusReveal(
                          index: 3,
                          child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            wide ? 28 : 20,
                            17,
                            wide ? 28 : 20,
                            10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 5,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _primaryBlue,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Oportunidades para ti',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _text,
                                        fontSize: wide ? 25 : 22,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'El siguiente paso de tu carrera comienza aquí.',
                                      style: GoogleFonts.inter(
                                        color: _muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilterChip(
                                tooltip: 'Mostrar vacantes guardadas',
                                selected: _showSavedVacancies,
                                showCheckmark: false,
                                selectedColor: _mint,
                                backgroundColor: const Color(0xFFF6F4F5),
                                side: BorderSide(
                                  color: _showSavedVacancies
                                      ? _primaryBlue
                                      : _border,
                                ),
                                avatar: Icon(
                                  _showSavedVacancies
                                      ? Icons.bookmark_rounded
                                      : Icons.bookmark_border_rounded,
                                  size: 17,
                                  color: _primaryBlue,
                                ),
                                label: Text(
                                  'Guardadas ${_savedVacancyIds.length}',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _text,
                                  ),
                                ),
                                onSelected: (value) => setState(
                                  () => _showSavedVacancies = value,
                                ),
                              ),
                            ],
                          ),
                          ),
                        ),

                        Expanded(
                          child: StreamBuilder<QuerySnapshot>(
                            stream: _db.collection('vacancies').snapshots(),
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return _buildEmpty(
                                  icon: Icons.cloud_off_rounded,
                                  title: 'No pudimos cargar las vacantes',
                                  subtitle:
                                      'Comprueba tu conexión e inténtalo de nuevo.',
                                );
                              }

                              if (!snapshot.hasData) {
                                return _buildLoading(context);
                              }

                              final docs = snapshot.data!.docs.toList();

                              docs.sort((a, b) {
                                final aData =
                                    a.data() as Map<String, dynamic>;
                                final bData =
                                    b.data() as Map<String, dynamic>;

                                final aTime =
                                    aData['createdAt'] as Timestamp?;
                                final bTime =
                                    bData['createdAt'] as Timestamp?;

                                if (aTime == null && bTime == null) return 0;
                                if (aTime == null) return 1;
                                if (bTime == null) return -1;

                                return bTime.compareTo(aTime);
                              });

                              final search =
                                  _searchController.text.trim().toLowerCase();

                              final vacancies = docs.where((doc) {
                                final data =
                                    doc.data() as Map<String, dynamic>;

                                final type =
                                    (data['tipo'] ?? '').toString();
                                final title = (data['puesto'] ?? '')
                                    .toString()
                                    .toLowerCase();
                                final company = (data['empresa'] ?? '')
                                    .toString()
                                    .toLowerCase();

                                final matchesCategory =
                                    _selectedCategory == 'Todos' ||
                                        type == _selectedCategory;

                                final matchesSearch =
                                    title.contains(search) ||
                                        company.contains(search);

                                final matchesSaved = !_showSavedVacancies ||
                                    _savedVacancyIds.contains(doc.id);

                                return matchesCategory &&
                                    matchesSearch &&
                                    matchesSaved;
                              }).toList();

                              if (vacancies.isEmpty) {
                                return _buildEmpty(
                                  icon: Icons.travel_explore_rounded,
                                  title: _showSavedVacancies
                                      ? 'Aún no guardas vacantes'
                                      : 'No encontramos coincidencias',
                                  subtitle: _showSavedVacancies
                                      ? 'Toca el marcador en una vacante para guardarla aquí.'
                                      : 'Prueba otra búsqueda o cambia de categoría.',
                                  action: TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _searchController.clear();
                                        _selectedCategory = 'Todos';
                                        _showSavedVacancies = false;
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      color: _primaryBlue,
                                    ),
                                    label: Text(
                                      'Limpiar filtros',
                                      style: GoogleFonts.inter(
                                        color: _primaryBlue,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                );
                              }

                              return ListView.builder(
                                padding: EdgeInsets.fromLTRB(
                                  wide ? 28 : 18,
                                  0,
                                  wide ? 28 : 18,
                                  150,
                                ),
                                itemCount: vacancies.length,
                                itemBuilder: (context, index) {
                                  final data = vacancies[index].data()
                                      as Map<String, dynamic>;

                                  final vacancy = {
                                    ...data,
                                    'id': vacancies[index].id,
                                  };

                                  return NexusReveal(
                                    index: index + 3,
                                    child: NexusTiltCard(
                                      child: _buildVacancyCard(vacancy),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildStudentHeader(String? uid, bool wide) {
    if (uid == null) return _welcomeBanner('Estudiante');

    return StreamBuilder<DocumentSnapshot>(
      stream: _db.collection('users').doc(uid).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            !snapshot.hasData ||
            !snapshot.data!.exists) {
          return _welcomeBanner('Estudiante');
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final name = (data['name'] ?? 'Estudiante').toString().trim();
        final firstName =
            name.isEmpty ? 'Estudiante' : name.split(' ').first;

        return Container(
          margin: EdgeInsets.fromLTRB(
            wide ? 28 : 18,
            10,
            wide ? 28 : 18,
            0,
          ),
          padding: EdgeInsets.all(wide ? 21 : 17),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F4F5),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: _mint,
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _mint,
                  border: Border.all(color: _primaryBlue.withValues(alpha: 0.2), width: 1.2),
                ),
                child: Center(
                  child: Text(
                    firstName[0].toUpperCase(),
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.black,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¡Hola, $firstName!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        color: _text,
                        fontSize: wide ? 24 : 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Es un buen día para avanzar.',
                      style: GoogleFonts.inter(
                        color: _muted,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      'TU FUTURO PROFESIONAL EMPIEZA HOY',
                      style: GoogleFonts.inter(
                        color: _primaryBlue,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    if (data['gpa'] != null) ...[
                      const SizedBox(height: 7),
                      Text(
                        'Promedio académico: ${data['gpa']}',
                        style: GoogleFonts.inter(
                          color: _text,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.school_rounded,
                color: _primaryBlue,
                size: 30,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _welcomeBanner(String name) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F4F5),
        border: Border.all(color: _mint),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.waving_hand_rounded,
            color: _primaryBlue,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '¡Bienvenido, $name!',
              style: GoogleFonts.plusJakartaSans(
                color: _text,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.inter(
          color: _text,
          fontSize: 13,
        ),
        cursorColor: _primaryBlue,
        decoration: InputDecoration(
          hintText: 'Busca puestos, empresas...',
          hintStyle: GoogleFonts.inter(
            color: _muted,
            fontSize: 12,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: _primaryBlue,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: _muted,
                  ),
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: const BorderSide(
              color: _primaryBlue,
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String category) {
    final selected = _selectedCategory == category;

    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: FilterChip(
        showCheckmark: false,
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedCategory = category);
        },
        backgroundColor: Colors.white,
        selectedColor: _mint,
        side: BorderSide(
          color: selected ? _primaryBlue : _border,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 7,
        ),
        label: Text(
          category,
          style: GoogleFonts.inter(
            color: selected ? Colors.black : _text,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildVacancyCard(Map<String, dynamic> vacancy) {
    final id = (vacancy['id'] ?? '').toString();
    final isSaved = _savedVacancyIds.contains(id);
    final title = (vacancy['puesto'] ?? 'Vacante').toString();
    final company = (vacancy['empresa'] ?? 'Empresa').toString();
    final location =
        (vacancy['ubicacion'] ?? 'Ubicación por confirmar').toString();
    final type =
        (vacancy['tipo'] ?? 'Oportunidad profesional').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VacancyDetailPage(vacancy: vacancy),
              ),
            );
          },
          child: Ink(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 53,
                        height: 53,
                        decoration: BoxDecoration(
                          color: _mint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          _vacancyIcon(type),
                          color: Colors.black,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                color: _text,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              company,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: _muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isSaved
                            ? 'Quitar de guardadas'
                            : 'Guardar vacante',
                        onPressed: () => setState(() {
                          if (isSaved) {
                            _savedVacancyIds.remove(id);
                          } else {
                            _savedVacancyIds.add(id);
                          }
                        }),
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          transitionBuilder: (child, animation) =>
                              ScaleTransition(scale: animation, child: child),
                          child: Icon(
                            isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_add_outlined,
                            key: ValueKey(isSaved),
                            color: _primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildTag(Icons.work_outline_rounded, type, true),
                      _buildTag(
                        Icons.location_on_outlined,
                        location,
                        false,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: _border),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        color: _primaryBlue,
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Descubre esta oportunidad',
                          style: GoogleFonts.inter(
                            color: _muted,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _mint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Ver vacante →',
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _vacancyIcon(String type) {
    final value = type.toLowerCase();

    if (value.contains('social')) {
      return Icons.volunteer_activism_rounded;
    }
    if (value.contains('residencia')) {
      return Icons.school_rounded;
    }
    if (value.contains('empleo') || value.contains('egresado')) {
      return Icons.business_center_rounded;
    }

    return Icons.work_rounded;
  }

  Widget _buildTag(IconData icon, String label, bool highlighted) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: highlighted ? _mint.withValues(alpha: 0.45) : const Color(0xFFF6F4F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted ? _mint : _border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: highlighted ? Colors.black : _muted,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: highlighted ? Colors.black : _muted,
                fontSize: 10,
                fontWeight:
                    highlighted ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, constraints.maxHeight - 40),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F4F5),
                      shape: BoxShape.circle,
                      border: Border.all(color: _mint, width: 1.5),
                    ),
                    child: Icon(icon, color: _primaryBlue, size: 36),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: _text,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: _muted,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 10),
                    action,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoading(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      itemCount: 3,
      itemBuilder: (_, __) {
        return Shimmer.fromColors(
          baseColor: const Color(0xFFE6E3E4),
          highlightColor: Colors.white,
          child: Container(
            height: 135,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        );
      },
    );
  }
}

class _AmbientPainter extends CustomPainter {
  final bool isDark;

  const _AmbientPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter oldDelegate) => false;
}
