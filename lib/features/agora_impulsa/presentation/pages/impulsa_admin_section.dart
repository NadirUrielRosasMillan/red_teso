import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'impulsa_modals.dart';
import 'impulsa_models.dart';

const List<String> _kAdminMonthsShortEs = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'agosto',
  'sep',
  'oct',
  'nov',
  'dic',
];

const String _kAllCareersOption = 'Todas las carreras';

class _OwnerVoteDetail {
  final String name;
  final String email;
  final String vote; // 'accept' | 'reject' | 'pending'

  const _OwnerVoteDetail({
    required this.name,
    required this.email,
    required this.vote,
  });

  bool get hasVoted =>
      vote == 'accept' ||
          vote == 'accepted' ||
          vote == 'reject' ||
          vote == 'rejected';

  bool get isAccepted => vote == 'accept' || vote == 'accepted';
  bool get isRejected => vote == 'reject' || vote == 'rejected';
}

class _DonationEntry {
  final ImpulsaProject project;
  final ImpulsaRequest req;
  final List<_OwnerVoteDetail> ownerVotes;

  const _DonationEntry({
    required this.project,
    required this.req,
    required this.ownerVotes,
  });

  String get effectiveCareer {
    final reqDeg = req.degree.trim();
    if (reqDeg.isNotEmpty) return reqDeg;
    return project.degree.trim();
  }

  int get totalOwners => ownerVotes.length;
  int get votedCount => ownerVotes.where((v) => v.hasVoted).length;
  int get acceptedCount => ownerVotes.where((v) => v.isAccepted).length;
  int get pendingCount => ownerVotes.where((v) => !v.hasVoted).length;
  bool get hasRejection =>
      req.status == 'rejected' || ownerVotes.any((v) => v.isRejected);

  /// Solo es liberable si TODOS los dueños ya votaron y TODOS aceptaron.
  bool get isCompleteAndApproved =>
      totalOwners > 0 &&
          pendingCount == 0 &&
          !hasRejection &&
          acceptedCount == totalOwners;
}

class ImpulsaAdminProjectsSection extends StatefulWidget {
  const ImpulsaAdminProjectsSection({super.key});

  @override
  State<ImpulsaAdminProjectsSection> createState() =>
      _ImpulsaAdminProjectsSectionState();
}

class _ImpulsaAdminProjectsSectionState
    extends State<ImpulsaAdminProjectsSection> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// 0 = En proceso de votación | 1 = Por liberar | 2 = Liberados
  int _selectedTab = 0;
  String _selectedCareer = _kAllCareersOption;
  String? _releasingRequestId;

  String _formatCompactDate(DateTime dt) {
    final month = _kAdminMonthsShortEs[(dt.month - 1).clamp(0, 11)];
    return '${dt.day} $month ${dt.year}';
  }

  String _formatDurationLabel(DateTime start, DateTime end) {
    final days = end.difference(start).inDays.abs();
    if (days == 0) return '1 día';
    if (days < 30) return '$days días';
    final months = (days / 30).round();
    return '$days días ($months ${months == 1 ? 'mes' : 'meses'})';
  }

  List<_OwnerVoteDetail> _resolveOwnerVotes(
      ImpulsaProject project,
      ImpulsaRequest req,
      ) {
    final nameByEmail = <String, String>{};
    if (project.ownerEmail.trim().isNotEmpty) {
      nameByEmail[project.ownerEmail.toLowerCase().trim()] =
      project.ownerName.trim().isNotEmpty
          ? project.ownerName.trim()
          : project.ownerEmail.trim();
    }
    for (final m in project.members) {
      if (m.normalizedEmail.isNotEmpty) {
        nameByEmail[m.normalizedEmail] =
        m.name.trim().isNotEmpty ? m.name.trim() : m.normalizedEmail;
      }
    }

    final allOwnerEmails = <String>{
      ...project.memberEmails
          .map((e) => e.toLowerCase().trim())
          .where((e) => e.isNotEmpty),
      ...req.memberVotes.keys
          .map((e) => e.toLowerCase().trim())
          .where((e) => e.isNotEmpty),
    };
    if (allOwnerEmails.isEmpty && project.ownerEmail.trim().isNotEmpty) {
      allOwnerEmails.add(project.ownerEmail.toLowerCase().trim());
    }

    final normalizedVotes = <String, String>{};
    req.memberVotes.forEach((email, vote) {
      final k = email.toLowerCase().trim();
      if (k.isNotEmpty) normalizedVotes[k] = vote.toLowerCase().trim();
    });

    final result = <_OwnerVoteDetail>[];
    for (final email in allOwnerEmails) {
      final rawVote = normalizedVotes[email] ??
          ((req.status == 'donated') ? 'accept' : 'pending');
      result.add(
        _OwnerVoteDetail(
          name: nameByEmail[email] ?? email.split('@').first,
          email: email,
          vote: rawVote,
        ),
      );
    }

    result.sort((a, b) {
      if (a.hasVoted == b.hasVoted) return a.name.compareTo(b.name);
      return a.hasVoted ? -1 : 1;
    });
    return result;
  }

  List<String> _resolveApplicantDisplayList(ImpulsaRequest req) {
    if (req.applicantMembers.isNotEmpty) {
      return req.applicantMembers
          .map((m) {
        final name = m.fullName.trim();
        final mat = m.matricula.trim();
        if (name.isEmpty) return m.email.trim();
        return mat.isNotEmpty ? '$name ($mat)' : name;
      })
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final fallback = req.requesterName.trim().isNotEmpty
        ? req.requesterName.trim()
        : req.requesterEmail.trim();
    return fallback.isNotEmpty ? [fallback] : const [];
  }

  Future<void> _releaseProjectByAdmin(_DonationEntry entry) async {
    if (_releasingRequestId != null) return;

    if (!entry.isCompleteAndApproved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Aún faltan integrantes del equipo dueño por votar. No es posible liberar el proyecto.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final project = entry.project;
    final req = entry.req;
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(Icons.verified_rounded, color: pal.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Liberar proyecto',
                style: TextStyle(
                  color: pal.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '¿Confirmas la liberación de "${project.name}" para el equipo "${req.teamName}"?',
          style: TextStyle(color: pal.textSecondary, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: pal.textSecondary)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ImpulsaPalette.flagGreen,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.check_circle_rounded, size: 18),
            label: const Text('Liberar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _releasingRequestId = req.id);
    try {
      final resolvedApplicants = <ImpulsaMember>[];
      for (final a in req.applicantMembers) {
        final email = a.email.trim().isNotEmpty
            ? a.email.toLowerCase().trim()
            : req.requesterEmail.toLowerCase().trim();
        resolvedApplicants.add(ImpulsaMember(name: a.fullName, email: email));
      }
      if (resolvedApplicants.isEmpty) {
        resolvedApplicants.add(
          ImpulsaMember(
            name: req.requesterName.isNotEmpty
                ? req.requesterName
                : req.requesterEmail,
            email: req.requesterEmail.toLowerCase().trim(),
          ),
        );
      }

      final donatedProject = project.createDonatedProjectForApplicants(
        req,
        resolvedApplicants,
      );

      final updatedRequests = project.requests.map((r) {
        if (r.id == req.id) {
          r.status = 'donated';
        }
        return r;
      }).toList();

      await _db.collection('agora_impulsa_projects').add(donatedProject.toMap());
      await _db.collection('agora_impulsa_projects').doc(project.id).update({
        'status': 'donado',
        'donated': true,
        'published': false,
        'requests': updatedRequests.map((r) => r.toMap()).toList(),
      });

      final notifyEmails = <String>{
        ...resolvedApplicants.map((m) => m.normalizedEmail),
        ...project.memberEmails,
      };
      for (final email in notifyEmails) {
        if (email.isEmpty) continue;
        await _db.collection('agora_impulsa_notifications').add(
          ImpulsaNotificationItem(
            id: '',
            targetEmail: email,
            type: 'donation_received',
            projectId: project.id,
            projectName: project.name,
            title: '✅ Proyecto liberado · ${project.name}',
            message:
            'Control Escolar liberó "${project.name}" para el equipo "${req.teamName}".',
            requestId: req.id,
            motivationLetterFileName: req.motivationLetterFileName,
            motivationLetterContent: req.motivationLetterContent,
          ).toMap(),
        );
      }

      if (!mounted) return;
      setState(() => _selectedTab = 2);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Proyecto "${project.name}" liberado ✓'),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al liberar: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _releasingRequestId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    return StreamBuilder<QuerySnapshot>(
      stream: _db.collection('agora_impulsa_projects').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: CircularProgressIndicator(color: pal.primary),
            ),
          );
        }

        final allProjects = snapshot.hasData
            ? snapshot.data!.docs.map(ImpulsaProject.fromDoc).toList()
            : <ImpulsaProject>[];

        final allEntries = <_DonationEntry>[];
        final careerSet = <String>{...kImpulsaCareers};

        for (final project in allProjects) {
          if (project.degree.trim().isNotEmpty) {
            careerSet.add(project.degree.trim());
          }
          bool hasExplicitDonatedReq = false;

          for (final req in project.requests) {
            if (req.degree.trim().isNotEmpty) {
              careerSet.add(req.degree.trim());
            }
            final votes = _resolveOwnerVotes(project, req);
            final entry = _DonationEntry(
              project: project,
              req: req,
              ownerVotes: votes,
            );

            if (req.status == 'donated') {
              hasExplicitDonatedReq = true;
              allEntries.add(entry);
              continue;
            }

            if (entry.hasRejection) continue;

            if (!project.isDonated) {
              allEntries.add(entry);
            }
          }

          if (project.isDonated &&
              !hasExplicitDonatedReq &&
              project.requests.isNotEmpty) {
            final fallbackReq = project.requests.last;
            allEntries.add(
              _DonationEntry(
                project: project,
                req: fallbackReq,
                ownerVotes: _resolveOwnerVotes(project, fallbackReq),
              ),
            );
          }
        }

        final careerOptions = <String>[
          _kAllCareersOption,
          ...careerSet,
        ];
        final activeCareer = careerOptions.contains(_selectedCareer)
            ? _selectedCareer
            : _kAllCareersOption;

        final filteredEntries = activeCareer == _kAllCareersOption
            ? allEntries
            : allEntries
            .where(
              (e) =>
          e.effectiveCareer.toLowerCase() ==
              activeCareer.toLowerCase() ||
              e.project.degree.trim().toLowerCase() ==
                  activeCareer.toLowerCase(),
        )
            .toList();

        final inVoting = <_DonationEntry>[];
        final readyToRelease = <_DonationEntry>[];
        final released = <_DonationEntry>[];

        for (final entry in filteredEntries) {
          if (entry.req.status == 'donated' || entry.project.isDonated) {
            released.add(entry);
          } else if (entry.isCompleteAndApproved) {
            readyToRelease.add(entry);
          } else {
            inVoting.add(entry);
          }
        }

        inVoting.sort((a, b) => b.req.createdAt.compareTo(a.req.createdAt));
        readyToRelease
            .sort((a, b) => b.req.createdAt.compareTo(a.req.createdAt));
        released.sort((a, b) => b.req.createdAt.compareTo(a.req.createdAt));

        final activeList = _selectedTab == 0
            ? inVoting
            : _selectedTab == 1
            ? readyToRelease
            : released;

        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWineHeroHeader(
                inVotingCount: inVoting.length,
                readyCount: readyToRelease.length,
                releasedCount: released.length,
              ),
              const SizedBox(height: 16),

              // Barra con las 3 pestañas + Filtro por Carrera
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildPillTab(
                          pal: pal,
                          index: 0,
                          icon: Icons.how_to_vote_outlined,
                          label: 'En proceso de votación',
                          count: inVoting.length,
                        ),
                        _buildPillTab(
                          pal: pal,
                          index: 1,
                          icon: Icons.lock_open_rounded,
                          label: 'Por liberar',
                          count: readyToRelease.length,
                        ),
                        _buildPillTab(
                          pal: pal,
                          index: 2,
                          icon: Icons.check_circle_rounded,
                          label: 'Liberados',
                          count: released.length,
                          isReleasedTab: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildCareerFilterDropdown(
                    pal: pal,
                    options: careerOptions,
                    currentValue: activeCareer,
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (activeList.isEmpty)
                _buildEmptyState(pal, activeCareer)
              else
                _buildCardsGrid(pal, activeList),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCareerFilterDropdown({
    required ImpulsaPalette pal,
    required List<String> options,
    required String currentValue,
  }) {
    final isFiltered = currentValue != _kAllCareersOption;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: isFiltered ? pal.badgeBg : pal.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isFiltered ? ImpulsaPalette.flagGreen : pal.border,
          width: isFiltered ? 1.3 : 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.school_outlined,
            size: 17,
            color: pal.primary,
          ),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentValue,
              dropdownColor: pal.card,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: pal.primary,
                size: 20,
              ),
              style: TextStyle(
                color: isFiltered ? pal.primary : pal.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              items: options
                  .map(
                    (c) => DropdownMenuItem<String>(
                  value: c,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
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
          if (isFiltered) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () =>
                  setState(() => _selectedCareer = _kAllCareersOption),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: pal.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWineHeroHeader({
    required int inVotingCount,
    required int readyCount,
    required int releasedCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF691C32),
            Color(0xFF4A1021),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF691C32).withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '✦ TESOEM · CONTROL DE DONACIONES',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Gestión y liberación de proyectos',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Solo cuando todos los integrantes dueños votan a favor se habilita la liberación oficial.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              _heroMetric('$inVotingCount', 'en votación'),
              _heroMetric('$readyCount', 'por liberar'),
              _heroMetric('$releasedCount', 'liberados'),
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
            fontSize: 15,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.82),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildPillTab({
    required ImpulsaPalette pal,
    required int index,
    required IconData icon,
    required String label,
    required int count,
    bool isReleasedTab = false,
  }) {
    final selected = _selectedTab == index;
    const greenCheck = Color(0xFF16A34A);

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? ImpulsaPalette.flagGreen : pal.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? ImpulsaPalette.flagGreen : pal.border,
          ),
          boxShadow: selected
              ? [
            BoxShadow(
              color: ImpulsaPalette.flagGreen.withValues(alpha: 0.22),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: isReleasedTab && count > 0
                  ? (selected ? const Color(0xFF4ADE80) : greenCheck)
                  : (selected ? Colors.white : pal.primary),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : pal.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.22)
                    : pal.badgeBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? Colors.white : pal.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ImpulsaPalette pal, String activeCareer) {
    final suffix = activeCareer == _kAllCareersOption
        ? ''
        : ' para la carrera de $activeCareer';
    final text = _selectedTab == 0
        ? 'No hay proyectos en proceso de votación$suffix.'
        : _selectedTab == 1
        ? 'No hay proyectos listos por liberar$suffix.'
        : 'Aún no hay proyectos liberados$suffix.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.folder_off_outlined,
            size: 34,
            color: pal.primary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: pal.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardsGrid(ImpulsaPalette pal, List<_DonationEntry> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTwoColumns = constraints.maxWidth >= 820;
        if (!isTwoColumns) {
          return Column(
            children: items
                .map(
                  (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildUnifiedProjectCard(pal, entry),
              ),
            )
                .toList(),
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < items.length; i += 2) {
          final first = items[i];
          final second = (i + 1 < items.length) ? items[i + 1] : null;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildUnifiedProjectCard(pal, first)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: second != null
                        ? _buildUnifiedProjectCard(pal, second)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildUnifiedProjectCard(ImpulsaPalette pal, _DonationEntry entry) {
    final project = entry.project;
    final req = entry.req;
    final isReleased = _selectedTab == 2 || req.status == 'donated';
    final canRelease =
        _selectedTab == 1 && !isReleased && entry.isCompleteAndApproved;
    final isReleasingThis = _releasingRequestId == req.id;

    final originalTeam = project.team.trim().isNotEmpty
        ? project.team.trim()
        : project.ownerName.trim();
    final applicantTeam = req.teamName.trim().isNotEmpty
        ? req.teamName.trim()
        : 'Sin equipo';
    final careerLabel = entry.effectiveCareer;
    final advisorLabel = req.advisor.trim().isNotEmpty
        ? req.advisor.trim()
        : 'Sin asesor asignado';
    final applicantMembers = _resolveApplicantDisplayList(req);
    final Uint8List? previewBytes = project.previewImageBytes;

    final progress = entry.totalOwners > 0
        ? (entry.votedCount / entry.totalOwners).clamp(0.0, 1.0)
        : 0.0;

    const greenCheck = Color(0xFF16A34A);

    return Container(
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isReleased
              ? greenCheck.withValues(alpha: 0.45)
              : pal.border,
          width: isReleased ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Cabecera visual color vino con imagen previa del proyecto (si existe)
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
            child: Stack(
              children: [
                if (previewBytes != null)
                  Positioned.fill(
                    child: Image.memory(
                      previewBytes,
                      fit: BoxFit.cover,
                    ),
                  ),
                Container(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    previewBytes != null ? 18 : 14,
                    16,
                    14,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: previewBytes != null
                          ? [
                        const Color(0xFF4A1021).withValues(alpha: 0.78),
                        const Color(0xFF691C32).withValues(alpha: 0.68),
                      ]
                          : const [
                        Color(0xFF691C32),
                        Color(0xFF4A1021),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Fila superior: Píldora de estado + indicador visual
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
                                if (isReleased) ...[
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: greenCheck,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  isReleased
                                      ? 'Liberado'
                                      : canRelease
                                      ? 'Listo para liberar'
                                      : 'En votación (${entry.votedCount}/${entry.totalOwners})',
                                  style: TextStyle(
                                    color: isReleased
                                        ? greenCheck
                                        : const Color(0xFF691C32),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isReleased
                                  ? greenCheck
                                  : Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isReleased
                                  ? Icons.check_rounded
                                  : previewBytes != null
                                  ? Icons.image_outlined
                                  : Icons.folder_special_outlined,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: previewBytes != null ? 36 : 14),

                      // Flujo conectado: Equipo original → Equipo solicitante
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Equipo original',
                                    style: TextStyle(
                                      color:
                                      Colors.white.withValues(alpha: 0.75),
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  Text(
                                    originalTeam,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white.withValues(alpha: 0.9),
                                size: 17,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Equipo solicitante',
                                    style: TextStyle(
                                      color:
                                      Colors.white.withValues(alpha: 0.75),
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  Text(
                                    applicantTeam,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.8,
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
                ),
              ],
            ),
          ),

          // 2. Cuerpo unificado y limpio
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Píldora de Carrera
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: pal.badgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    careerLabel.isEmpty
                        ? 'Carrera no especificada'
                        : careerLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: pal.primary,
                      fontSize: 11.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Nombre del proyecto + palomita verde si está liberado
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isReleased) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.check_circle_rounded,
                        color: greenCheck,
                        size: 20,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),

                // Asesor y grupo solicitante
                Text(
                  'Asesor: $advisorLabel · ${req.semester}° (${req.group})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: pal.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),

                // Metadatos: Fecha de solicitud y Tiempo solicitado
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.event_note_outlined,
                            size: 15, color: pal.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          'Solicitado: ${_formatCompactDate(req.createdAt)}',
                          style: TextStyle(
                            color: pal.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded,
                            size: 15, color: pal.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          '${_formatDurationLabel(req.start, req.end)} (${_formatCompactDate(req.start)} - ${_formatCompactDate(req.end)})',
                          style: TextStyle(
                            color: pal.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Integrantes del equipo solicitante
                Text(
                  'Integrantes del equipo solicitante (${applicantMembers.length})',
                  style: TextStyle(
                    color: pal.textSecondary,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: applicantMembers
                      .map(
                        (memberLabel) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: pal.badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_outline_rounded,
                              size: 13, color: pal.primary),
                          const SizedBox(width: 4),
                          Text(
                            memberLabel,
                            style: TextStyle(
                              color: pal.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                      .toList(),
                ),
                const SizedBox(height: 12),

                // Barra de votación + quién ya votó y quién falta del equipo dueño
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Votos del equipo dueño',
                      style: TextStyle(
                        color: pal.textSecondary,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${entry.votedCount}/${entry.totalOwners} completados',
                      style: TextStyle(
                        color: isReleased || canRelease
                            ? greenCheck
                            : pal.primary,
                        fontSize: 11.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: pal.badgeBg,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isReleased || canRelease
                          ? greenCheck
                          : ImpulsaPalette.flagGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: entry.ownerVotes.map((v) {
                    final color = v.isAccepted
                        ? greenCheck
                        : v.isRejected
                        ? Colors.redAccent
                        : const Color(0xFFD97706);
                    final icon = v.isAccepted
                        ? Icons.check_circle_rounded
                        : v.isRejected
                        ? Icons.cancel_rounded
                        : Icons.hourglass_bottom_rounded;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 13, color: color),
                          const SizedBox(width: 4),
                          Text(
                            v.name,
                            style: TextStyle(
                              color: pal.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),

                Divider(color: pal.border, height: 22),

                // 3. Pie de tarjeta: Carta de motivos + Acción de liberación
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                      ),
                      onPressed: () => showImpulsaRequestReviewModal(
                        context: context,
                        project: project,
                        request: req,
                        currentEmail: 'admin',
                        isAdmin: true,
                      ),
                      icon: Icon(Icons.description_outlined,
                          size: 17, color: pal.primary),
                      label: Text(
                        'Carta de motivos',
                        style: TextStyle(
                          color: pal.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.8,
                        ),
                      ),
                    ),
                    if (canRelease)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: ImpulsaPalette.flagGreen,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: isReleasingThis
                            ? null
                            : () => _releaseProjectByAdmin(entry),
                        icon: isReleasingThis
                            ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Icon(Icons.arrow_forward_rounded, size: 16),
                        label: const Text(
                          'Liberar proyecto',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      )
                    else if (isReleased)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: greenCheck.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_rounded,
                                size: 16, color: greenCheck),
                            SizedBox(width: 5),
                            Text(
                              'Liberado',
                              style: TextStyle(
                                color: greenCheck,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline_rounded,
                              size: 15, color: pal.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            'Faltan votos',
                            style: TextStyle(
                              color: pal.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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
}