import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'impulsa_file_downloader.dart';
import 'impulsa_models.dart';

/// Notificador global para pausar y ocultar el reproductor de video Web
/// mientras haya una ventana modal abierta y evitar que intercepte clics.
final ValueNotifier<bool> impulsaModalOpenNotifier = ValueNotifier<bool>(false);

const List<String> _kMonthsEs = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

String _formatFullSpanishDateTime(DateTime dt) {
  final month = _kMonthsEs[(dt.month - 1).clamp(0, 11)];
  final hour24 = dt.hour;
  final period = hour24 >= 12 ? 'p. m.' : 'a. m.';
  final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
  final min = dt.minute.toString().padLeft(2, '0');
  return '${dt.day} de $month de ${dt.year}, $hour12:$min $period';
}

String _normalizeParagraph(String raw) {
  final cleaned = raw.replaceAll('*', '').trim();
  if (cleaned.isEmpty) return '[Pendiente por redactar].';
  final capitalized = cleaned[0].toUpperCase() + cleaned.substring(1);
  if (capitalized.endsWith('.') ||
      capitalized.endsWith('!') ||
      capitalized.endsWith('?')) {
    return capitalized;
  }
  return '$capitalized.';
}

/// Ensambla la Carta de Motivos en formato de redacción formal,
/// sin asteriscos, sin mostrar las preguntas textuales y sin solicitante principal.
String buildFormattedMotivationLetter({
  required ImpulsaProject project,
  required String requesterName,
  required String requesterEmail,
  required String teamName,
  required String advisor,
  required String semester,
  required String group,
  required String degree,
  required DateTime startDate,
  required DateTime endDate,
  required DateTime draftedAt,
  required List<ImpulsaApplicantMember> members,
  required String q1ProjectInterest,
  required String q2SkillContribution,
  required String q3WhyPartOfTeam,
  required String q4BestCharacteristics,
}) {
  final safeTeam = (teamName.trim().isEmpty
      ? '[Nombre del equipo solicitante]'
      : teamName.trim())
      .replaceAll('*', '');
  final safeAdvisor =
  (advisor.trim().isEmpty ? '[Nombre del asesor]' : advisor.trim())
      .replaceAll('*', '');
  final safeSemester = semester.trim().isEmpty ? '—' : '${semester.trim()}°';
  final safeGroup =
  group.trim().isEmpty ? '—' : group.trim().replaceAll('*', '');
  final safeDegree = (degree.trim().isEmpty
      ? 'Ingeniería en Sistemas Computacionales'
      : degree.trim())
      .replaceAll('*', '');
  final fallbackName = requesterName.trim().isEmpty
      ? requesterEmail.trim()
      : requesterName.trim();

  final p1 = _normalizeParagraph(q1ProjectInterest);
  final p2 = _normalizeParagraph(q2SkillContribution);
  final p3 = _normalizeParagraph(q3WhyPartOfTeam);
  final p4 = _normalizeParagraph(q4BestCharacteristics);

  final membersBlock = members.isEmpty
      ? '- ${fallbackName.replaceAll('*', '')} (${requesterEmail.trim()})'
      : members.map((m) {
    final cleanName = m.fullName.replaceAll('*', '').trim();
    final details = <String>[
      if (m.matricula.trim().isNotEmpty)
        'Matrícula: ${m.matricula.trim().replaceAll('*', '')}',
      if (m.semester.trim().isNotEmpty) 'Semestre: ${m.semester.trim()}°',
      if (m.group.trim().isNotEmpty)
        'Grupo: ${m.group.trim().replaceAll('*', '')}',
      if (m.email.trim().isNotEmpty) m.email.trim(),
    ].join(', ');
    return details.isEmpty ? '- $cleanName' : '- $cleanName ($details)';
  }).join('\n');

  final origTeam = project.team.trim().isNotEmpty
      ? 'Equipo ${project.team.trim().replaceAll('*', '')}'
      : project.ownerName.replaceAll('*', '');

  final letter = '''
TECNOLÓGICO DE ESTUDIOS SUPERIORES DEL ORIENTE DEL ESTADO DE MÉXICO
CONECTATEC IMPULSA
CARTA DE MOTIVOS PARA CONTINUIDAD DE PROYECTO

Fecha y hora de redacción: ${_formatFullSpanishDateTime(draftedAt)}
Proyecto solicitado: ${project.name.replaceAll('*', '')}
Asignatura y carrera de origen: ${project.subject.replaceAll('*', '')}, ${project.degree.replaceAll('*', '')}
Dirigido a: $origTeam y Comité Evaluador de ConectaTec Impulsa

Datos generales del equipo solicitante:
- Nombre del equipo: $safeTeam
- Carrera: $safeDegree
- Semestre y grupo: $safeSemester semestre, grupo $safeGroup
- Docente asesor: $safeAdvisor
- Periodo propuesto de desarrollo: del ${fmtImpulsaDate(startDate)} al ${fmtImpulsaDate(endDate)}

Estimados integrantes de $origTeam y Comité Evaluador de ConectaTec Impulsa:

Por medio de la presente, los integrantes del equipo "$safeTeam", estudiantes de la carrera de $safeDegree ($safeSemester semestre, grupo $safeGroup) del Tecnológico de Estudios Superiores del Oriente del Estado de México, bajo la asesoría académica de $safeAdvisor, nos dirigimos respetuosamente a ustedes para manifestar nuestro interés formal en recibir la donación y dar continuidad al proyecto "${project.name.replaceAll('*', '')}", durante el periodo comprendido del ${fmtImpulsaDate(startDate)} al ${fmtImpulsaDate(endDate)}.

El interés particular de nuestro equipo por asumir y fortalecer este proyecto en específico responde a la relevancia técnica y académica que representa dentro de nuestra formación profesional. $p1

Con el propósito de contribuir de manera significativa al mejoramiento y evolución de la propuesta, pondremos en práctica nuestros conocimientos y capacidades técnicas en cada etapa del desarrollo. $p2

Asimismo, consideramos que nuestro equipo debe formar parte de la continuidad de este proyecto debido a nuestro compromiso, organización y capacidad de trabajo colaborativo. $p3

Finalmente, entre las principales características y mejores habilidades que distinguen a los integrantes de nuestro equipo para alcanzar los objetivos planteados destacan las siguientes: $p4

Sin más por el momento, agradecemos de antemano la atención y el tiempo brindado a la presente solicitud, reiterando nuestro compromiso académico, ético y profesional para innovar y consolidar el proyecto "${project.name.replaceAll('*', '')}". Quedamos a sus respetables órdenes.

Atentamente,
Equipo "$safeTeam"

Integrantes del equipo:
$membersBlock
''';

  return letter.replaceAll('*', '');
}

Future<void> showImpulsaRequestModal({
  required BuildContext context,
  required ImpulsaProject project,
  required String currentEmail,
  required String currentName,
}) async {
  impulsaModalOpenNotifier.value = true;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ImpulsaRequestDialog(
        project: project,
        currentEmail: currentEmail,
        currentName: currentName,
      ),
    );
  } finally {
    impulsaModalOpenNotifier.value = false;
  }
}

class _ImpulsaRequestDialog extends StatefulWidget {
  final ImpulsaProject project;
  final String currentEmail;
  final String currentName;

  const _ImpulsaRequestDialog({
    required this.project,
    required this.currentEmail,
    required this.currentName,
  });

  @override
  State<_ImpulsaRequestDialog> createState() => _ImpulsaRequestDialogState();
}

class _ImpulsaRequestDialogState extends State<_ImpulsaRequestDialog> {
  final _formKey = GlobalKey<FormState>();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final _teamNameCtrl = TextEditingController();
  final _advisorCtrl = TextEditingController();
  final _semesterCtrl = TextEditingController();
  final _groupCtrl = TextEditingController();
  String _selectedDegree = kImpulsaCareers.first;

  final _mNameCtrl = TextEditingController();
  final _mMatriculaCtrl = TextEditingController();
  final _mEmailCtrl = TextEditingController();
  final _mSemesterCtrl = TextEditingController();
  final _mGroupCtrl = TextEditingController();
  final List<ImpulsaApplicantMember> _applicantMembers = [];

  final _q1InterestCtrl = TextEditingController();
  final _q2ContributionCtrl = TextEditingController();
  final _q3TeamFitCtrl = TextEditingController();
  final _q4BestTraitsCtrl = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 90));
  late final DateTime _draftedAt;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _draftedAt = DateTime.now();
  }

  @override
  void dispose() {
    _teamNameCtrl.dispose();
    _advisorCtrl.dispose();
    _semesterCtrl.dispose();
    _groupCtrl.dispose();
    _mNameCtrl.dispose();
    _mMatriculaCtrl.dispose();
    _mEmailCtrl.dispose();
    _mSemesterCtrl.dispose();
    _mGroupCtrl.dispose();
    _q1InterestCtrl.dispose();
    _q2ContributionCtrl.dispose();
    _q3TeamFitCtrl.dispose();
    _q4BestTraitsCtrl.dispose();
    super.dispose();
  }

  int get _completedLetterSections {
    int count = 0;
    if (_q1InterestCtrl.text.trim().isNotEmpty) count++;
    if (_q2ContributionCtrl.text.trim().isNotEmpty) count++;
    if (_q3TeamFitCtrl.text.trim().isNotEmpty) count++;
    if (_q4BestTraitsCtrl.text.trim().isNotEmpty) count++;
    return count;
  }

  String _generateCurrentLetter(DateTime timestamp) {
    return buildFormattedMotivationLetter(
      project: widget.project,
      requesterName: widget.currentName,
      requesterEmail: widget.currentEmail,
      teamName: _teamNameCtrl.text,
      advisor: _advisorCtrl.text,
      semester: _semesterCtrl.text,
      group: _groupCtrl.text,
      degree: _selectedDegree,
      startDate: _startDate,
      endDate: _endDate,
      draftedAt: timestamp,
      members: _applicantMembers,
      q1ProjectInterest: _q1InterestCtrl.text,
      q2SkillContribution: _q2ContributionCtrl.text,
      q3WhyPartOfTeam: _q3TeamFitCtrl.text,
      q4BestCharacteristics: _q4BestTraitsCtrl.text,
    );
  }

  void _addApplicantMember() {
    final fullName = _mNameCtrl.text.trim();
    final matricula = _mMatriculaCtrl.text.trim().toUpperCase();
    final email = _mEmailCtrl.text.trim().toLowerCase();
    final semester = _mSemesterCtrl.text.trim().isNotEmpty
        ? _mSemesterCtrl.text.trim()
        : _semesterCtrl.text.trim();
    final group = _mGroupCtrl.text.trim().isNotEmpty
        ? _mGroupCtrl.text.trim()
        : _groupCtrl.text.trim();

    if (fullName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa el nombre completo del integrante.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _applicantMembers.add(
        ImpulsaApplicantMember(
          fullName: fullName,
          matricula: matricula,
          semester: semester,
          group: group,
          teamName: _teamNameCtrl.text.trim(),
          advisor: _advisorCtrl.text.trim(),
          email: email,
        ),
      );
      _mNameCtrl.clear();
      _mMatriculaCtrl.clear();
      _mEmailCtrl.clear();
      _mSemesterCtrl.clear();
      _mGroupCtrl.clear();
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 30));
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _submitRequest() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      final submittedAt = DateTime.now();
      final teamName = _teamNameCtrl.text.trim();
      final advisor = _advisorCtrl.text.trim();

      final membersToSave = _applicantMembers.isNotEmpty
          ? _applicantMembers
          .map(
            (m) => ImpulsaApplicantMember(
          fullName: m.fullName,
          matricula: m.matricula,
          semester: m.semester.isNotEmpty
              ? m.semester
              : _semesterCtrl.text.trim(),
          group: m.group.isNotEmpty ? m.group : _groupCtrl.text.trim(),
          teamName: teamName,
          advisor: advisor,
          email: m.email,
        ),
      )
          .toList()
          : [
        ImpulsaApplicantMember(
          fullName: widget.currentName.trim().isNotEmpty
              ? widget.currentName.trim()
              : widget.currentEmail,
          matricula: '',
          semester: _semesterCtrl.text.trim(),
          group: _groupCtrl.text.trim(),
          teamName: teamName,
          advisor: advisor,
          email: widget.currentEmail.toLowerCase().trim(),
        ),
      ];

      final formattedLetter = buildFormattedMotivationLetter(
        project: widget.project,
        requesterName: widget.currentName,
        requesterEmail: widget.currentEmail,
        teamName: teamName,
        advisor: advisor,
        semester: _semesterCtrl.text,
        group: _groupCtrl.text,
        degree: _selectedDegree,
        startDate: _startDate,
        endDate: _endDate,
        draftedAt: submittedAt,
        members: membersToSave,
        q1ProjectInterest: _q1InterestCtrl.text,
        q2SkillContribution: _q2ContributionCtrl.text,
        q3WhyPartOfTeam: _q3TeamFitCtrl.text,
        q4BestCharacteristics: _q4BestTraitsCtrl.text,
      );

      final votes = <String, String>{};
      for (final email in widget.project.memberEmails) {
        if (email.trim().isNotEmpty) {
          votes[email.toLowerCase().trim()] = 'pending';
        }
      }

      final requestId = DateTime.now().microsecondsSinceEpoch.toString();
      final letterLabel = 'Carta de motivos (${fmtImpulsaDate(submittedAt)})';

      final newRequest = ImpulsaRequest(
        id: requestId,
        requesterEmail: widget.currentEmail.toLowerCase().trim(),
        requesterName: widget.currentName,
        teamName: teamName,
        advisor: advisor,
        semester: _semesterCtrl.text.trim(),
        group: _groupCtrl.text.trim(),
        degree: _selectedDegree,
        start: _startDate,
        end: _endDate,
        motivationLetterFileName: letterLabel,
        motivationLetterContent: formattedLetter,
        motivationLetterIsBinary: false,
        applicantMembers: membersToSave,
        memberVotes: votes,
        status: 'pending',
        createdAt: submittedAt,
      );

      final updatedRequests = [...widget.project.requests, newRequest];

      await _db
          .collection('agora_impulsa_projects')
          .doc(widget.project.id)
          .update({
        'requests': updatedRequests.map((r) => r.toMap()).toList(),
      });

      final recipients = {...widget.project.memberEmails, 'admin'};
      for (final email in recipients) {
        if (email.trim().isEmpty) continue;
        await _db.collection('agora_impulsa_notifications').add(
          ImpulsaNotificationItem(
            id: '',
            targetEmail: email,
            type: 'request',
            projectId: widget.project.id,
            projectName: widget.project.name,
            title: 'Nueva solicitud para ${widget.project.name}',
            message:
            'El equipo "$teamName" envió su carta de motivos para continuar con "${widget.project.name}".',
            requestId: requestId,
            motivationLetterFileName: letterLabel,
            motivationLetterContent: formattedLetter,
          ).toMap(),
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud y Carta de Motivos enviadas correctamente'),
          backgroundColor: ImpulsaPalette.flagGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al enviar la solicitud: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);
    final completedCount = _completedLetterSections;
    final allSectionsReady = completedCount == 4;
    final letterPreviewText = _generateCurrentLetter(_draftedAt);

    return Dialog(
      backgroundColor: pal.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 740),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Solicitar Proyecto · ${widget.project.name}',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed:
                      _submitting ? null : () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: pal.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '1. Datos generales del equipo solicitante',
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _teamNameCtrl,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _dec(pal, 'Nombre del equipo'),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requerido'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _advisorCtrl,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _dec(pal, 'Asesor'),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requerido'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            SizedBox(
                              width: 130,
                              child: TextFormField(
                                controller: _semesterCtrl,
                                onChanged: (_) => setState(() {}),
                                keyboardType: TextInputType.number,
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _dec(pal, 'Semestre'),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requerido'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 140,
                              child: TextFormField(
                                controller: _groupCtrl,
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _dec(pal, 'Grupo'),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Requerido'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _selectedDegree,
                                isExpanded: true,
                                dropdownColor: pal.card,
                                style: TextStyle(
                                    color: pal.textPrimary, fontSize: 13.5),
                                decoration: _dec(pal, 'Carrera'),
                                items: kImpulsaCareers
                                    .map(
                                      (c) => DropdownMenuItem<String>(
                                    value: c,
                                    child: Text(
                                      c,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedDegree = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          '2. Integrantes del equipo (todos los miembros)',
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: pal.subCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: pal.border),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: TextField(
                                      controller: _mNameCtrl,
                                      style: TextStyle(
                                          color: pal.textPrimary, fontSize: 13),
                                      decoration: _dec(pal, 'Nombre completo',
                                          dense: true),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: _mMatriculaCtrl,
                                      style: TextStyle(
                                          color: pal.textPrimary, fontSize: 13),
                                      decoration:
                                      _dec(pal, 'Matrícula', dense: true),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: TextField(
                                      controller: _mEmailCtrl,
                                      style: TextStyle(
                                          color: pal.textPrimary, fontSize: 13),
                                      decoration: _dec(
                                          pal, 'Correo (notificación)',
                                          dense: true),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _mSemesterCtrl,
                                      style: TextStyle(
                                          color: pal.textPrimary, fontSize: 13),
                                      decoration:
                                      _dec(pal, 'Semestre', dense: true),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _mGroupCtrl,
                                      style: TextStyle(
                                          color: pal.textPrimary, fontSize: 13),
                                      decoration:
                                      _dec(pal, 'Grupo', dense: true),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  OutlinedButton.icon(
                                    onPressed: _addApplicantMember,
                                    icon: Icon(Icons.person_add_alt_1_rounded,
                                        size: 17, color: pal.primary),
                                    label: Text(
                                      '+ Agregar integrante',
                                      style: TextStyle(
                                        color: pal.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 12),
                                      side: BorderSide(color: pal.primary),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_applicantMembers.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: _applicantMembers
                                      .map(
                                        (m) => Chip(
                                      backgroundColor: pal.badgeBg,
                                      label: Text(
                                        m.matricula.isNotEmpty
                                            ? '${m.fullName} (${m.matricula})'
                                            : m.fullName,
                                        style: TextStyle(
                                          color: pal.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      onDeleted: () => setState(
                                            () => _applicantMembers.remove(m),
                                      ),
                                    ),
                                  )
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '3. Carta de Motivos (redacción por apartados)',
                                style: TextStyle(
                                  color: pal.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: allSectionsReady
                                    ? Colors.green.withValues(alpha: 0.14)
                                    : pal.badgeBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$completedCount / 4 apartados completados',
                                style: TextStyle(
                                  color: allSectionsReady
                                      ? Colors.green.shade700
                                      : pal.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Escribe directamente en cada contenedor; tus respuestas se integrarán automáticamente en formato de redacción formal.',
                          style: TextStyle(
                            color: pal.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildLetterQuestionContainer(
                          pal: pal,
                          index: 1,
                          question:
                          '¿Por qué te interesa tomar este proyecto en específico?',
                          hint: 'Redacta por qué elegiste este proyecto...',
                          controller: _q1InterestCtrl,
                        ),
                        const SizedBox(height: 10),
                        _buildLetterQuestionContainer(
                          pal: pal,
                          index: 2,
                          question:
                          '¿Cuál de tus habilidades puede contribuir al mejoramiento del proyecto?',
                          hint:
                          'Describe qué habilidad o conocimiento aportará mejoras al proyecto...',
                          controller: _q2ContributionCtrl,
                        ),
                        const SizedBox(height: 10),
                        _buildLetterQuestionContainer(
                          pal: pal,
                          index: 3,
                          question:
                          '¿Por qué crees que debes formar parte del equipo para este proyecto?',
                          hint:
                          'Explica por qué debes integrar el equipo de continuidad...',
                          controller: _q3TeamFitCtrl,
                        ),
                        const SizedBox(height: 10),
                        _buildLetterQuestionContainer(
                          pal: pal,
                          index: 4,
                          question:
                          '¿Cuáles son las características que consideras tus mejores habilidades?',
                          hint:
                          'Menciona tus mejores habilidades y características...',
                          controller: _q4BestTraitsCtrl,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: true),
                                icon: Icon(Icons.event_available_rounded,
                                    size: 17, color: pal.primary),
                                label: Text(
                                  'Inicio: ${fmtImpulsaDate(_startDate)}',
                                  style: TextStyle(
                                    color: pal.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                  const EdgeInsets.symmetric(vertical: 13),
                                  side: BorderSide(color: pal.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: false),
                                icon: Icon(Icons.event_busy_rounded,
                                    size: 17, color: pal.primary),
                                label: Text(
                                  'Entrega: ${fmtImpulsaDate(_endDate)}',
                                  style: TextStyle(
                                    color: pal.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                  const EdgeInsets.symmetric(vertical: 13),
                                  side: BorderSide(color: pal.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Icon(Icons.article_outlined,
                                size: 19, color: pal.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '4. Vista previa de la Carta de Motivos',
                                style: TextStyle(
                                  color: pal.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (allSectionsReady)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: pal.badgeBg,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: pal.primary),
                                ),
                                child: Text(
                                  'Carta completa',
                                  style: TextStyle(
                                    color: pal.primary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: pal.subCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                              allSectionsReady ? pal.primary : pal.border,
                              width: allSectionsReady ? 1.4 : 1.0,
                            ),
                          ),
                          child: completedCount == 0
                              ? Row(
                            children: [
                              Icon(Icons.edit_note_rounded,
                                  color: pal.textSecondary, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Llena los 4 apartados anteriores para generar automáticamente la vista previa de tu Carta de Motivos con los datos del proyecto y fecha de redacción.',
                                  style: TextStyle(
                                    color: pal.textSecondary,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          )
                              : SelectableText(
                            letterPreviewText,
                            style: TextStyle(
                              color: pal.textPrimary,
                              fontSize: 12.8,
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed:
                      _submitting ? null : () => Navigator.pop(context),
                      child: Text(
                        'Cancelar',
                        style: TextStyle(
                          color: pal.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ImpulsaPalette.flagGreen,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      onPressed: _submitting ? null : _submitRequest,
                      child: _submitting
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text(
                        'Enviar solicitud',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildLetterQuestionContainer({
    required ImpulsaPalette pal,
    required int index,
    required String question,
    required String hint,
    required TextEditingController controller,
  }) {
    final isFilled = controller.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.subCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFilled ? pal.primary.withValues(alpha: 0.55) : pal.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: isFilled ? pal.primary : pal.badgeBg,
                child: Text(
                  '$index',
                  style: TextStyle(
                    color: isFilled ? Colors.white : pal.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  question,
                  style: TextStyle(
                    color: pal.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: pal.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                color: pal.textSecondary.withValues(alpha: 0.7),
                fontSize: 12.5,
              ),
              filled: true,
              fillColor: pal.card,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: pal.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: pal.border),
              ),
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Este apartado de la carta es obligatorio'
                : null,
          ),
        ],
      ),
    );
  }

  InputDecoration _dec(
      ImpulsaPalette pal,
      String label, {
        bool dense = false,
      }) =>
      InputDecoration(
        labelText: label,
        isDense: dense,
        labelStyle: TextStyle(color: pal.textSecondary, fontSize: 13),
        filled: true,
        fillColor: pal.card,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: dense ? 10 : 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: pal.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: pal.border),
        ),
      );
}

Future<void> showImpulsaRequestReviewModal({
  required BuildContext context,
  required ImpulsaProject project,
  required ImpulsaRequest request,
  required String currentEmail,
  bool isAdmin = false,
}) async {
  impulsaModalOpenNotifier.value = true;
  try {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ImpulsaRequestReviewDialog(
        project: project,
        request: request,
        currentEmail: currentEmail,
        isAdmin: isAdmin,
      ),
    );
  } finally {
    impulsaModalOpenNotifier.value = false;
  }
}

class _ImpulsaRequestReviewDialog extends StatefulWidget {
  final ImpulsaProject project;
  final ImpulsaRequest request;
  final String currentEmail;
  final bool isAdmin;

  const _ImpulsaRequestReviewDialog({
    required this.project,
    required this.request,
    required this.currentEmail,
    required this.isAdmin,
  });

  @override
  State<_ImpulsaRequestReviewDialog> createState() =>
      _ImpulsaRequestReviewDialogState();
}

class _ImpulsaRequestReviewDialogState
    extends State<_ImpulsaRequestReviewDialog> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  bool _processing = false;

  Future<void> _voteOnRequest(String vote) async {
    setState(() => _processing = true);
    try {
      final normalizedEmail = widget.currentEmail.toLowerCase().trim();
      final updatedRequests = widget.project.requests.map((r) {
        if (r.id != widget.request.id) return r;

        final updatedVotes = Map<String, String>.from(r.memberVotes);
        updatedVotes[normalizedEmail] = vote;
        r.memberVotes = updatedVotes;

        if (vote == 'reject') {
          r.status = 'rejected';
        } else if (r.isUnanimouslyAccepted) {
          r.status = 'approved_by_team';
        }
        return r;
      }).toList();

      await _db
          .collection('agora_impulsa_projects')
          .doc(widget.project.id)
          .update({
        'requests': updatedRequests.map((r) => r.toMap()).toList(),
      });

      final updatedReq =
      updatedRequests.firstWhere((r) => r.id == widget.request.id);

      if (vote == 'reject') {
        await _db.collection('agora_impulsa_notifications').add(
          ImpulsaNotificationItem(
            id: '',
            targetEmail: widget.request.requesterEmail,
            type: 'request',
            projectId: widget.project.id,
            projectName: widget.project.name,
            title: 'Solicitud rechazada · ${widget.project.name}',
            message:
            'El equipo de "${widget.project.name}" rechazó la solicitud del equipo "${widget.request.teamName}".',
            requestId: widget.request.id,
          ).toMap(),
        );
      } else if (updatedReq.isUnanimouslyAccepted) {
        await _db.collection('agora_impulsa_notifications').add(
          ImpulsaNotificationItem(
            id: '',
            targetEmail: 'admin',
            type: 'request',
            projectId: widget.project.id,
            projectName: widget.project.name,
            title: 'Solicitud aprobada por equipo · ${widget.project.name}',
            message:
            'Todos los integrantes aceptaron la carta de motivos del equipo "${widget.request.teamName}".',
            requestId: widget.request.id,
            motivationLetterFileName:
            widget.request.motivationLetterFileName,
            motivationLetterContent: widget.request.motivationLetterContent,
          ).toMap(),
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vote == 'accept'
                ? 'Has aceptado la carta de motivos'
                : 'Has rechazado la solicitud',
          ),
          backgroundColor:
          vote == 'accept' ? ImpulsaPalette.flagGreen : Colors.redAccent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al registrar voto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _finalizeDonationByAdmin() async {
    setState(() => _processing = true);
    try {
      final newMembers = widget.request.applicantMembers
          .map(
            (m) => ImpulsaMember(
          name: m.fullName,
          email:
          m.email.isNotEmpty ? m.email : widget.request.requesterEmail,
        ),
      )
          .toList();

      final donatedProject = widget.project.createDonatedProjectForApplicants(
        widget.request,
        newMembers,
      );

      final updatedRequests = widget.project.requests.map((r) {
        if (r.id == widget.request.id) {
          r.status = 'donated';
        }
        return r;
      }).toList();

      await _db.collection('agora_impulsa_projects').add(donatedProject.toMap());
      await _db
          .collection('agora_impulsa_projects')
          .doc(widget.project.id)
          .update({
        'status': 'donado',
        'donated': true,
        'published': false,
        'requests': updatedRequests.map((r) => r.toMap()).toList(),
      });

      for (final m in newMembers) {
        if (m.normalizedEmail.isEmpty) continue;
        await _db.collection('agora_impulsa_notifications').add(
          ImpulsaNotificationItem(
            id: '',
            targetEmail: m.normalizedEmail,
            type: 'donation_received',
            projectId: widget.project.id,
            projectName: widget.project.name,
            title: 'Proyecto liberado · ${widget.project.name}',
            message:
            'El proyecto "${widget.project.name}" ha sido asignado a tu equipo "${widget.request.teamName}".',
            motivationLetterFileName:
            widget.request.motivationLetterFileName,
            motivationLetterContent: widget.request.motivationLetterContent,
          ).toMap(),
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Donación aprobada y proyecto transferido'),
          backgroundColor: ImpulsaPalette.flagGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al aprobar donación: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);
    final req = widget.request;
    final normalizedEmail = widget.currentEmail.toLowerCase().trim();
    final isProjectMember =
    widget.project.memberEmails.contains(normalizedEmail);
    final myVote = req.memberVotes[normalizedEmail] ?? 'pending';
    final canVote = isProjectMember &&
        myVote == 'pending' &&
        req.status == 'pending' &&
        !widget.project.isDonated;
    final canAdminDonate = widget.isAdmin &&
        req.isUnanimouslyAccepted &&
        req.status != 'donated' &&
        !widget.project.isDonated;

    return Dialog(
      backgroundColor: pal.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 700),
        child: Padding(
          padding: const EdgeInsets.all(22),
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
                          'Carta de Motivos · ${widget.project.name}',
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Redactada el ${_formatFullSpanishDateTime(req.createdAt)}',
                          style: TextStyle(
                            color: pal.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copiar carta',
                    icon: Icon(Icons.copy_rounded, color: pal.primary),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: req.motivationLetterContent),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Carta copiada al portapapeles'),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Descargar carta (.txt)',
                    icon: Icon(Icons.download_rounded, color: pal.primary),
                    onPressed: () async {
                      final safeTeam =
                      req.teamName.trim().replaceAll(RegExp(r'\s+'), '_');
                      await downloadImpulsaFile(
                        fileName:
                        'Carta_Motivos_${safeTeam.isEmpty ? 'equipo' : safeTeam}.txt',
                        textContent: req.motivationLetterContent,
                      );
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: pal.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: pal.badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Equipo: ${req.teamName}',
                      style: TextStyle(
                          color: pal.primary, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Semestre: ${req.semester}° (${req.group})',
                      style: TextStyle(color: pal.textPrimary),
                    ),
                    Text(
                      'Asesor: ${req.advisor}',
                      style: TextStyle(color: pal.textPrimary),
                    ),
                    Text(
                      'Periodo: ${fmtImpulsaDate(req.start)} - ${fmtImpulsaDate(req.end)}',
                      style: TextStyle(color: pal.textPrimary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: pal.subCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pal.border),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      req.motivationLetterContent.trim().isEmpty
                          ? 'Sin contenido redactado en la carta de motivos.'
                          : req.motivationLetterContent.replaceAll('*', ''),
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontSize: 13.2,
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (canVote) ...[
                    OutlinedButton.icon(
                      onPressed:
                      _processing ? null : () => _voteOnRequest('reject'),
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.redAccent, size: 18),
                      label: const Text(
                        'Rechazar',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.redAccent),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ImpulsaPalette.flagGreen,
                      ),
                      onPressed:
                      _processing ? null : () => _voteOnRequest('accept'),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Aceptar carta'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (canAdminDonate) ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                      ),
                      onPressed: _processing ? null : _finalizeDonationByAdmin,
                      icon: const Icon(Icons.volunteer_activism_rounded,
                          size: 18),
                      label: const Text('Aprobar donación'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _cleanNotificationText(String raw) {
  return raw
      .replaceAll(
    RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]',
      unicode: true,
    ),
    '',
  )
      .replaceAll('*', '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
}

/// Modal de notificaciones de ConectaTec Impulsa
Future<void> showImpulsaNotificationsModal({
  required BuildContext context,
  required List<ImpulsaNotificationItem> notifications,
  String currentEmail = '',
  bool isAdmin = false,
  List<ImpulsaProject> allProjects = const [],
  void Function(ImpulsaProject project)? onOpenProject,
}) async {
  impulsaModalOpenNotifier.value = true;
  try {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ImpulsaNotificationsDialog(
        notifications: notifications,
        currentEmail: currentEmail,
        isAdmin: isAdmin,
        allProjects: allProjects,
        onOpenProject: onOpenProject,
      ),
    );
  } finally {
    impulsaModalOpenNotifier.value = false;
  }
}

class _ImpulsaNotificationsDialog extends StatefulWidget {
  final List<ImpulsaNotificationItem> notifications;
  final String currentEmail;
  final bool isAdmin;
  final List<ImpulsaProject> allProjects;
  final void Function(ImpulsaProject project)? onOpenProject;

  const _ImpulsaNotificationsDialog({
    required this.notifications,
    required this.currentEmail,
    required this.isAdmin,
    required this.allProjects,
    required this.onOpenProject,
  });

  @override
  State<_ImpulsaNotificationsDialog> createState() =>
      _ImpulsaNotificationsDialogState();
}

class _ImpulsaNotificationsDialogState
    extends State<_ImpulsaNotificationsDialog> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Set<String> _locallyReadIds = <String>{};

  /// 'all' | 'unread' | 'read'
  String _filter = 'all';

  bool _isRead(ImpulsaNotificationItem n) {
    return n.read || (n.id.isNotEmpty && _locallyReadIds.contains(n.id));
  }

  Future<void> _markAsRead(ImpulsaNotificationItem n) async {
    if (_isRead(n)) return;
    if (n.id.isNotEmpty) {
      setState(() => _locallyReadIds.add(n.id));
      await _db
          .collection('agora_impulsa_notifications')
          .doc(n.id)
          .update({'read': true});
    }
  }

  Future<void> _markAllAsRead() async {
    final unread = widget.notifications.where((n) => !_isRead(n)).toList();
    if (unread.isEmpty) return;

    setState(() {
      for (final n in unread) {
        if (n.id.isNotEmpty) _locallyReadIds.add(n.id);
      }
    });

    for (final n in unread) {
      if (n.id.isNotEmpty) {
        await _db
            .collection('agora_impulsa_notifications')
            .doc(n.id)
            .update({'read': true});
      }
    }
  }

  IconData _iconForType(String type) {
    switch (type.toLowerCase()) {
      case 'request':
        return Icons.rocket_launch_rounded;
      case 'donation_received':
        return Icons.emoji_events_rounded;
      default:
        return Icons.auto_awesome_rounded;
    }
  }

  String _tagForType(String type) {
    switch (type.toLowerCase()) {
      case 'request':
        return 'Solicitud de continuidad';
      case 'donation_received':
        return 'Proyecto asignado';
      default:
        return 'Aviso de comunidad';
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);
    final unreadCount = widget.notifications.where((n) => !_isRead(n)).length;
    final readCount = widget.notifications.length - unreadCount;

    final filtered = widget.notifications.where((n) {
      final read = _isRead(n);
      if (_filter == 'unread') return !read;
      if (_filter == 'read') return read;
      return true;
    }).toList();

    return Dialog(
      backgroundColor: pal.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 650),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 18),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(23)),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF691C32),
                    Color(0xFF83223E),
                    Color(0xFF470E1F),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.notifications_active_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Centro de Actividad',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              unreadCount > 0
                                  ? 'Tienes $unreadCount ${unreadCount == 1 ? 'aviso nuevo' : 'avisos nuevos'} esperando tu revisión'
                                  : 'Estás al día con todos tus proyectos',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (unreadCount > 0)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            backgroundColor:
                            Colors.white.withValues(alpha: 0.16),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _markAllAsRead,
                          icon: const Icon(Icons.done_all_rounded, size: 16),
                          label: const Text(
                            'Marcar todas revisadas',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Cerrar',
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildHeaderFilterChip(
                        keyVal: 'all',
                        label: 'Todas (${widget.notifications.length})',
                      ),
                      _buildHeaderFilterChip(
                        keyVal: 'unread',
                        label: 'Sin revisar ($unreadCount)',
                      ),
                      _buildHeaderFilterChip(
                        keyVal: 'read',
                        label: 'Revisadas ($readCount)',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: pal.badgeBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.notifications_off_outlined,
                          color: pal.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _filter == 'unread'
                            ? 'No tienes notificaciones pendientes por revisar'
                            : 'No hay notificaciones en esta sección',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Aquí aparecerán las solicitudes, votos y asignaciones de tus proyectos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: pal.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              )
                  : ListView.separated(
                padding: const EdgeInsets.all(18),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _buildNotificationCard(
                  pal: pal,
                  n: filtered[i],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderFilterChip({
    required String keyVal,
    required String label,
  }) {
    final selected = _filter == keyVal;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() => _filter = keyVal),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF691C32) : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard({
    required ImpulsaPalette pal,
    required ImpulsaNotificationItem n,
  }) {
    final isRead = _isRead(n);
    final cleanTitle = _cleanNotificationText(n.title);
    final cleanMessage = _cleanNotificationText(n.message);
    final hasLetter = (n.motivationLetterContent ?? '').trim().isNotEmpty;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: !isRead
            ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF691C32),
            Color(0xFF4F1324),
          ],
        )
            : null,
        color: isRead ? pal.subCard : null,
        border: Border.all(
          color: !isRead ? const Color(0xFF8C2543) : pal.border,
          width: !isRead ? 1.4 : 1.0,
        ),
        boxShadow: !isRead
            ? [
          BoxShadow(
            color: const Color(0xFF691C32).withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: !isRead
                      ? Colors.white.withValues(alpha: 0.16)
                      : pal.badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _iconForType(n.type),
                  size: 18,
                  color: !isRead ? Colors.white : pal.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _tagForType(n.type),
                      style: TextStyle(
                        color: !isRead
                            ? Colors.white.withValues(alpha: 0.85)
                            : pal.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!isRead)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE047),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.fiber_manual_record,
                              size: 8,
                              color: Color(0xFF691C32),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'SIN REVISAR',
                              style: TextStyle(
                                color: Color(0xFF691C32),
                                fontSize: 10.2,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: pal.badgeBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: pal.textSecondary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Revisada',
                              style: TextStyle(
                                color: pal.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                fmtImpulsaDate(n.createdAt),
                style: TextStyle(
                  color: !isRead
                      ? Colors.white.withValues(alpha: 0.78)
                      : pal.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            cleanTitle.isEmpty ? 'Actualización en ${n.projectName}' : cleanTitle,
            style: TextStyle(
              color: !isRead ? Colors.white : pal.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            cleanMessage,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: !isRead
                  ? Colors.white.withValues(alpha: 0.90)
                  : pal.textSecondary,
              fontSize: 12.8,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasLetter)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: !isRead ? Colors.white : pal.primary,
                    side: BorderSide(
                      color: !isRead
                          ? Colors.white.withValues(alpha: 0.65)
                          : pal.primary,
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  onPressed: () {
                    _markAsRead(n);
                    showDialog<void>(
                      context: context,
                      builder: (lCtx) => AlertDialog(
                        backgroundColor: pal.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        title: Text(
                          _cleanNotificationText(
                            n.motivationLetterFileName ?? 'Carta de motivos',
                          ),
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        content: SizedBox(
                          width: 620,
                          height: 400,
                          child: SingleChildScrollView(
                            child: SelectableText(
                              n.motivationLetterContent!.replaceAll('*', ''),
                              style: TextStyle(
                                color: pal.textPrimary,
                                fontSize: 13,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(lCtx),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.article_outlined, size: 16),
                  label: const Text(
                    'Ver carta de motivos',
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (n.projectId.isNotEmpty)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                    !isRead ? Colors.white : ImpulsaPalette.buttonGreen,
                    foregroundColor:
                    !isRead ? const Color(0xFF691C32) : Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  onPressed: () async {
                    await _markAsRead(n);
                    ImpulsaProject? target = widget.allProjects
                        .where((p) => p.id == n.projectId)
                        .cast<ImpulsaProject?>()
                        .firstWhere(
                          (p) => p != null,
                      orElse: () => null,
                    );
                    if (target == null) {
                      final snap = await _db
                          .collection('agora_impulsa_projects')
                          .doc(n.projectId)
                          .get();
                      if (snap.exists) {
                        target = ImpulsaProject.fromDoc(snap);
                      }
                    }
                    if (mounted) Navigator.pop(context);
                    if (target != null && widget.onOpenProject != null) {
                      widget.onOpenProject!(target);
                    }
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text(
                    'Explorar proyecto',
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              if (!isRead)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white.withValues(alpha: 0.9),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                  ),
                  onPressed: () => _markAsRead(n),
                  icon: const Icon(Icons.check_circle_outline_rounded,
                      size: 16),
                  label: const Text(
                    'Marcar revisada',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}