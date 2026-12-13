import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';
import 'impulsa_models.dart';
import 'impulsa_video_helper.dart';

class ImpulsaProjectFormResult {
  final ImpulsaProject project;
  final Uint8List? videoBytes;
  final String videoMimeType;
  final int videoDurationSec;
  final bool videoChanged;

  const ImpulsaProjectFormResult({
    required this.project,
    this.videoBytes,
    this.videoMimeType = 'video/mp4',
    this.videoDurationSec = 0,
    this.videoChanged = false,
  });
}

class ImpulsaCreateProjectPage extends StatefulWidget {
  final String ownerUid;
  final String ownerEmail;
  final String ownerName;
  final ImpulsaProject? existingProject;

  const ImpulsaCreateProjectPage({
    super.key,
    required this.ownerUid,
    required this.ownerEmail,
    required this.ownerName,
    this.existingProject,
  });

  @override
  State<ImpulsaCreateProjectPage> createState() =>
      _ImpulsaCreateProjectPageState();
}

class _ImpulsaCreateProjectPageState extends State<ImpulsaCreateProjectPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _professorCtrl;
  late final TextEditingController _semesterCtrl;
  late final TextEditingController _teamCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _videoUrlCtrl;
  final _techCtrl = TextEditingController();
  final _memberNameCtrl = TextEditingController();
  final _memberEmailCtrl = TextEditingController();

  late String _selectedDegree;
  late DateTime _startDate;
  late DateTime _endDate;
  late List<String> _technologies;
  late List<ImpulsaMember> _members;

  String? _previewImageBase64;
  Uint8List? _previewBytes;
  bool _compressingImage = false;

  int _videoSourceMode = 0;

  Uint8List? _videoPreviewBytes;
  String _videoMimeType = 'video/mp4';
  int _videoSizeKb = 0;
  int _videoDurationSec = 0;
  bool _loadingVideo = false;
  bool _cancelVideoProcessing = false;
  double _videoCompressProgress = 0.0;
  String _videoCompressStatus = '';
  bool _videoChanged = false;

  static const Color _vinoPrimary = Color(0xFF691C32);
  static const Color _vinoMid = Color(0xFF83223E);
  static const Color _vinoDark = Color(0xFF470E1F);

  bool get _isEditing => widget.existingProject != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProject;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _subjectCtrl = TextEditingController(text: p?.subject ?? '');
    _professorCtrl = TextEditingController(text: p?.professor ?? '');
    _semesterCtrl = TextEditingController(text: p?.semester ?? '');
    _teamCtrl = TextEditingController(text: p?.team ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _videoUrlCtrl = TextEditingController(text: p?.videoUrl ?? '');

    final initialDegree = p?.degree.trim() ?? '';
    _selectedDegree =
    initialDegree.isNotEmpty ? initialDegree : kImpulsaCareers.first;

    _startDate = p?.start ?? DateTime.now();
    _endDate = p?.end ?? DateTime.now().add(const Duration(days: 90));
    _technologies = List<String>.from(p?.technologies ?? const []);
    _members = p != null
        ? p.members
        .map((m) => ImpulsaMember(name: m.name, email: m.email))
        .toList()
        : [
      ImpulsaMember(
        name: widget.ownerName,
        email: widget.ownerEmail,
      ),
    ];
    _previewImageBase64 = p?.previewImageBase64;
    _previewBytes = p?.previewImageBytes;
    _videoDurationSec = p?.videoDurationSec ?? 0;

    if (p != null && p.hasVideoUrl) {
      _videoSourceMode = 1;
    } else if (p != null && p.id.isNotEmpty && p.hasVideo) {
      _videoSourceMode = 0;
      _loadExistingFullVideo(p.id);
    }
  }

  Future<void> _loadExistingFullVideo(String projectId) async {
    try {
      final stored = await ImpulsaFullVideoRepo.loadFullVideo(projectId);
      if (!mounted || stored == null || _videoChanged) return;
      setState(() {
        _videoPreviewBytes = stored.bytes;
        _videoMimeType = stored.mimeType;
        _videoSizeKb = stored.sizeKb;
        if (stored.durationSec > 0) {
          _videoDurationSec = stored.durationSec;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _cancelVideoProcessing = true;
    _nameCtrl.dispose();
    _subjectCtrl.dispose();
    _professorCtrl.dispose();
    _semesterCtrl.dispose();
    _teamCtrl.dispose();
    _descCtrl.dispose();
    _videoUrlCtrl.dispose();
    _techCtrl.dispose();
    _memberNameCtrl.dispose();
    _memberEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPreviewImage() async {
    final picked = await FilePicker.pickFiles(type: FileType.image);
    if (!mounted || picked.isEmpty) return;

    setState(() => _compressingImage = true);
    try {
      final rawBytes = await picked.first.readAsBytes();
      final compressedB64 = await compressImpulsaPreviewImage(rawBytes);
      if (!mounted) return;
      if (compressedB64 == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo comprimir la imagen. Elige una imagen más ligera (PNG/JPG).',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      setState(() {
        _previewImageBase64 = compressedB64;
        _previewBytes = base64Decode(compressedB64);
      });
    } finally {
      if (mounted) setState(() => _compressingImage = false);
    }
  }

  Future<void> _pickProjectVideo() async {
    final picked = await FilePicker.pickFiles(type: FileType.video);
    if (!mounted || picked.isEmpty) return;

    setState(() {
      _loadingVideo = true;
      _cancelVideoProcessing = false;
      _videoCompressProgress = 0.02;
      _videoCompressStatus = 'Leyendo archivo de video...';
    });

    try {
      final file = picked.first;
      final rawBytes = await file.readAsBytes();
      if (!mounted || _cancelVideoProcessing) return;

      final origMime = detectImpulsaVideoMimeType(file.name);
      final processed = await processImpulsaVideoOnWeb(
        rawBytes: rawBytes,
        originalMimeType: origMime,
        isCancelled: () => _cancelVideoProcessing || !mounted,
        onProgress: (progress, status) {
          if (!mounted || _cancelVideoProcessing) return;
          setState(() {
            _videoCompressProgress = progress;
            _videoCompressStatus = status;
          });
        },
      );

      if (!mounted || _cancelVideoProcessing) return;
      if (processed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo procesar ese video. Intenta con un archivo MP4 o WebM.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final sizeKb = (processed.bytes.length / 1024).ceil();
      setState(() {
        _videoPreviewBytes = processed.bytes;
        _videoMimeType = processed.mimeType;
        _videoSizeKb = sizeKb;
        _videoDurationSec = processed.durationSec;
        _videoUrlCtrl.clear();
        _videoChanged = true;
      });

      final sizeMb = (sizeKb / 1024).toStringAsFixed(1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            processed.wasTrimmed
                ? 'Video recortado automáticamente a 3:00 min y comprimido ($sizeMb MB) con audio.'
                : 'Video comprimido ($sizeMb MB) listo con audio.',
          ),
          backgroundColor: ImpulsaPalette.flagGreen,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loadingVideo = false;
          _videoCompressProgress = 0.0;
          _videoCompressStatus = '';
        });
      }
    }
  }

  void _addTechnology() {
    final tech = _techCtrl.text.trim();
    if (tech.isEmpty) return;
    if (!_technologies.any((t) => t.toLowerCase() == tech.toLowerCase())) {
      setState(() => _technologies.add(tech));
    }
    _techCtrl.clear();
  }

  void _addMember() {
    final name = _memberNameCtrl.text.trim();
    final email = _memberEmailCtrl.text.toLowerCase().trim();
    if (name.isEmpty || email.isEmpty) return;
    if (!_members.any((m) => m.normalizedEmail == email)) {
      setState(() => _members.add(ImpulsaMember(name: name, email: email)));
    }
    _memberNameCtrl.clear();
    _memberEmailCtrl.clear();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: _vinoPrimary,
              secondary: _vinoMid,
            ),
          ),
          child: child!,
        );
      },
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

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final existing = widget.existingProject;
    final String cleanUrl =
    _videoSourceMode == 1 ? _videoUrlCtrl.text.trim() : '';
    final bool hasUploadedFile = _videoSourceMode == 0 &&
        _videoPreviewBytes != null &&
        _videoPreviewBytes!.isNotEmpty;

    final bool shouldDeleteStoredFile =
        (existing?.hasVideo == true) && !hasUploadedFile;

    final result = ImpulsaProject(
      id: existing?.id ?? '',
      name: _nameCtrl.text.trim(),
      subject: _subjectCtrl.text.trim(),
      professor: _professorCtrl.text.trim(),
      semester: _semesterCtrl.text.trim(),
      degree: _selectedDegree,
      team: _teamCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      ownerUid: existing?.ownerUid ?? widget.ownerUid,
      ownerEmail: existing?.ownerEmail ?? widget.ownerEmail,
      ownerName: existing?.ownerName ?? widget.ownerName,
      start: _startDate,
      end: _endDate,
      createdAt: existing?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
      updatesCount: existing?.updatesCount ?? 1,
      technologies: _technologies,
      members: _members.isEmpty
          ? [
        ImpulsaMember(
          name: widget.ownerName,
          email: widget.ownerEmail,
        ),
      ]
          : _members,
      files: existing?.files ?? [],
      tasks: existing?.tasks ?? [],
      requests: existing?.requests ?? [],
      published: existing?.published ?? false,
      status: existing?.status ?? 'activo',
      inactivityWarningSentAt: existing?.inactivityWarningSentAt,
      inactivityDeadline: existing?.inactivityDeadline,
      availableForDonation: existing?.availableForDonation ?? false,
      receivedMotivationLetterName: existing?.receivedMotivationLetterName,
      receivedMotivationLetterContent:
      existing?.receivedMotivationLetterContent,
      previewImageBase64: _previewImageBase64,
      hasVideo: hasUploadedFile,
      videoDurationSec: hasUploadedFile ? _videoDurationSec : 0,
      videoUrl: cleanUrl.isEmpty ? null : cleanUrl,
    );

    Navigator.pop(
      context,
      ImpulsaProjectFormResult(
        project: result,
        videoBytes: hasUploadedFile ? _videoPreviewBytes : null,
        videoMimeType: _videoMimeType,
        videoDurationSec: hasUploadedFile ? _videoDurationSec : 0,
        videoChanged: _videoChanged || shouldDeleteStoredFile,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);
    final careerOptions = [
      ...kImpulsaCareers,
      if (!kImpulsaCareers.contains(_selectedDegree)) _selectedDegree,
    ];
    final parsedVideoUrl = parseImpulsaVideoUrl(_videoUrlCtrl.text);

    return Scaffold(
      backgroundColor: pal.bg,
      appBar: AppBar(
        backgroundColor: _vinoPrimary,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [_vinoDark, _vinoPrimary, _vinoMid],
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                _isEditing ? Icons.edit_note_rounded : Icons.add_box_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _isEditing ? 'Editar Proyecto' : 'Nuevo Proyecto',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
        actions: const [
          ThemeToggleButton(color: Colors.white),
          SizedBox(width: 10),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pal.isDark
                ? const [
              Color(0xFF1A0D12),
              Color(0xFF140B0E),
              Color(0xFF1A0E13),
            ]
                : const [
              Color(0xFFF3E2E7),
              Color(0xFFE9CED6),
              Color(0xFFF5E7EB),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Franja vino superior que conecta con la barra de navegación
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 115,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_vinoDark, _vinoPrimary, _vinoMid],
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                ),
              ),
            ),
            // Acento luminoso en el costado izquierdo
            Positioned(
              left: -110,
              top: 210,
              child: IgnorePointer(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _vinoMid.withValues(alpha: pal.isDark ? 0.22 : 0.16),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Acento luminoso en el costado derecho
            Positioned(
              right: -110,
              top: 430,
              child: IgnorePointer(
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        _vinoPrimary.withValues(
                            alpha: pal.isDark ? 0.24 : 0.16),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Contenido centrado del formulario
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tarjeta principal de presentación
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: pal.card,
                            border: Border.all(
                              color: _vinoMid.withValues(alpha: 0.45),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _vinoDark.withValues(alpha: 0.22),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [_vinoPrimary, _vinoMid],
                                  ),
                                  borderRadius: BorderRadius.circular(15),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                      _vinoPrimary.withValues(alpha: 0.35),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  _isEditing
                                      ? Icons.tune_rounded
                                      : Icons.rocket_launch_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isEditing
                                          ? 'Actualiza la identidad de tu proyecto'
                                          : 'Publica tu proyecto en ConectaTec Impulsa',
                                      style: TextStyle(
                                        color: pal.textPrimary,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Configura los datos académicos, portada multimedia, stack técnico y equipo.',
                                      style: TextStyle(
                                        color: pal.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Bloque 1: Información general
                        _FormSectionCard(
                          step: '1',
                          title: 'Información general y académica',
                          subtitle: 'Datos principales que verán otros equipos',
                          pal: pal,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _nameCtrl,
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _inputDec(
                                  pal,
                                  'Nombre del proyecto *',
                                  icon: Icons.folder_special_rounded,
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Ingresa el nombre del proyecto'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedDegree,
                                isExpanded: true,
                                dropdownColor: pal.card,
                                style: TextStyle(
                                    color: pal.textPrimary, fontSize: 14),
                                decoration: _inputDec(
                                  pal,
                                  'Carrera *',
                                  icon: Icons.school_rounded,
                                ),
                                items: careerOptions
                                    .map(
                                      (career) => DropdownMenuItem<String>(
                                    value: career,
                                    child: Text(
                                      career,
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
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _subjectCtrl,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Materia / Asignatura *',
                                        icon: Icons.menu_book_rounded,
                                      ),
                                      validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Ingresa la materia'
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 155,
                                    child: TextFormField(
                                      controller: _semesterCtrl,
                                      keyboardType: TextInputType.number,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Semestre *',
                                        icon:
                                        Icons.format_list_numbered_rounded,
                                      ),
                                      validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Requerido'
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _teamCtrl,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Nombre del equipo *',
                                        icon: Icons.groups_rounded,
                                      ),
                                      validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Ingresa el nombre del equipo'
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _professorCtrl,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Docente / Asesor *',
                                        icon: Icons.psychology_rounded,
                                      ),
                                      validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Ingresa el asesor'
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _descCtrl,
                                maxLines: 3,
                                style: TextStyle(color: pal.textPrimary),
                                decoration: _inputDec(
                                  pal,
                                  'Descripción del proyecto *',
                                  icon: Icons.notes_rounded,
                                ),
                                validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Describe brevemente el proyecto'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: _DateSelectorCard(
                                      label: 'Fecha de inicio',
                                      dateText: fmtImpulsaDate(_startDate),
                                      icon: Icons.event_available_rounded,
                                      pal: pal,
                                      onTap: () => _pickDate(isStart: true),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _DateSelectorCard(
                                      label: 'Fecha de cierre',
                                      dateText: fmtImpulsaDate(_endDate),
                                      icon: Icons.event_busy_rounded,
                                      pal: pal,
                                      onTap: () => _pickDate(isStart: false),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Bloque 2: Portada y Video
                        _FormSectionCard(
                          step: '2',
                          title: 'Portada y demostración en video',
                          subtitle:
                          'Haz que tu proyecto destaque visualmente en el catálogo',
                          pal: pal,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.photo_library_rounded,
                                      size: 16, color: pal.primary),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Portada del proyecto',
                                    style: TextStyle(
                                      color: pal.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_previewBytes != null) ...[
                                      Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 420),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: pal.isDark
                                                  ? const Color(0xFF140D10)
                                                  : const Color(0xFFF3EAED),
                                              borderRadius:
                                              BorderRadius.circular(14),
                                              border: Border.all(
                                                color: _vinoMid.withValues(
                                                    alpha: 0.45),
                                              ),
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                              BorderRadius.circular(13),
                                              child: AspectRatio(
                                                aspectRatio: 16 / 9,
                                                child: Image.memory(
                                                  _previewBytes!,
                                                  fit: BoxFit.contain,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 8,
                                      crossAxisAlignment:
                                      WrapCrossAlignment.center,
                                      children: [
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            side: BorderSide(
                                              color: _vinoMid.withValues(
                                                  alpha: 0.6),
                                            ),
                                          ),
                                          onPressed: _compressingImage
                                              ? null
                                              : _pickPreviewImage,
                                          icon: _compressingImage
                                              ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child:
                                            CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                              : Icon(Icons.image_outlined,
                                              color: pal.primary),
                                          label: Text(
                                            _previewBytes == null
                                                ? 'Subir imagen de portada'
                                                : 'Cambiar imagen',
                                            style: TextStyle(
                                              color: pal.textPrimary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (_previewBytes != null)
                                          TextButton.icon(
                                            onPressed: () => setState(() {
                                              _previewImageBase64 = null;
                                              _previewBytes = null;
                                            }),
                                            icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.redAccent,
                                                size: 18),
                                            label: const Text(
                                              'Quitar imagen',
                                              style: TextStyle(
                                                  color: Colors.redAccent),
                                            ),
                                          ),
                                        Text(
                                          '',
                                          style: TextStyle(
                                            color: pal.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Icon(Icons.play_circle_fill_rounded,
                                      size: 16, color: pal.primary),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Video demostrativo',
                                    style: TextStyle(
                                      color: pal.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        ChoiceChip(
                                          selected: _videoSourceMode == 0,
                                          selectedColor: pal.badgeBg,
                                          side: BorderSide(
                                            color: _videoSourceMode == 0
                                                ? _vinoMid
                                                : pal.border,
                                          ),
                                          label: Text(
                                            'Subir archivo (máx. 3:00 min)',
                                            style: TextStyle(
                                              color: _videoSourceMode == 0
                                                  ? pal.primary
                                                  : pal.textPrimary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          avatar: Icon(
                                            Icons.upload_file_rounded,
                                            size: 17,
                                            color: _videoSourceMode == 0
                                                ? pal.primary
                                                : pal.textSecondary,
                                          ),
                                          onSelected: _loadingVideo
                                              ? null
                                              : (_) => setState(
                                                  () => _videoSourceMode = 0),
                                        ),
                                        ChoiceChip(
                                          selected: _videoSourceMode == 1,
                                          selectedColor: pal.badgeBg,
                                          side: BorderSide(
                                            color: _videoSourceMode == 1
                                                ? _vinoMid
                                                : pal.border,
                                          ),
                                          label: Text(
                                            'Pegar enlace (YouTube / Drive)',
                                            style: TextStyle(
                                              color: _videoSourceMode == 1
                                                  ? pal.primary
                                                  : pal.textPrimary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          avatar: Icon(
                                            Icons.link_rounded,
                                            size: 17,
                                            color: _videoSourceMode == 1
                                                ? pal.primary
                                                : pal.textSecondary,
                                          ),
                                          onSelected: _loadingVideo
                                              ? null
                                              : (_) => setState(
                                                  () => _videoSourceMode = 1),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    if (_videoSourceMode == 0) ...[
                                      if (_videoPreviewBytes != null &&
                                          _videoPreviewBytes!.isNotEmpty) ...[
                                        Center(
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 420),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0B1210),
                                                borderRadius:
                                                BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: _vinoMid.withValues(
                                                      alpha: 0.45),
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                BorderRadius.circular(13),
                                                child: AspectRatio(
                                                  aspectRatio: 16 / 9,
                                                  child: ImpulsaVideoPlayer(
                                                    videoBytes:
                                                    _videoPreviewBytes!,
                                                    mimeType: _videoMimeType,
                                                    viewId:
                                                    'form-file-${widget.existingProject?.id ?? 'new'}',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      if (_loadingVideo) ...[
                                        LinearProgressIndicator(
                                          value: _videoCompressProgress > 0
                                              ? _videoCompressProgress
                                              : null,
                                          color: pal.primary,
                                          backgroundColor: pal.border,
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _videoCompressStatus.isNotEmpty
                                                    ? _videoCompressStatus
                                                    : 'Procesando video...',
                                                style: TextStyle(
                                                  color: pal.primary,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            TextButton.icon(
                                              onPressed: () => setState(() =>
                                              _cancelVideoProcessing =
                                              true),
                                              icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 16,
                                                  color: Colors.redAccent),
                                              label: const Text(
                                                'Cancelar',
                                                style: TextStyle(
                                                    color: Colors.redAccent,
                                                    fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                      ],
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 8,
                                        crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                        children: [
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              side: BorderSide(
                                                color: _vinoMid.withValues(
                                                    alpha: 0.6),
                                              ),
                                            ),
                                            onPressed: _loadingVideo
                                                ? null
                                                : _pickProjectVideo,
                                            icon: _loadingVideo
                                                ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child:
                                              CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            )
                                                : Icon(Icons.video_call_rounded,
                                                color: pal.primary),
                                            label: Text(
                                              _loadingVideo
                                                  ? 'Procesando...'
                                                  : (_videoPreviewBytes == null
                                                  ? 'Subir video (MP4 / WebM)'
                                                  : 'Cambiar video'),
                                              style: TextStyle(
                                                color: pal.textPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (_videoPreviewBytes != null &&
                                              !_loadingVideo)
                                            TextButton.icon(
                                              onPressed: () => setState(() {
                                                _videoPreviewBytes = null;
                                                _videoSizeKb = 0;
                                                _videoDurationSec = 0;
                                                _videoChanged = true;
                                              }),
                                              icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: Colors.redAccent,
                                                  size: 18),
                                              label: const Text(
                                                'Quitar video',
                                                style: TextStyle(
                                                    color: Colors.redAccent),
                                              ),
                                            ),
                                          Text(
                                            _videoSizeKb > 0
                                                ? 'Listo (${(_videoSizeKb / 1024).toStringAsFixed(1)} MB) · con audio'
                                                : 'Si dura más de 3 min, se recorta y comprime automáticamente.',
                                            style: TextStyle(
                                              color: pal.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ] else ...[
                                      TextFormField(
                                        controller: _videoUrlCtrl,
                                        onChanged: (_) => setState(() {}),
                                        style:
                                        TextStyle(color: pal.textPrimary),
                                        decoration: InputDecoration(
                                          labelText:
                                          'Pega el enlace de YouTube, Google Drive, Vimeo o .mp4',
                                          hintText:
                                          'https://youtu.be/... o https://drive.google.com/file/d/...',
                                          labelStyle: TextStyle(
                                              color: pal.textSecondary),
                                          hintStyle: TextStyle(
                                            color: pal.textSecondary
                                                .withValues(alpha: 0.6),
                                            fontSize: 13,
                                          ),
                                          prefixIcon: Icon(
                                              Icons.ondemand_video_rounded,
                                              color: pal.primary),
                                          suffixIcon: _videoUrlCtrl.text
                                              .trim()
                                              .isNotEmpty
                                              ? IconButton(
                                            tooltip: 'Quitar enlace',
                                            icon: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.redAccent),
                                            onPressed: () => setState(
                                                    () => _videoUrlCtrl
                                                    .clear()),
                                          )
                                              : null,
                                          filled: true,
                                          fillColor: pal.card,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                            BorderRadius.circular(12),
                                            borderSide:
                                            BorderSide(color: pal.border),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                            BorderRadius.circular(12),
                                            borderSide:
                                            BorderSide(color: pal.border),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                            BorderRadius.circular(12),
                                            borderSide: const BorderSide(
                                                color: _vinoMid, width: 1.6),
                                          ),
                                        ),
                                        validator: (v) {
                                          if (_videoSourceMode != 1) return null;
                                          if (v == null || v.trim().isEmpty) {
                                            return null;
                                          }
                                          if (parseImpulsaVideoUrl(v) == null) {
                                            return 'Usa un enlace válido de YouTube, Google Drive, Vimeo o archivo .mp4';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Comparte un enlace público.',
                                        style: TextStyle(
                                          color: pal.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (parsedVideoUrl != null) ...[
                                        const SizedBox(height: 12),
                                        Center(
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 420),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF0B1210),
                                                borderRadius:
                                                BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: _vinoMid.withValues(
                                                      alpha: 0.45),
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                BorderRadius.circular(13),
                                                child: AspectRatio(
                                                  aspectRatio: 16 / 9,
                                                  child: ImpulsaVideoPlayer(
                                                    videoUrl: _videoUrlCtrl.text
                                                        .trim(),
                                                    viewId:
                                                    'form-url-${widget.existingProject?.id ?? 'new'}',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Bloque 3: Tecnologías
                        _FormSectionCard(
                          step: '3',
                          title: 'Tecnologías y herramientas',
                          subtitle: 'Etiqueta el stack técnico utilizado',
                          pal: pal,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _techCtrl,
                                      onSubmitted: (_) => _addTechnology(),
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        '',
                                        icon: Icons.memory_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _vinoPrimary,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 18, vertical: 15),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _addTechnology,
                                    icon:
                                    const Icon(Icons.add_rounded, size: 18),
                                    label: const Text(
                                      'Agregar',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                              if (_technologies.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _technologies
                                      .map(
                                        (t) => Chip(
                                      backgroundColor: pal.badgeBg,
                                      side: BorderSide(
                                        color: _vinoMid.withValues(
                                            alpha: 0.45),
                                      ),
                                      label: Text(
                                        t,
                                        style: TextStyle(
                                          color: pal.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      deleteIconColor: pal.primary,
                                      onDeleted: () => setState(
                                              () => _technologies.remove(t)),
                                    ),
                                  )
                                      .toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Bloque 4: Integrantes
                        _FormSectionCard(
                          step: '4',
                          title: 'Integrantes del equipo',
                          subtitle:
                          'Los miembros agregados podrán editar el proyecto y votar solicitudes',
                          pal: pal,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _memberNameCtrl,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Nombre completo',
                                        icon: Icons.person_outline_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: _memberEmailCtrl,
                                      style: TextStyle(color: pal.textPrimary),
                                      decoration: _inputDec(
                                        pal,
                                        'Correo electrónico',
                                        icon: Icons.alternate_email_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _vinoPrimary,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 18, vertical: 15),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    onPressed: _addMember,
                                    icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 18),
                                    label: const Text(
                                      'Añadir',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ..._members.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final m = entry.value;
                                final avatarColor = ImpulsaPalette.memberColors[
                                idx % ImpulsaPalette.memberColors.length];
                                final isLeader = idx == 0;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: pal.subCard,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: isLeader
                                          ? _vinoMid.withValues(alpha: 0.45)
                                          : pal.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 17,
                                        backgroundColor: avatarColor,
                                        child: Text(
                                          m.initials,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              m.name,
                                              style: TextStyle(
                                                color: pal.textPrimary,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            Text(
                                              m.normalizedEmail,
                                              style: TextStyle(
                                                color: pal.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isLeader
                                              ? pal.badgeBg
                                              : pal.card,
                                          borderRadius:
                                          BorderRadius.circular(20),
                                          border: Border.all(
                                            color: isLeader
                                                ? _vinoMid.withValues(
                                                alpha: 0.45)
                                                : pal.border,
                                          ),
                                        ),
                                        child: Text(
                                          isLeader ? 'Líder' : 'Integrante',
                                          style: TextStyle(
                                            color: isLeader
                                                ? pal.primary
                                                : pal.textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (_members.length > 1) ...[
                                        const SizedBox(width: 6),
                                        IconButton(
                                          icon: const Icon(Icons.close_rounded,
                                              color: Colors.redAccent,
                                              size: 18),
                                          onPressed: () => setState(
                                                  () => _members.remove(m)),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Barra de guardado final color vino
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 14),
                          decoration: BoxDecoration(
                            color: pal.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: _vinoMid.withValues(alpha: 0.45)),
                            boxShadow: [
                              BoxShadow(
                                color: _vinoPrimary.withValues(alpha: 0.12),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.verified_outlined,
                                  size: 18, color: pal.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${_members.length} integrante(s) · ${_technologies.length} tecnología(s)',
                                  style: TextStyle(
                                    color: pal.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'Cancelar',
                                  style: TextStyle(
                                    color: pal.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(13),
                                  gradient: const LinearGradient(
                                    colors: [_vinoPrimary, _vinoMid],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                      _vinoPrimary.withValues(alpha: 0.35),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                  onPressed: (_compressingImage || _loadingVideo)
                                      ? null
                                      : _submit,
                                  icon: const Icon(Icons.save_rounded),
                                  label: Text(
                                    _isEditing
                                        ? 'Guardar cambios'
                                        : 'Crear Proyecto',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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

  InputDecoration _inputDec(
      ImpulsaPalette pal,
      String label, {
        IconData? icon,
      }) =>
      InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: pal.textSecondary),
        prefixIcon:
        icon != null ? Icon(icon, color: pal.primary, size: 20) : null,
        filled: true,
        fillColor: pal.subCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: pal.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: pal.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _vinoMid, width: 1.6),
        ),
      );
}

class _FormSectionCard extends StatefulWidget {
  final String step;
  final String title;
  final String subtitle;
  final ImpulsaPalette pal;
  final Widget child;

  const _FormSectionCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.pal,
    required this.child,
  });

  @override
  State<_FormSectionCard> createState() => _FormSectionCardState();
}

class _FormSectionCardState extends State<_FormSectionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: pal.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _hovered
                ? const Color(0xFF83223E).withValues(alpha: 0.70)
                : const Color(0xFF83223E).withValues(alpha: 0.25),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF691C32)
                  .withValues(alpha: _hovered ? 0.16 : 0.08),
              blurRadius: _hovered ? 20 : 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF691C32)
                    .withValues(alpha: pal.isDark ? 0.22 : 0.10),
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(17)),
                border: Border(bottom: BorderSide(color: pal.border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF691C32), Color(0xFF8C2543)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      widget.step,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          widget.subtitle,
                          style: TextStyle(
                            color: pal.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}

class _DateSelectorCard extends StatefulWidget {
  final String label;
  final String dateText;
  final IconData icon;
  final ImpulsaPalette pal;
  final VoidCallback onTap;

  const _DateSelectorCard({
    required this.label,
    required this.dateText,
    required this.icon,
    required this.pal,
    required this.onTap,
  });

  @override
  State<_DateSelectorCard> createState() => _DateSelectorCardState();
}

class _DateSelectorCardState extends State<_DateSelectorCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: _hovered ? pal.badgeBg : pal.subCard,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: _hovered ? const Color(0xFF83223E) : pal.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: pal.badgeBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(widget.icon, color: pal.primary, size: 19),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.label,
                      style: TextStyle(
                        color: pal.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      widget.dateText,
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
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
}