import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:red_teso/core/theme/app_theme.dart';
import 'package:red_teso/core/widgets/liquid_glass_ambient_background.dart';
import 'package:red_teso/core/widgets/notification_bell.dart';
import 'package:red_teso/features/company/presentation/pages/student_detail_view_page.dart';
import 'package:red_teso/features/company/presentation/widgets/ai_talent_assistant_modal.dart';
import 'package:red_teso/features/company/presentation/widgets/invite_student_modal.dart';
import 'package:red_teso/features/courses_local/presentation/widgets/nexus_motion.dart';

class CompanyHomePage extends StatefulWidget {
  const CompanyHomePage({super.key});

  @override
  State<CompanyHomePage> createState() => _CompanyHomePageState();
}

class _CompanyHomePageState extends State<CompanyHomePage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _studentsStream =
      _db.collection('users').where('type', isEqualTo: 'alumno').snapshots();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedModality = 'Todos';
  bool _requireHighGpa = false;
  bool _requireEnglish = false;
  bool _gridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _selectedModality = 'Todos';
      _requireHighGpa = false;
      _requireEnglish = false;
    });
  }

  void _applyTechFilter(String tech) {
    setState(() {
      if (_searchQuery.toLowerCase() == tech.toLowerCase()) {
        _searchQuery = '';
      } else {
        _searchQuery = tech;
      }
      _searchController.value = TextEditingValue(
        text: _searchQuery,
        selection: TextSelection.collapsed(offset: _searchQuery.length),
      );
    });
  }

  Widget _buildSearchAndFilters() {
    final isCompact = MediaQuery.sizeOf(context).width < 620;
    final canShowGrid = MediaQuery.sizeOf(context).width > 700;
    final technologies = [
      'Python',
      'Flutter',
      'AWS',
      'Java',
      'React',
      'Ciberseguridad',
      'SQL',
    ];
    final modalities = [
      'Todos',
      'Residencias',
      'Servicio Social',
      'Recién Egresado',
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Encuentra el talento para tu equipo',
                          style: GoogleFonts.outfit(
                            color: AppTheme.guinda,
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Explora perfiles por habilidades, experiencia y ubicación.',
                          style: GoogleFonts.inter(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canShowGrid)
                    IconButton(
                      tooltip: _gridView
                          ? 'Cambiar a vista de lista'
                          : 'Cambiar a cuadrícula',
                      onPressed: () => setState(() => _gridView = !_gridView),
                      style: IconButton.styleFrom(
                        foregroundColor: AppTheme.guinda,
                        backgroundColor: const Color(0xFFFCF6F7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE6E3E4)),
                        ),
                      ),
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Icon(
                          _gridView
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                          key: ValueKey(_gridView),
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: _resetFilters,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Limpiar'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.guinda,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Material(
                color: const Color(0xFFFCF6F7),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => AiTalentAssistantModal.show(
                    context,
                    students: _sampleStudents,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppTheme.dorado.withValues(alpha: .8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppTheme.guinda,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '¿No sabes por dónde empezar?',
                                style: GoogleFonts.outfit(
                                  color: AppTheme.textPrimaryLight,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Describe a quién buscas y la IA encontrará perfiles compatibles.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: AppTheme.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 10 : 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.dorado.withValues(
                              alpha: .48,
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                color: AppTheme.guinda,
                                size: 17,
                              ),
                              if (!isCompact) ...[
                                const SizedBox(width: 6),
                                Text(
                                  'Buscar con IA',
                                  style: GoogleFonts.inter(
                                    color: AppTheme.guinda,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                style: GoogleFonts.inter(
                  color: AppTheme.textPrimaryLight,
                  fontSize: 14,
                ),
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, carrera o habilidad',
                  hintStyle: GoogleFonts.inter(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppTheme.guinda,
                  ),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: Color(0xFFE6E3E4)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(color: Color(0xFFE6E3E4)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: const BorderSide(
                      color: AppTheme.guinda,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Habilidades',
                style: GoogleFonts.inter(
                  color: AppTheme.textPrimaryLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final technology in technologies)
                    ActionChip(
                      label: Text(technology),
                      backgroundColor:
                          _searchQuery.toLowerCase() == technology.toLowerCase()
                              ? AppTheme.dorado
                              : const Color(0xFFF6F4F5),
                      labelStyle: GoogleFonts.inter(
                        color: AppTheme.guinda,
                        fontSize: 11.5,
                        fontWeight:
                            _searchQuery.toLowerCase() == technology.toLowerCase()
                                ? FontWeight.bold
                                : FontWeight.w500,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: Color(0xFFE6E3E4)),
                      ),
                      onPressed: () => _applyTechFilter(technology),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9F9),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFECE8EA)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Filtrar:',
                      style: GoogleFonts.inter(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    for (final modality in modalities)
                      ChoiceChip(
                        label: Text(modality),
                        selected: _selectedModality == modality,
                        showCheckmark: false,
                        selectedColor: AppTheme.dorado,
                        backgroundColor: Colors.white,
                        labelStyle: GoogleFonts.inter(
                          color: AppTheme.guinda,
                          fontSize: 11.5,
                          fontWeight: _selectedModality == modality
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: _selectedModality == modality
                                ? AppTheme.guinda.withValues(alpha: .45)
                                : const Color(0xFFE6E3E4),
                          ),
                        ),
                        onSelected: (_) => setState(
                          () => _selectedModality = modality,
                        ),
                      ),
                    FilterChip(
                      label: const Text('GPA 9.0+'),
                      selected: _requireHighGpa,
                      showCheckmark: false,
                      selectedColor: AppTheme.dorado,
                      backgroundColor: Colors.white,
                      labelStyle: GoogleFonts.inter(
                        color: AppTheme.guinda,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: Color(0xFFE6E3E4)),
                      ),
                      onSelected: (value) =>
                          setState(() => _requireHighGpa = value),
                    ),
                    FilterChip(
                      label: const Text('Habla inglés'),
                      selected: _requireEnglish,
                      showCheckmark: false,
                      selectedColor: AppTheme.dorado,
                      backgroundColor: Colors.white,
                      labelStyle: GoogleFonts.inter(
                        color: AppTheme.guinda,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: Color(0xFFE6E3E4)),
                      ),
                      onSelected: (value) =>
                          setState(() => _requireEnglish = value),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final cardHorizontalPadding = viewportWidth > 1440
        ? (viewportWidth - 1360) / 2
        : (viewportWidth > 700 ? 24.0 : 16.0);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Buscador de Talento',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 20, color: AppTheme.textPrimaryLight),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.textPrimaryLight,
        elevation: 0,
        actions: const [
          NotificationBell(color: AppTheme.guinda),
          SizedBox(width: 8),
        ],
      ),

      body: LiquidGlassAmbientBackground(
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: NexusReveal(
                index: 0,
                child: _buildSearchAndFilters(),
              ),
            ),
            SliverToBoxAdapter(
              child: NexusReveal(
                index: 1,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
                      child: Text(
                        'Perfiles disponibles',
                        style: GoogleFonts.outfit(
                          color: AppTheme.textPrimaryLight,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // 4. LISTA DE TALENTOS EN TIEMPO REAL DESDE FIRESTORE
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _studentsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const SliverToBoxAdapter(
                  child: Center(child: Text('Error de conexión a la nube')),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
                );
              }

              final docs = snapshot.data?.docs ?? [];

              // Mapea los documentos de Firestore
              List<Map<String, dynamic>> studentsList = docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return {
                  'uid': doc.id,
                  'name': data['name'] ?? 'Alumno Registrado',
                  'email': data['email'] ?? '',
                  'gpa': (data['gpa'] ?? 8.5).toDouble(),
                  'modality': data['modality'] ?? 'Residencias',
                  'gender': data['gender'] ?? 'Femenino',
                  'speaksEnglish': data['speaksEnglish'] ?? false,
                  'career': data['career'] ?? 'Ing. en Sistemas Computacionales',
                  'skills': data['skills'] ?? ['Java', 'Python', 'React', 'Ciberseguridad', 'Flutter', 'AWS', 'SQL'],
                  'location': data['location'] ?? 'Chalco',
                };
              }).toList();

              // Si aún no hay alumnos en Firestore, incluye perfiles de demostración para pruebas
              if (studentsList.isEmpty) {
                studentsList = _sampleStudents;
              }

              // Aplicación de Filtros Inteligentes
              final filtered = studentsList.where((s) {
                final name = s['name'].toString().toLowerCase();
                final career = s['career'].toString().toLowerCase();
                final skills = (s['skills'] as List).join(' ').toLowerCase();
                final query = _searchQuery.toLowerCase().trim();

                final matchesQuery = query.isEmpty ||
                    name.contains(query) ||
                    career.contains(query) ||
                    skills.contains(query);

                final matchesModality =
                    _selectedModality == 'Todos' || s['modality'] == _selectedModality;

                final matchesGpa = !_requireHighGpa || (s['gpa'] as double) >= 9.0;
                final matchesEnglish = !_requireEnglish || (s['speaksEnglish'] as bool);

                return matchesQuery && matchesModality && matchesGpa && matchesEnglish;
              }).toList();

              if (filtered.isEmpty) {
                return SliverToBoxAdapter(child: _buildEmptyState());
              }

              if (MediaQuery.of(context).size.width > 700 && _gridView) {
                return SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: cardHorizontalPadding),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 380,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 18,
                      mainAxisExtent: 232,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final student = filtered[index];
                        return NexusReveal(
                          index: index + 2,
                          child: NexusTiltCard(
                            child: _buildCompactStudentCard(student),
                          ),
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
                );
              } else {
                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final student = filtered[index];
                        return NexusReveal(
                          index: index + 2,
                          child: NexusTiltCard(
                            child: _buildExecutiveTalentCard(student),
                          ),
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
                );
              }
            },
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 100), // Espacio para el dock flotante Liquid Glass
          ),
        ],
      ),
    ),
    );
  }

  /// Construye la tarjeta ejecutiva estilo LinkedIn / Glassmorphic para cada alumno
  Widget _buildExecutiveTalentCard(Map<String, dynamic> student) {
    final name = student['name'] ?? 'Alumno';
    final photoUrl = (student['photoUrl'] ?? '').toString();
    final gpa = (student['gpa'] ?? 8.5).toStringAsFixed(1);
    final modality = student['modality'] ?? 'Residencias';
    final speaksEnglish = student['speaksEnglish'] ?? false;
    final skills = List<String>.from(student['skills'] ?? ['Java', 'Python', 'React', 'Flutter', 'AWS', 'SQL']);

    return GlassmorphicCard(
      glowColor: AppTheme.primaryColor,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StudentDetailViewPage(student: student),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
              // 1. FOTO/AVATAR DE PERFIL CON MARCO GUINDA Y BADGE DORADO DE PROMEDIO
              Row(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppTheme.primaryColor, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: AppTheme.primaryColor.withOpacity(0.12),
                          backgroundImage: photoUrl.isNotEmpty
                              ? NetworkImage(photoUrl)
                              : null,
                          child: photoUrl.isEmpty
                              ? Text(
                                  name[0],
                                  style: GoogleFonts.outfit(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      // Badge de Promedio GPA
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.guinda,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.dorado, width: 1.2),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 12),
                            const SizedBox(width: 2),
                            Text(
                              gpa,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(width: 14),

                  // NOMBRE Y DISPONIBILIDAD
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryLight,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ing. en Sistemas Computacionales',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // INSIGNIA EN VIVO DE DISPONIBILIDAD
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.dorado.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.guinda.withOpacity(0.25)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppTheme.guinda,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Disponible para $modality',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // 2. SKILLS & TECNOLOGÍAS DEL ALUMNO (Highlight si coincide con la búsqueda)
              Text(
                'Habilidades Tecnológicas:',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 6),

              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...skills.map((skill) {
                    final isMatched = _searchQuery.isNotEmpty &&
                        skill.toLowerCase().contains(_searchQuery.toLowerCase().trim());

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isMatched ? AppTheme.dorado : const Color(0xFFF6F4F5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isMatched ? AppTheme.guinda : const Color(0xFFE6E3E4),
                        ),
                      ),
                      child: Text(
                        skill,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: isMatched ? FontWeight.bold : FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                    );
                  }),
                  if (speaksEnglish)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.dorado.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.guinda.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.g_translate_rounded, size: 12, color: Colors.black),
                          const SizedBox(width: 4),
                          Text(
                            'Inglés Avanzado',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),

              const Divider(height: 28),

              // 3. ACCIÓN UNIFICADA: INVITAR A VACANTE DIRECTA 📩
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    InviteStudentModal.show(context, student: student);
                  },
                  icon: const Icon(Icons.mark_email_read_rounded, size: 18, color: Colors.white),
                  label: Text(
                    'INVITAR A VACANTE DIRECTA 📩',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white, letterSpacing: 0.5),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.guinda,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 1,
                  ),
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildCompactStudentCard(Map<String, dynamic> student) {
    final name = (student['name'] ?? 'Alumno').toString();
    final photoUrl = (student['photoUrl'] ?? '').toString();
    final gpa = (student['gpa'] ?? 8.5).toStringAsFixed(1);
    final modality = (student['modality'] ?? 'Residencias').toString();
    final career = (student['career'] ?? 'Estudiante TESOEM').toString();
    final location = (student['location'] ?? '').toString();
    final speaksEnglish = student['speaksEnglish'] ?? false;
    final skills = List<String>.from(student['skills'] ?? ['Java', 'Python', 'React', 'Flutter', 'AWS', 'SQL']);

    return GlassmorphicCard(
      glowColor: AppTheme.guinda,
      padding: const EdgeInsets.all(14),
      margin: EdgeInsets.zero,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StudentDetailViewPage(student: student),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.guinda, width: 1.5),
                    ),
                    child: CircleAvatar(
                      radius: 21,
                      backgroundColor: AppTheme.dorado.withOpacity(0.45),
                      backgroundImage: photoUrl.isNotEmpty
                          ? NetworkImage(photoUrl)
                          : null,
                      child: photoUrl.isEmpty
                          ? Text(
                              name[0],
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            )
                          : null,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.guinda,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.dorado, width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star_rounded, color: Colors.amber, size: 10),
                        const SizedBox(width: 1),
                        Text(
                          gpa,
                          style: GoogleFonts.inter(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(color: AppTheme.textPrimaryLight, fontWeight: FontWeight.bold, fontSize: 14.5),
                    ),
                    Text(
                      career,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: AppTheme.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.work_outline_rounded,
                          size: 12,
                          color: AppTheme.guinda,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            modality,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: AppTheme.guinda,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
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

          const SizedBox(height: 12),

          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ...skills.take(3).map((skill) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.dorado.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.dorado.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    skill,
                    style: GoogleFonts.inter(
                      color: AppTheme.guinda,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }),
              if (speaksEnglish)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.dorado.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Inglés',
                    style: GoogleFonts.inter(
                      color: AppTheme.guinda,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (location.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F4F5),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE6E3E4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 12,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        location,
                        style: GoogleFonts.inter(
                          color: AppTheme.textMuted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const Spacer(),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StudentDetailViewPage(student: student),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.guinda,
                    side: BorderSide(
                      color: AppTheme.guinda.withValues(alpha: 0.25),
                    ),
                    minimumSize: const Size.fromHeight(40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.person_outline_rounded, size: 16),
                      const SizedBox(width: 5),
                      Text(
                        'Perfil',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    InviteStudentModal.show(context, student: student);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.guinda,
                    foregroundColor: AppTheme.guinda,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.mail_outline_rounded, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        'Invitar',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.all(32),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE6E3E4)),
      ),
      child: Column(
        children: [
          const Icon(Icons.person_search_rounded, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'No se encontraron alumnos',
            style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryLight),
          ),
          const SizedBox(height: 6),
          Text(
            'No hay candidatos que coincidan con "$_searchQuery" o con los filtros aplicados.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _resetFilters,
            icon: const Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
            label: const Text('Restablecer Filtros'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.guinda,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      ),
    );
  }

  // Lista de alumnos de demostración con tecnologías específicas y ubicación
  static final List<Map<String, dynamic>> _sampleStudents = [
    {
      'uid': 'student_demo_1',
      'name': 'Carlos Eduardo Mendoza',
      'email': 'carlos.mendoza@tesoem.edu.mx',
      'gpa': 9.6,
      'modality': 'Residencias',
      'gender': 'Masculino',
      'speaksEnglish': true,
      'career': 'Ing. en Sistemas Computacionales',
      'skills': ['Bases de Datos', 'SQL', 'Kubernetes', 'AWS', 'Docker', 'Python'],
      'location': 'Chalco',
    },
    {
      'uid': 'student_demo_2',
      'name': 'Valeria Gómez Peña',
      'email': 'valeria.gomez@tesoem.edu.mx',
      'gpa': 9.4,
      'modality': 'Residencias',
      'gender': 'Femenino',
      'speaksEnglish': true,
      'career': 'Ing. en Sistemas Computacionales',
      'skills': ['Flutter', 'React', 'Firebase', 'Terraform', 'SQL', 'Git'],
      'location': 'Ixtapaluca',
    },
    {
      'uid': 'student_demo_3',
      'name': 'Alejandro Ruiz Peralta',
      'email': 'alejandro.ruiz@tesoem.edu.mx',
      'gpa': 9.8,
      'modality': 'Recién Egresado',
      'gender': 'Masculino',
      'speaksEnglish': true,
      'career': 'Ing. en Sistemas Computacionales',
      'skills': ['Python', 'Ciberseguridad', 'Machine Learning', 'OpenCV', 'React', 'Java'],
      'location': 'Valle de Chalco',
    },
  ];
}
