import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';
import 'impulsa_create_project_page.dart';
import 'impulsa_modals.dart';
import 'impulsa_models.dart';
import 'impulsa_project_detail_page.dart';
import 'impulsa_video_helper.dart';

const String _kPublicAllCareers = 'Todas las carreras';

class AgoraImpulsaPage extends StatefulWidget {
  final String? currentUid;
  final String? currentEmail;
  final String? currentName;

  const AgoraImpulsaPage({
    super.key,
    this.currentUid,
    this.currentEmail,
    this.currentName,
  });

  @override
  State<AgoraImpulsaPage> createState() => _AgoraImpulsaPageState();
}

class _AgoraImpulsaPageState extends State<AgoraImpulsaPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  /// 0 = Mis Proyectos | 1 = Proyectos Públicos
  int _selectedSection = 1;
  String _searchQuery = '';
  String _selectedCareer = _kPublicAllCareers;
  String _quickFilter = 'all'; // 'all' | 'donation' | 'video' | 'published' | 'draft'
  String _sortBy = 'recent'; // 'recent' | 'az'

  String get _uid =>
      (widget.currentUid ?? FirebaseAuth.instance.currentUser?.uid ?? '').trim();

  String get _email =>
      (widget.currentEmail ?? FirebaseAuth.instance.currentUser?.email ?? '')
          .toLowerCase()
          .trim();

  String get _displayName {
    final provided = (widget.currentName ?? '').trim();
    if (provided.isNotEmpty) return provided;
    final authName =
    (FirebaseAuth.instance.currentUser?.displayName ?? '').trim();
    if (authName.isNotEmpty) return authName;
    if (_email.contains('@')) return _email.split('@').first;
    return 'Estudiante TESOEM';
  }

  String get _initials {
    final parts = _displayName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ET';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isMyProject(ImpulsaProject p) {
    if (_uid.isNotEmpty && p.ownerUid == _uid) return true;
    if (_email.isNotEmpty && p.ownerEmail.toLowerCase().trim() == _email) {
      return true;
    }
    if (_email.isNotEmpty &&
        p.memberEmails.any((e) => e.toLowerCase().trim() == _email)) {
      return true;
    }
    return false;
  }

  Future<void> _openCreateProject() async {
    final formResult = await Navigator.push<ImpulsaProjectFormResult>(
      context,
      MaterialPageRoute(
        builder: (_) => ImpulsaCreateProjectPage(
          ownerUid: _uid,
          ownerEmail: _email,
          ownerName: _displayName,
        ),
      ),
    );
    if (!mounted || formResult == null) return;

    try {
      final docRef = await _db
          .collection('agora_impulsa_projects')
          .add(formResult.project.toMap());

      if (formResult.videoChanged &&
          formResult.videoBytes != null &&
          formResult.videoBytes!.isNotEmpty) {
        await ImpulsaFullVideoRepo.saveFullVideo(
          projectId: docRef.id,
          videoBytes: formResult.videoBytes!,
          mimeType: formResult.videoMimeType,
          durationSec: formResult.videoDurationSec,
        );
      }

      if (!mounted) return;
      setState(() {
        _selectedSection = formResult.project.published ? 1 : 0;
        _quickFilter = 'all';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            formResult.project.published
                ? 'Proyecto creado y publicado en Proyectos Públicos'
                : 'Proyecto guardado en Mis Proyectos',
          ),
          backgroundColor: ImpulsaPalette.flagGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al crear el proyecto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openProjectDetail(ImpulsaProject project) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImpulsaProjectDetailPage(
          projectId: project.id,
          initialProject: project,
          currentUid: _uid,
          currentEmail: _email,
          currentName: _displayName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    return StreamBuilder<QuerySnapshot>(
      stream: _db.collection('agora_impulsa_projects').snapshots(),
      builder: (context, projectSnap) {
        final allProjects = projectSnap.hasData
            ? projectSnap.data!.docs.map(ImpulsaProject.fromDoc).toList()
            : <ImpulsaProject>[];

        final myProjects = allProjects.where(_isMyProject).toList();
        final publicProjects =
        allProjects.where((p) => p.published).toList();
        final donatedCount =
            myProjects.where((p) => p.isDonated).length;

        final baseList =
        _selectedSection == 0 ? myProjects : publicProjects;

        // Opciones dinámicas de carrera
        final careerSet = <String>{...kImpulsaCareers};
        for (final p in allProjects) {
          if (p.degree.trim().isNotEmpty) careerSet.add(p.degree.trim());
        }
        final careerOptions = [_kPublicAllCareers, ...careerSet];
        final activeCareer = careerOptions.contains(_selectedCareer)
            ? _selectedCareer
            : _kPublicAllCareers;

        // Aplicar búsqueda, carrera, filtro rápido y orden
        final filtered = baseList.where((p) {
          if (activeCareer != _kPublicAllCareers &&
              p.degree.trim().toLowerCase() != activeCareer.toLowerCase()) {
            return false;
          }

          if (_selectedSection == 1) {
            if (_quickFilter == 'donation' && !p.availableForDonation) {
              return false;
            }
            if (_quickFilter == 'video' && !p.hasVideo && !p.hasVideoUrl) {
              return false;
            }
          } else {
            if (_quickFilter == 'published' && !p.published) return false;
            if (_quickFilter == 'draft' && p.published) return false;
          }

          final q = _searchQuery.trim().toLowerCase();
          if (q.isNotEmpty) {
            final inName = p.name.toLowerCase().contains(q);
            final inDesc = p.description.toLowerCase().contains(q);
            final inDegree = p.degree.toLowerCase().contains(q);
            final inSubject = p.subject.toLowerCase().contains(q);
            final inProf = p.professor.toLowerCase().contains(q);
            final inSem = p.semester.toLowerCase().contains(q);
            final inTeam = p.team.toLowerCase().contains(q);
            final inOwner = p.ownerName.toLowerCase().contains(q);
            final inTech =
            p.technologies.any((t) => t.toLowerCase().contains(q));
            return inName ||
                inDesc ||
                inDegree ||
                inSubject ||
                inProf ||
                inSem ||
                inTeam ||
                inOwner ||
                inTech;
          }
          return true;
        }).toList();

        if (_sortBy == 'az') {
          filtered.sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        } else {
          filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }

        final activeCareersCount = publicProjects
            .map((p) => p.degree.trim())
            .where((d) => d.isNotEmpty)
            .toSet()
            .length;
        final availableDonationCount =
            publicProjects.where((p) => p.availableForDonation).length;

        return Scaffold(
          backgroundColor: pal.bg,
          appBar: AppBar(
            backgroundColor: pal.card,
            surfaceTintColor: pal.card,
            elevation: 0,
            titleSpacing: 8,
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ImpulsaPalette.flagGreen,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.rocket_launch_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ConectaTec Impulsa',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16.5,
                      ),
                    ),
                    Text(
                      'Innovación y proyectos estudiantiles TESOEM',
                      style: TextStyle(
                        color: pal.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              _buildNotificationsBell(pal, allProjects),
              const SizedBox(width: 4),
              ThemeToggleButton(color: pal.textPrimary),
              const SizedBox(width: 10),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 860;

              final mainScrollContent = SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isDesktop) ...[
                      _buildCompactTopNav(
                        pal: pal,
                        myCount: myProjects.length,
                        publicCount: publicProjects.length,
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildWineHeroBanner(
                      publicCount: publicProjects.length,
                      myCount: myProjects.length,
                      careersCount: activeCareersCount,
                      donationCount: availableDonationCount,
                    ),
                    const SizedBox(height: 18),
                    _buildFilterToolbar(
                      pal: pal,
                      careerOptions: careerOptions,
                      activeCareer: activeCareer,
                      resultCount: filtered.length,
                    ),
                    const SizedBox(height: 18),
                    if (projectSnap.connectionState == ConnectionState.waiting &&
                        !projectSnap.hasData)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: CircularProgressIndicator(color: pal.primary),
                        ),
                      )
                    else if (filtered.isEmpty)
                      _buildEmptyProjectsCard(pal)
                    else
                      _buildProjectsGrid(pal, filtered),
                  ],
                ),
              );

              if (!isDesktop) return mainScrollContent;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildWineSidebar(
                    myCount: myProjects.length,
                    publicCount: publicProjects.length,
                    donatedCount: donatedCount,
                  ),
                  Expanded(child: mainScrollContent),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildNotificationsBell(
      ImpulsaPalette pal,
      List<ImpulsaProject> allProjects,
      ) {
    if (_email.isEmpty) {
      return IconButton(
        icon: Icon(Icons.notifications_none_rounded, color: pal.textPrimary),
        onPressed: () => showImpulsaNotificationsModal(
          context: context,
          notifications: const [],
        ),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _db
          .collection('agora_impulsa_notifications')
          .where('targetEmail', isEqualTo: _email)
          .snapshots(),
      builder: (context, snap) {
        final items = snap.hasData
            ? snap.data!.docs.map(ImpulsaNotificationItem.fromDoc).toList()
            : <ImpulsaNotificationItem>[];
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final unreadCount = items.where((n) => !n.read).length;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notificaciones',
              icon: Icon(
                unreadCount > 0
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: unreadCount > 0 ? pal.primary : pal.textPrimary,
              ),
              onPressed: () => showImpulsaNotificationsModal(
                context: context,
                notifications: items,
                currentEmail: _email,
                allProjects: allProjects,
                onOpenProject: _openProjectDetail,
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: ImpulsaPalette.flagGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildWineSidebar({
    required int myCount,
    required int publicCount,
    required int donatedCount,
  }) {
    return Container(
      width: 256,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF691C32),
            Color(0xFF470E1F),
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tarjeta de perfil estudiantil estilo ConectaTEC Aprende
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 21,
                      backgroundColor: Colors.white.withValues(alpha: 0.20),
                      child: Text(
                        _initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Comunidad Alumnos',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 11.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _sidebarStat('$myCount', 'tuyos'),
                    _sidebarStat('$publicCount', 'públicos'),
                    _sidebarStat('$donatedCount', 'donados'),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              'ESPACIO ESTUDIANTIL',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 10),

          _sidebarNavButton(
            index: 0,
            icon: Icons.folder_special_outlined,
            label: 'Mis Proyectos',
            count: myCount,
          ),
          const SizedBox(height: 8),
          _sidebarNavButton(
            index: 1,
            icon: Icons.explore_outlined,
            label: 'Proyectos Públicos',
            count: publicCount,
          ),

          const Spacer(),

          // Tarjeta motivacional para impulsar la creación de proyectos
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFFFDE047),
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Comparte tu talento',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Publica lo que desarrollas en clase e inspira a otros equipos del TESOEM.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF691C32),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _openCreateProject,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Subir proyecto',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarStat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.76),
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _sidebarNavButton({
    required int index,
    required IconData icon,
    required String label,
    required int count,
  }) {
    final selected = _selectedSection == index;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() {
          _selectedSection = index;
          _quickFilter = 'all';
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? const Color(0xFF691C32) : Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactTopNav({
    required ImpulsaPalette pal,
    required int myCount,
    required int publicCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _compactTabPill(
            pal: pal,
            index: 0,
            icon: Icons.folder_special_outlined,
            label: 'Mis Proyectos ($myCount)',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _compactTabPill(
            pal: pal,
            index: 1,
            icon: Icons.explore_outlined,
            label: 'Proyectos Públicos ($publicCount)',
          ),
        ),
      ],
    );
  }

  Widget _compactTabPill({
    required ImpulsaPalette pal,
    required int index,
    required IconData icon,
    required String label,
  }) {
    final selected = _selectedSection == index;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() {
        _selectedSection = index;
        _quickFilter = 'all';
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? ImpulsaPalette.flagGreen : pal.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ImpulsaPalette.flagGreen : pal.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? Colors.white : pal.primary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : pal.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWineHeroBanner({
    required int publicCount,
    required int myCount,
    required int careersCount,
    required int donationCount,
  }) {
    final isPublicSection = _selectedSection == 1;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF691C32),
            Color(0xFF83223E),
            Color(0xFF470E1F),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF691C32).withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila superior: Píldora institucional + botón Crear Proyecto
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runAlignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFFFDE047),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPublicSection
                          ? 'TESOEM · PROYECTOS PÚBLICOS'
                          : 'TESOEM · TU ESPACIO CREATIVO',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF691C32),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _openCreateProject,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                label: const Text(
                  'Comenzar Proyecto Nuevo',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Título inspirador grande estilo ConectaTEC Aprende
          Text(
            isPublicSection
                ? 'Explora ideas. Crea el futuro.'
                : 'Tus proyectos. Tu portafolio.',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.12,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isPublicSection
                ? 'Descubre lo que están construyendo estudiantes de todas las carreras, aprende de otros repositorios y solicita proyectos para darles continuidad.'
                : 'Organiza tus desarrollos escolares, colabora con tu equipo y publícalos para inspirar a toda la comunidad estudiantil.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 13.8,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),

          // Buscador integrado en blanco (estilo ConectaTEC Aprende)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: 13.8,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText:
                'Buscar por proyecto, tecnología, carrera, semestre o asesor...',
                hintStyle: const TextStyle(
                  color: Color(0xFF6B7280),
                  fontSize: 13.5,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF691C32),
                  size: 21,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF6B7280),
                    size: 19,
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Métricas inferiores motivadoras
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _heroMetric('$publicCount', 'proyectos públicos'),
              _heroMetric('$careersCount', 'carreras activas'),
              _heroMetric('$donationCount', 'disponibles para continuidad'),
              _heroMetric('$myCount', 'tuyos'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String count, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          count,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 15.5,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterToolbar({
    required ImpulsaPalette pal,
    required List<String> careerOptions,
    required String activeCareer,
    required int resultCount,
  }) {
    final isPublicSection = _selectedSection == 1;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Selector de Carrera
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 13, vertical: 1),
                decoration: BoxDecoration(
                  color: activeCareer != _kPublicAllCareers
                      ? pal.badgeBg
                      : pal.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: activeCareer != _kPublicAllCareers
                        ? ImpulsaPalette.flagGreen
                        : pal.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.school_outlined, size: 17, color: pal.primary),
                    const SizedBox(width: 7),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activeCareer,
                        dropdownColor: pal.card,
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: pal.primary,
                          size: 19,
                        ),
                        style: TextStyle(
                          color: activeCareer != _kPublicAllCareers
                              ? pal.primary
                              : pal.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.8,
                        ),
                        items: careerOptions
                            .map(
                              (c) => DropdownMenuItem<String>(
                            value: c,
                            child: ConstrainedBox(
                              constraints:
                              const BoxConstraints(maxWidth: 220),
                              child: Text(
                                c,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedCareer = val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Píldoras de filtro rápido
              _filterChip(
                pal: pal,
                keyVal: 'all',
                icon: Icons.apps_rounded,
                label: 'Todos',
              ),
              if (isPublicSection) ...[
                _filterChip(
                  pal: pal,
                  keyVal: 'donation',
                  icon: Icons.volunteer_activism_outlined,
                  label: 'Para continuidad',
                ),
                _filterChip(
                  pal: pal,
                  keyVal: 'video',
                  icon: Icons.play_circle_outline_rounded,
                  label: 'Con video demo',
                ),
              ] else ...[
                _filterChip(
                  pal: pal,
                  keyVal: 'published',
                  icon: Icons.public_rounded,
                  label: 'Publicados',
                ),
                _filterChip(
                  pal: pal,
                  keyVal: 'draft',
                  icon: Icons.lock_outline_rounded,
                  label: 'Privados',
                ),
              ],

              // Ordenar
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => setState(
                      () => _sortBy = _sortBy == 'recent' ? 'az' : 'recent',
                ),
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    color: pal.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: pal.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort_rounded, size: 17, color: pal.primary),
                      const SizedBox(width: 6),
                      Text(
                        _sortBy == 'recent' ? 'Más recientes' : 'Orden A - Z',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$resultCount ${resultCount == 1 ? 'proyecto' : 'proyectos'}',
          style: TextStyle(
            color: pal.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _filterChip({
    required ImpulsaPalette pal,
    required String keyVal,
    required IconData icon,
    required String label,
  }) {
    final selected = _quickFilter == keyVal;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => setState(() => _quickFilter = keyVal),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? ImpulsaPalette.flagGreen : pal.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? ImpulsaPalette.flagGreen : pal.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : pal.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : pal.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyProjectsCard(ImpulsaPalette pal) {
    final isPublic = _selectedSection == 1;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 24),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: pal.badgeBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.lightbulb_outline_rounded,
              color: pal.primary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isPublic
                ? 'Aún no hay proyectos con esos filtros'
                : 'Comienza tu primer proyecto hoy',
            style: TextStyle(
              color: pal.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isPublic
                ? 'Prueba cambiando la carrera o sé el primero en publicar un proyecto para la comunidad.'
                : 'Sube tu repositorio, agrega a tu equipo y compártelo con los estudiantes del TESOEM.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: pal.textSecondary,
              fontSize: 13.2,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ImpulsaPalette.flagGreen,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _openCreateProject,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text(
              'Crear Proyecto Nuevo',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectsGrid(
      ImpulsaPalette pal,
      List<ImpulsaProject> projects,
      ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final int columns = width >= 1060
            ? 3
            : width >= 640
            ? 2
            : 1;

        if (columns == 1) {
          return Column(
            children: projects
                .map(
                  (p) => Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: _buildStudentProjectCard(pal, p),
              ),
            )
                .toList(),
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < projects.length; i += columns) {
          final slice = projects.sublist(
            i,
            (i + columns > projects.length) ? projects.length : i + columns,
          );
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: 18),
                      Expanded(
                        child: c < slice.length
                            ? _buildStudentProjectCard(pal, slice[c])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildStudentProjectCard(ImpulsaPalette pal, ImpulsaProject project) {
    final Uint8List? previewBytes = project.previewImageBytes;
    final hasVideo = project.hasVideo || project.hasVideoUrl;
    final teamOrAuthor = project.team.trim().isNotEmpty
        ? 'Equipo ${project.team.trim()}'
        : (project.ownerName.trim().isNotEmpty
        ? project.ownerName.trim()
        : 'Equipo estudiantil');

    final String statusLabel;
    final IconData statusIcon;
    if (project.isDonated) {
      statusLabel = 'Donado';
      statusIcon = Icons.check_circle_outline_rounded;
    } else if (project.published) {
      statusLabel = 'Público';
      statusIcon = Icons.public_rounded;
    } else {
      statusLabel = 'Privado';
      statusIcon = Icons.lock_outline_rounded;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openProjectDetail(project),
        child: Container(
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: pal.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Portada visual estilo ConectaTEC Aprende (sin avance de tareas)
              ClipRRect(
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(21)),
                child: SizedBox(
                  height: 158,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (previewBytes != null)
                        Image.memory(
                          previewBytes,
                          fit: BoxFit.cover,
                        )
                      else
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF691C32),
                                Color(0xFF8C2543),
                                Color(0xFF470E1F),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(
                                Icons.code_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ),
                        ),

                      // Degradado sutil inferior para que las etiquetas siempre resalten
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(
                                  alpha: previewBytes != null ? 0.25 : 0.0),
                              Colors.black.withValues(
                                  alpha: previewBytes != null ? 0.52 : 0.18),
                            ],
                          ),
                        ),
                      ),

                      // Píldoras superiores e inferiores sobre la portada
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        statusIcon,
                                        size: 13,
                                        color: const Color(0xFF691C32),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        statusLabel,
                                        style: const TextStyle(
                                          color: Color(0xFF691C32),
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.30),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                      Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Icon(
                                    hasVideo
                                        ? Icons.play_arrow_rounded
                                        : Icons.auto_awesome_rounded,
                                    color: Colors.white,
                                    size: 17,
                                  ),
                                ),
                              ],
                            ),

                            // Fila inferior de portada: Semestre y etiqueta de continuidad/video
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.school_outlined,
                                        color: Colors.white,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${project.semester}° Semestre',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (project.availableForDonation || hasVideo)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          project.availableForDonation
                                              ? Icons.volunteer_activism_outlined
                                              : Icons.videocam_outlined,
                                          color: const Color(0xFF691C32),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          project.availableForDonation
                                              ? 'Para continuidad'
                                              : 'Video demo',
                                          style: const TextStyle(
                                            color: Color(0xFF691C32),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 2. Cuerpo de la tarjeta
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Píldora de Carrera
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: pal.badgeBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          project.degree.trim().isEmpty
                              ? 'Comunidad TESOEM'
                              : project.degree.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: pal.primary,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),

                      // Nombre del proyecto
                      Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),

                      // Equipo / Autor en tono vino
                      Text(
                        teamOrAuthor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pal.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Descripción breve
                      Text(
                        project.description.trim().isEmpty
                            ? 'Proyecto desarrollado por estudiantes del TESOEM.'
                            : project.description.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pal.textSecondary,
                          fontSize: 12.8,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tecnologías (chips alegres)
                      if (project.technologies.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: project.technologies
                              .take(4)
                              .map(
                                (tech) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: pal.badgeBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: pal.primary.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                tech,
                                style: TextStyle(
                                  color: pal.primary,
                                  fontSize: 11.3,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                      ],

                      const Spacer(),

                      // Metadatos limpios (sin avance de tareas)
                      Row(
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 14,
                            color: pal.textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              project.subject.trim().isNotEmpty
                                  ? project.subject.trim()
                                  : 'Proyecto académico',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: pal.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.groups_outlined,
                            size: 15,
                            color: pal.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${project.members.isEmpty ? 1 : project.members.length}',
                            style: TextStyle(
                              color: pal.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                      Divider(color: pal.border, height: 20),

                      // Pie de tarjeta con botón color vino
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            project.isDonated
                                ? 'Transferido'
                                : project.availableForDonation
                                ? 'Abierto a equipo'
                                : 'Repositorio',
                            style: TextStyle(
                              color: pal.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: ImpulsaPalette.flagGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _isMyProject(project)
                                      ? 'Abrir proyecto'
                                      : 'Explorar',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.2,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 15,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}