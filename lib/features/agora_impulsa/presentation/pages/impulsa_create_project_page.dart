import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';
import 'impulsa_models.dart';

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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subjectCtrl.dispose();
    _professorCtrl.dispose();
    _semesterCtrl.dispose();
    _teamCtrl.dispose();
    _descCtrl.dispose();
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
    );

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);
    final careerOptions = [
      ...kImpulsaCareers,
      if (!kImpulsaCareers.contains(_selectedDegree)) _selectedDegree,
    ];

    return Scaffold(
      backgroundColor: pal.bg,
      appBar: AppBar(
        backgroundColor: pal.card,
        surfaceTintColor: pal.card,
        title: Text(
          _isEditing ? 'Editar Proyecto ✏️' : 'Comenzar Proyecto Nuevo 🚀',
          style: TextStyle(
            color: pal.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          ThemeToggleButton(color: pal.textPrimary),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: pal.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: pal.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Información general del proyecto',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nameCtrl,
                      style: TextStyle(color: pal.textPrimary),
                      decoration: _inputDec(pal, 'Nombre del proyecto *'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingresa el nombre del proyecto'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedDegree,
                      isExpanded: true,
                      dropdownColor: pal.card,
                      style: TextStyle(color: pal.textPrimary, fontSize: 14),
                      decoration: _inputDec(pal, 'Carrera *'),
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
                            decoration: _inputDec(pal, 'Materia / Asignatura *'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Ingresa la materia'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 140,
                          child: TextFormField(
                            controller: _semesterCtrl,
                            keyboardType: TextInputType.number,
                            style: TextStyle(color: pal.textPrimary),
                            decoration: _inputDec(pal, 'Semestre *'),
                            validator: (v) => (v == null || v.trim().isEmpty)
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
                            decoration: _inputDec(pal, 'Nombre del equipo *'),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Ingresa el nombre del equipo'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _professorCtrl,
                            style: TextStyle(color: pal.textPrimary),
                            decoration: _inputDec(pal, 'Docente / Asesor *'),
                            validator: (v) => (v == null || v.trim().isEmpty)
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
                      decoration: _inputDec(pal, 'Descripción del proyecto *'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Describe brevemente el proyecto'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickDate(isStart: true),
                            icon: Icon(Icons.event_available_rounded,
                                color: pal.primary, size: 18),
                            label: Text(
                              'Inicio: ${fmtImpulsaDate(_startDate)}',
                              style: TextStyle(color: pal.textPrimary),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: pal.border),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickDate(isStart: false),
                            icon: Icon(Icons.event_busy_rounded,
                                color: pal.primary, size: 18),
                            label: Text(
                              'Cierre: ${fmtImpulsaDate(_endDate)}',
                              style: TextStyle(color: pal.textPrimary),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: pal.border),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Vista previa del proyecto (imagen ligera)',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: pal.subCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: pal.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_previewBytes != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                _previewBytes!,
                                height: 150,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _compressingImage
                                    ? null
                                    : _pickPreviewImage,
                                icon: _compressingImage
                                    ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                                    : Icon(Icons.image_outlined,
                                    color: pal.primary),
                                label: Text(
                                  _previewBytes == null
                                      ? 'Subir imagen de vista previa'
                                      : 'Cambiar imagen',
                                  style: TextStyle(color: pal.textPrimary),
                                ),
                              ),
                              if (_previewBytes != null)
                                TextButton.icon(
                                  onPressed: () => setState(() {
                                    _previewImageBase64 = null;
                                    _previewBytes = null;
                                  }),
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: Colors.redAccent, size: 18),
                                  label: const Text(
                                    'Quitar imagen',
                                    style: TextStyle(color: Colors.redAccent),
                                  ),
                                ),
                              Text(
                                'Se comprime automáticamente para cargar rápido.',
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
                    const SizedBox(height: 20),
                    Text(
                      'Tecnologías utilizadas',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _techCtrl,
                            onSubmitted: (_) => _addTechnology(),
                            style: TextStyle(color: pal.textPrimary),
                            decoration: _inputDec(
                                pal, 'Ej. Flutter, Python, SQL, Arduino...'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: pal.primary),
                          onPressed: _addTechnology,
                          child: const Text('Agregar'),
                        ),
                      ],
                    ),
                    if (_technologies.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _technologies
                            .map(
                              (t) => Chip(
                            backgroundColor: pal.badgeBg,
                            label: Text(t,
                                style: TextStyle(color: pal.primary)),
                            onDeleted: () =>
                                setState(() => _technologies.remove(t)),
                          ),
                        )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Integrantes del equipo',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _memberNameCtrl,
                            style: TextStyle(color: pal.textPrimary),
                            decoration: _inputDec(pal, 'Nombre completo'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _memberEmailCtrl,
                            style: TextStyle(color: pal.textPrimary),
                            decoration: _inputDec(pal, 'Correo electrónico'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: pal.primary),
                          onPressed: _addMember,
                          child: const Text('Añadir'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ..._members.map(
                          (m) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 15,
                          backgroundColor: pal.badgeBg,
                          child: Text(
                            m.initials,
                            style: TextStyle(
                              color: pal.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(m.name,
                            style: TextStyle(color: pal.textPrimary)),
                        subtitle: Text(m.normalizedEmail,
                            style: TextStyle(color: pal.textSecondary)),
                        trailing: _members.length > 1
                            ? IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.redAccent, size: 18),
                          onPressed: () =>
                              setState(() => _members.remove(m)),
                        )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ImpulsaPalette.flagGreen,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 14),
                          ),
                          onPressed: _submit,
                          icon: const Icon(Icons.save_rounded),
                          label: Text(_isEditing
                              ? 'Guardar cambios'
                              : 'Crear Proyecto'),
                        ),
                      ],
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

  InputDecoration _inputDec(ImpulsaPalette pal, String label) =>
      InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: pal.textSecondary),
        filled: true,
        fillColor: pal.subCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: pal.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: pal.border),
        ),
      );
}