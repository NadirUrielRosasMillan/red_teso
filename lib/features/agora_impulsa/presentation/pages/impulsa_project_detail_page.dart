import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';
import 'impulsa_create_project_page.dart';
import 'impulsa_file_downloader.dart';
import 'impulsa_folder_picker.dart';
import 'impulsa_kanban_board.dart';
import 'impulsa_modals.dart';
import 'impulsa_models.dart';
import 'impulsa_video_helper.dart';

class ImpulsaProjectDetailPage extends StatefulWidget {
  final String projectId;
  final ImpulsaProject initialProject;
  final String currentUid;
  final String currentEmail;
  final String currentName;

  const ImpulsaProjectDetailPage({
    super.key,
    required this.projectId,
    required this.initialProject,
    required this.currentUid,
    required this.currentEmail,
    required this.currentName,
  });

  @override
  State<ImpulsaProjectDetailPage> createState() =>
      _ImpulsaProjectDetailPageState();
}

class _ImpulsaProjectDetailPageState extends State<ImpulsaProjectDetailPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  int _activeView = 0;
  String _fileSearch = '';
  String _currentFolderPath = '';
  String? _selectedFilePath;

  ImpulsaStoredVideo? _fullVideo;
  bool _loadingFullVideo = false;
  bool _triedLoadingVideo = false;

  static const Color _vinoPrimary = Color(0xFF691C32);
  static const Color _vinoMid = Color(0xFF83223E);
  static const Color _vinoDark = Color(0xFF470E1F);

  @override
  void initState() {
    super.initState();
    if (widget.initialProject.hasVideo && !widget.initialProject.hasVideoUrl) {
      _loadFullVideo();
    }
  }

  Future<void> _loadFullVideo() async {
    if (_loadingFullVideo) return;
    _triedLoadingVideo = true;
    setState(() => _loadingFullVideo = true);
    try {
      final video = await ImpulsaFullVideoRepo.loadFullVideo(widget.projectId);
      if (!mounted) return;
      setState(() {
        _fullVideo = video;
        _loadingFullVideo = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingFullVideo = false);
    }
  }

  bool _isEditable(ImpulsaProject p) {
    if (widget.currentUid.isNotEmpty && p.ownerUid == widget.currentUid) {
      return true;
    }
    return p.ownerEmail == widget.currentEmail ||
        p.memberEmails.contains(widget.currentEmail);
  }

  bool _isBinaryFileName(String fileName) {
    final lower = fileName.toLowerCase();
    const binaryExts = [
      '.zip',
      '.rar',
      '.7z',
      '.png',
      '.jpg',
      '.jpeg',
      '.gif',
      '.webp',
      '.ico',
      '.pdf',
      '.woff',
      '.woff2',
      '.ttf',
      '.eot',
      '.mp4',
      '.mp3',
    ];
    return binaryExts.any(lower.endsWith);
  }

  Future<void> _downloadFile(String fileName, String content) async {
    final ok = await downloadImpulsaFile(
      fileName: fileName,
      textContent: content,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Descargando "$fileName"...'
              : 'La descarga directa solo está disponible en la versión Web.',
        ),
        backgroundColor: ok ? ImpulsaPalette.flagGreen : Colors.orange,
      ),
    );
  }

  Future<void> _downloadFullProjectFolder(ImpulsaProject p) async {
    if (p.files.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este proyecto aún no tiene archivos cargados.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final safeFolder = p.name
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    final rootName = safeFolder.isEmpty ? 'proyecto' : safeFolder;

    final filesByPath = <String, String>{};
    for (final f in p.files) {
      final rel = f.path.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
      filesByPath['$rootName/$rel'] = f.content;
    }

    final ok = await downloadImpulsaZip(
      zipFileName: '$rootName.zip',
      filesByPath: filesByPath,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Descargando "$rootName.zip" (${p.files.length} archivos)...'
              : 'La descarga de carpetas solo está disponible en la versión Web.',
        ),
        backgroundColor: ok ? ImpulsaPalette.flagGreen : Colors.orange,
      ),
    );
  }

  Future<void> _updateProject(
      ImpulsaProject p, {
        bool registerMovement = false,
        String? feedback,
      }) async {
    if (registerMovement) {
      await ImpulsaLifecycleService.registerProjectMovement(p);
    } else {
      p.updatedAt = DateTime.now();
      await _db
          .collection('agora_impulsa_projects')
          .doc(widget.projectId)
          .update(p.toMap());
    }

    if (feedback != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(feedback),
          backgroundColor: ImpulsaPalette.flagGreen,
        ),
      );
    }
  }

  Future<void> _editProjectInfo(ImpulsaProject project) async {
    final formResult = await Navigator.push<ImpulsaProjectFormResult>(
      context,
      MaterialPageRoute(
        builder: (_) => ImpulsaCreateProjectPage(
          ownerUid: widget.currentUid,
          ownerEmail: widget.currentEmail,
          ownerName: widget.currentName,
          existingProject: project,
        ),
      ),
    );
    if (!mounted || formResult == null) return;

    if (formResult.videoChanged) {
      try {
        if (formResult.videoBytes != null &&
            formResult.videoBytes!.isNotEmpty) {
          await ImpulsaFullVideoRepo.saveFullVideo(
            projectId: widget.projectId,
            videoBytes: formResult.videoBytes!,
            mimeType: formResult.videoMimeType,
            durationSec: formResult.videoDurationSec,
          );
          if (mounted) {
            setState(() {
              _fullVideo = ImpulsaStoredVideo(
                bytes: formResult.videoBytes!,
                mimeType: formResult.videoMimeType,
                sizeKb: (formResult.videoBytes!.length / 1024).ceil(),
                durationSec: formResult.videoDurationSec,
              );
              _loadingFullVideo = false;
              _triedLoadingVideo = true;
            });
          }
        } else {
          await ImpulsaFullVideoRepo.deleteFullVideo(widget.projectId);
          if (mounted) {
            setState(() {
              _fullVideo = null;
              _loadingFullVideo = false;
              _triedLoadingVideo = true;
            });
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al guardar el video: $e'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    }

    await _updateProject(
      formResult.project,
      registerMovement: true,
      feedback: 'Información del proyecto actualizada',
    );
  }

  Future<void> _confirmAndDeleteProject(
      ImpulsaProject project,
      ImpulsaPalette pal,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Eliminar proyecto',
          style: TextStyle(
            color: pal.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          '¿Estás seguro de eliminar "${project.name}"? Esta acción eliminará el repositorio, sus archivos y su tablero de forma permanente.',
          style: TextStyle(color: pal.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: const Text('Sí, eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _db
          .collection('agora_impulsa_projects')
          .doc(widget.projectId)
          .delete();
      await ImpulsaFullVideoRepo.deleteFullVideo(widget.projectId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Proyecto "${project.name}" eliminado'),
          backgroundColor: Colors.redAccent,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al eliminar proyecto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _uploadOrReplaceCode(ImpulsaProject p) async {
    final selectedFiles = await FilePicker.pickFiles();
    if (!mounted || selectedFiles.isEmpty) return;

    const int maxCompressedBytesPerFile = 280 * 1024;
    final prefix = _currentFolderPath.isEmpty ? '' : '$_currentFolderPath/';

    for (final file in selectedFiles) {
      final bytes = await file.readAsBytes();
      final isBin = _isBinaryFileName(file.name);
      final targetPath = '$prefix${file.name}';
      final plainContent = isBin
          ? '// Archivo binario: $targetPath (${bytes.length} bytes)'
          : utf8.decode(bytes, allowMalformed: true);

      final compressedSize = isBin
          ? plainContent.length
          : ImpulsaCodeCompressor.compress(plainContent).length;

      if (compressedSize > maxCompressedBytesPerFile) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '"${file.name}" es demasiado grande incluso comprimido. Súbelo en partes.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final newFile = ImpulsaFile(
        path: targetPath,
        content: plainContent,
        isBinary: isBin,
      );
      p.files.removeWhere((existing) => existing.path == newFile.path);
      p.files.add(newFile);
      _selectedFilePath = newFile.path;
    }

    p.files.sort((a, b) => a.path.compareTo(b.path));

    await _updateProject(
      p,
      registerMovement: true,
      feedback: p.availableForDonation
          ? 'Código comprimido y actualizado · Marcado como "Disponible para donación"'
          : 'Código comprimido y actualizado en el repositorio',
    );
  }

  Future<void> _uploadFolder(ImpulsaProject p) async {
    final folderFiles = await pickImpulsaFolder();
    if (!mounted || folderFiles.isEmpty) return;

    const int maxCompressedBytesPerFile = 280 * 1024;
    const int maxTotalProjectBytes = 850 * 1024;
    int addedCount = 0;
    int skippedCount = 0;

    for (final item in folderFiles) {
      final isBin = _isBinaryFileName(item.relativePath);
      final plainContent = isBin
          ? '// Archivo binario: ${item.relativePath} (${item.bytes.length} bytes)'
          : utf8.decode(item.bytes, allowMalformed: true);

      final compressedSize = isBin
          ? plainContent.length
          : ImpulsaCodeCompressor.compress(plainContent).length;

      if (compressedSize > maxCompressedBytesPerFile) {
        skippedCount++;
        continue;
      }

      final newFile = ImpulsaFile(
        path: item.relativePath,
        content: plainContent,
        isBinary: isBin,
      );
      p.files.removeWhere((existing) => existing.path == newFile.path);
      p.files.add(newFile);
      addedCount++;
    }

    final totalStoredSize = p.files.fold<int>(
      0,
          (acc, f) =>
      acc +
          (f.isBinary
              ? f.content.length
              : ImpulsaCodeCompressor.compress(f.content).length),
    );

    if (totalStoredSize > maxTotalProjectBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La carpeta supera el límite de Firestore (850 KB comprimidos). Sube solo las carpetas de código (ej. src).',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    p.files.sort((a, b) => a.path.compareTo(b.path));
    setState(() => _currentFolderPath = '');

    await _updateProject(
      p,
      registerMovement: true,
      feedback: skippedCount > 0
          ? 'Carpeta subida: $addedCount archivo(s) comprimidos ($skippedCount omitidos por tamaño)'
          : 'Carpeta subida: $addedCount archivo(s) comprimidos en el repositorio',
    );
  }

  Future<void> _editSelectedFile(ImpulsaProject p, ImpulsaFile file) async {
    final ctrl = TextEditingController(text: file.content);
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.card,
        title: Text('Editar ${file.name}',
            style: TextStyle(color: pal.textPrimary)),
        content: SizedBox(
          width: 680,
          height: 360,
          child: TextField(
            controller: ctrl,
            maxLines: null,
            expands: true,
            style: TextStyle(
              color: pal.textPrimary,
              fontFamily: 'monospace',
              fontSize: 13,
            ),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _vinoPrimary),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Guardar cambios'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (saved != null) {
      file.content = saved;
      file.updatedAt = DateTime.now();
      await _updateProject(
        p,
        registerMovement: true,
        feedback: 'Cambios guardados en ${file.name}',
      );
    }
  }

  void _openImageLightbox(Uint8List imageBytes, String projectName) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF140B0E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
                  gradient: LinearGradient(
                    colors: [_vinoPrimary, _vinoDark],
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.image_rounded,
                        color: Colors.white, size: 19),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Portada · $projectName',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon:
                      const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      imageBytes,
                      fit: BoxFit.contain,
                    ),
                  ),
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
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    return StreamBuilder<DocumentSnapshot>(
      stream: _db
          .collection('agora_impulsa_projects')
          .doc(widget.projectId)
          .snapshots(),
      builder: (context, snapshot) {
        final project = (snapshot.hasData && snapshot.data!.exists)
            ? ImpulsaProject.fromDoc(snapshot.data!)
            : widget.initialProject;
        final editable = _isEditable(project);

        if (project.hasVideo &&
            !project.hasVideoUrl &&
            _fullVideo == null &&
            !_loadingFullVideo &&
            !_triedLoadingVideo) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadFullVideo();
          });
        } else if ((!project.hasVideo || project.hasVideoUrl) &&
            _fullVideo != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _fullVideo = null);
          });
        }

        final int pendingRequestsCount = project.isDonated
            ? 0
            : project.requests.where((r) => r.status == 'pending').length;

        return Scaffold(
          backgroundColor: pal.bg,
          appBar: AppBar(
            backgroundColor: pal.card,
            surfaceTintColor: pal.card,
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(2),
              child: Container(
                height: 2,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_vinoPrimary, _vinoMid, Colors.transparent],
                  ),
                ),
              ),
            ),
            title: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _vinoPrimary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _vinoMid.withValues(alpha: 0.6),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    project.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: pal.textPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 19,
                    ),
                  ),
                ),
                if (project.status == 'solicitado') ...[
                  const SizedBox(width: 10),
                  _headerBadge('Solicitado', const Color(0xFF0284C7)),
                ] else if (project.status == 'donado') ...[
                  const SizedBox(width: 10),
                  _headerBadge('Donado', const Color(0xFFD97706)),
                ] else if (project.availableForDonation) ...[
                  const SizedBox(width: 10),
                  _headerBadge('Disponible para donación', pal.primary),
                ],
              ],
            ),
            actions: [
              ThemeToggleButton(color: pal.textPrimary),
              const SizedBox(width: 8),
            ],
          ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    child: _activeView == 1
                        ? KeyedSubtree(
                      key: const ValueKey('view_kanban'),
                      child: ImpulsaKanbanBoardView(
                        project: project,
                        editable: editable,
                        currentMemberEmail: widget.currentEmail,
                        onSaveProject: () => _updateProject(
                          project,
                          registerMovement: true,
                        ),
                      ),
                    )
                        : _activeView == 2
                        ? KeyedSubtree(
                      key: const ValueKey('view_requests'),
                      child: _buildProjectRequestsView(project, pal),
                    )
                        : KeyedSubtree(
                      key: const ValueKey('view_details'),
                      child: _buildPanel3DetailsAndCode(
                        project,
                        editable,
                        pal,
                      ),
                    ),
                  ),
                ),
              ),
              if (editable)
                Container(
                  width: 240,
                  margin: const EdgeInsets.fromLTRB(0, 20, 20, 20),
                  decoration: BoxDecoration(
                    color: pal.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _vinoMid.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _vinoPrimary.withValues(alpha: 0.12),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: const BoxDecoration(
                          borderRadius:
                          BorderRadius.vertical(top: Radius.circular(17)),
                          gradient: LinearGradient(
                            colors: [_vinoPrimary, _vinoDark],
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.dashboard_customize_rounded,
                                size: 15, color: Colors.white),
                            SizedBox(width: 8),
                            Text(
                              'PANEL DE ACCIONES',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _AnimatedActionTile(
                              pal: pal,
                              label: _activeView == 1
                                  ? 'Ver ficha y código'
                                  : 'Tablero Kanban',
                              icon: _activeView == 1
                                  ? Icons.description_outlined
                                  : Icons.view_kanban_rounded,
                              active: _activeView == 1,
                              onTap: () => setState(
                                    () => _activeView = _activeView == 1 ? 0 : 1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _AnimatedActionTile(
                              pal: pal,
                              label: 'Editar proyecto',
                              icon: Icons.edit_rounded,
                              active: false,
                              onTap: () => _editProjectInfo(project),
                            ),
                            const SizedBox(height: 8),
                            if (!project.isRequested && !project.isDonated) ...[
                              _AnimatedActionTile(
                                pal: pal,
                                label: project.published
                                    ? 'Ocultar de red'
                                    : 'Publicar en red',
                                icon: project.published
                                    ? Icons.visibility_off_outlined
                                    : Icons.public_rounded,
                                active: project.published,
                                onTap: () async {
                                  project.published = !project.published;
                                  await _updateProject(
                                    project,
                                    feedback: project.published
                                        ? 'Proyecto publicado en Red de Proyectos'
                                        : 'Proyecto retirado de la red pública',
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                            _AnimatedActionTile(
                              pal: pal,
                              label: 'Solicitudes',
                              badgeCount: pendingRequestsCount,
                              icon: Icons.mark_email_unread_outlined,
                              active: _activeView == 2,
                              onTap: () => setState(
                                    () => _activeView = _activeView == 2 ? 0 : 2,
                              ),
                            ),
                            Divider(color: pal.border, height: 22),
                            _AnimatedActionTile(
                              pal: pal,
                              label: 'Eliminar proyecto',
                              icon: Icons.delete_outline_rounded,
                              active: false,
                              isDestructive: true,
                              onTap: () =>
                                  _confirmAndDeleteProject(project, pal),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _headerBadge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: 0.22),
          blurRadius: 10,
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  void _navigateUpFolder() {
    if (_currentFolderPath.isEmpty) return;
    final idx = _currentFolderPath.lastIndexOf('/');
    setState(() {
      _currentFolderPath = idx == -1 ? '' : _currentFolderPath.substring(0, idx);
    });
  }

  Widget _buildFolderBreadcrumb(ImpulsaProject p, ImpulsaPalette pal) {
    final segments = _currentFolderPath.isEmpty
        ? const <String>[]
        : _currentFolderPath.split('/');

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: segments.isEmpty
              ? null
              : () => setState(() => _currentFolderPath = ''),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.folder_special_outlined,
                    size: 16, color: pal.primary),
                const SizedBox(width: 6),
                Text(
                  p.team.isNotEmpty ? p.team : p.name,
                  style: TextStyle(
                    color: segments.isEmpty ? pal.textPrimary : pal.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (int i = 0; i < segments.length; i++) ...[
          Text('/',
              style: TextStyle(
                  color: pal.textSecondary, fontWeight: FontWeight.w600)),
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: i == segments.length - 1
                ? null
                : () {
              final target = segments.sublist(0, i + 1).join('/');
              setState(() => _currentFolderPath = target);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                segments[i],
                style: TextStyle(
                  color: i == segments.length - 1
                      ? pal.textPrimary
                      : pal.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFramedCoverCard(
      Uint8List previewBytes,
      String projectName,
      ImpulsaPalette pal,
      ) {
    return Container(
      decoration: BoxDecoration(
        color: pal.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _vinoMid.withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _vinoPrimary.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _vinoPrimary.withValues(alpha: 0.10),
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: pal.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.photo_library_rounded,
                    size: 16, color: pal.primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Portada del proyecto',
                    style: TextStyle(
                      color: pal.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => _openImageLightbox(previewBytes, projectName),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_out_map_rounded,
                            size: 14, color: pal.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Ampliar',
                          style: TextStyle(
                            color: pal.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(15)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: InkWell(
                onTap: () => _openImageLightbox(previewBytes, projectName),
                child: Container(
                  color: pal.isDark
                      ? const Color(0xFF140D10)
                      : const Color(0xFFF3EAED),
                  alignment: Alignment.center,
                  child: Image.memory(
                    previewBytes,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFramedVideoCard(ImpulsaProject p, ImpulsaPalette pal) {
    return Container(
      decoration: BoxDecoration(
        color: pal.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _vinoMid.withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _vinoPrimary.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _vinoPrimary.withValues(alpha: 0.10),
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(15)),
              border: Border(bottom: BorderSide(color: pal.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.play_circle_fill_rounded,
                    size: 16, color: pal.primary),
                const SizedBox(width: 7),
                Text(
                  'Video demostrativo',
                  style: TextStyle(
                    color: pal.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(15)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _buildVideoInnerPlayer(p, pal),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoInnerPlayer(ImpulsaProject p, ImpulsaPalette pal) {
    return ValueListenableBuilder<bool>(
      valueListenable: impulsaModalOpenNotifier,
      builder: (context, isModalOpen, _) {
        if (isModalOpen) {
          return Container(
            color: const Color(0xFF0B1210),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.pause_circle_outline_rounded,
                  color: pal.primary,
                  size: 34,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Video pausado mientras se muestra la ventana',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        if (p.hasVideoUrl) {
          return Container(
            color: const Color(0xFF0B1210),
            child: ImpulsaVideoPlayer(
              videoUrl: p.videoUrl!,
              viewId: 'detail-url-${p.id}',
            ),
          );
        }

        if (_loadingFullVideo) {
          return Container(
            color: const Color(0xFF0B1210),
            alignment: Alignment.center,
            child: CircularProgressIndicator(color: pal.primary),
          );
        }

        if (_fullVideo != null) {
          return Container(
            color: const Color(0xFF0B1210),
            child: ImpulsaVideoPlayer(
              videoBytes: _fullVideo!.bytes,
              mimeType: _fullVideo!.mimeType,
              viewId: 'detail-file-${p.id}',
            ),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildPanel3DetailsAndCode(
      ImpulsaProject p,
      bool editable,
      ImpulsaPalette pal,
      ) {
    final isSearching = _fileSearch.trim().isNotEmpty;
    final matchingFiles = isSearching
        ? p.files
        .where(
            (f) => f.path.toLowerCase().contains(_fileSearch.toLowerCase()))
        .toList()
        : <ImpulsaFile>[];

    final subFoldersSet = <String>{};
    final directFiles = <ImpulsaFile>[];
    if (!isSearching) {
      final prefix = _currentFolderPath.isEmpty ? '' : '$_currentFolderPath/';
      for (final f in p.files) {
        final clean = f.path.replaceAll('\\', '/');
        if (prefix.isEmpty || clean.startsWith(prefix)) {
          final rest = clean.substring(prefix.length);
          if (rest.isEmpty) continue;
          final slashIdx = rest.indexOf('/');
          if (slashIdx != -1) {
            subFoldersSet.add(rest.substring(0, slashIdx));
          } else {
            directFiles.add(f);
          }
        }
      }
    }

    final sortedFolders = subFoldersSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    directFiles.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    ImpulsaFile? activeFile;
    if (_selectedFilePath != null) {
      for (final f in p.files) {
        if (f.path == _selectedFilePath) {
          activeFile = f;
          break;
        }
      }
    }
    if (activeFile == null) {
      if (isSearching && matchingFiles.isNotEmpty) {
        activeFile = matchingFiles.first;
      } else if (directFiles.isNotEmpty) {
        activeFile = directFiles.first;
      } else if (p.files.isNotEmpty) {
        activeFile = p.files.first;
      }
    }

    final previewBytes = p.previewImageBytes;
    final bool showsVideo =
        p.hasVideoUrl || _loadingFullVideo || _fullVideo != null;

    return ListView(
      children: [
        // 1. Hero Banner color vino con KPIs visuales
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_vinoPrimary, _vinoMid, _vinoDark],
            ),
            boxShadow: [
              BoxShadow(
                color: _vinoPrimary.withValues(alpha: 0.30),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.terminal_rounded,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            p.degree,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Equipo ${p.team} · ${p.subject} (${p.semester}° semestre)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _heroStatPill(
                    Icons.auto_graph_rounded,
                    'Avance: ${p.weightedProgressPercent}%',
                  ),
                  _heroStatPill(
                    Icons.folder_copy_outlined,
                    '${p.files.length} archivos',
                  ),
                  _heroStatPill(
                    Icons.task_alt_rounded,
                    '${p.tasks.length} tareas',
                  ),
                  _heroStatPill(
                    Icons.groups_rounded,
                    '${p.members.length} integrantes',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. Ficha Técnica, Multimedia y Equipo (Sección visual color vino)
        Container(
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _vinoMid.withValues(alpha: 0.30)),
            boxShadow: [
              BoxShadow(
                color: _vinoPrimary.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Encabezado con acento vino
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: _vinoPrimary.withValues(alpha: 0.07),
                  borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(19)),
                  border: Border(bottom: BorderSide(color: pal.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_vinoPrimary, _vinoMid],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_mosaic_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ficha técnica y presentación del proyecto',
                            style: TextStyle(
                              color: pal.textPrimary,
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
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
                    ),
                    if (editable)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _vinoPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: () => _editProjectInfo(p),
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text(
                          'Editar datos',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Galería de Portada y Video lado a lado (compactos 16:9, sin estirarse)
                    if (previewBytes != null || showsVideo) ...[
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final bool twoCols = previewBytes != null &&
                              showsVideo &&
                              constraints.maxWidth >= 680;
                          if (twoCols) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildFramedCoverCard(
                                    previewBytes,
                                    p.name,
                                    pal,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildFramedVideoCard(p, pal),
                                ),
                              ],
                            );
                          }
                          return Wrap(
                            spacing: 16,
                            runSpacing: 16,
                            children: [
                              if (previewBytes != null)
                                ConstrainedBox(
                                  constraints:
                                  const BoxConstraints(maxWidth: 420),
                                  child: _buildFramedCoverCard(
                                    previewBytes,
                                    p.name,
                                    pal,
                                  ),
                                ),
                              if (showsVideo)
                                ConstrainedBox(
                                  constraints:
                                  const BoxConstraints(maxWidth: 420),
                                  child: _buildFramedVideoCard(p, pal),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Descripción destacada con barra lateral vino
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: pal.subCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: pal.border),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 4,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [_vinoPrimary, _vinoMid],
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.notes_rounded,
                                          size: 16, color: pal.primary),
                                      const SizedBox(width: 6),
                                      Text(
                                        'DESCRIPCIÓN GENERAL',
                                        style: TextStyle(
                                          color: pal.primary,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11.5,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    p.description,
                                    style: TextStyle(
                                      color: pal.textPrimary,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Tecnologías utilizadas en chips color vino
                    if (p.technologies.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Icon(Icons.memory_rounded,
                              size: 16, color: pal.primary),
                          const SizedBox(width: 6),
                          Text(
                            'TECNOLOGÍAS Y HERRAMIENTAS',
                            style: TextStyle(
                              color: pal.textSecondary,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: p.technologies.map((tech) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: pal.badgeBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _vinoMid.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: _vinoMid,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  tech,
                                  style: TextStyle(
                                    color: pal.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Bento Grid: Datos Académicos + Autores en tarjetas visuales
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final bool wide = constraints.maxWidth >= 660;
                        final academicSection = _buildAcademicMetaCard(p, pal);
                        final membersSection = _buildAuthorsCard(p, pal);

                        if (wide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 11, child: academicSection),
                              const SizedBox(width: 16),
                              Expanded(flex: 10, child: membersSection),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            academicSection,
                            const SizedBox(height: 16),
                            membersSection,
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 20),
                    Divider(color: pal.border, height: 1),
                    const SizedBox(height: 16),

                    // Barra inferior de acciones con estilo vino
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (editable) ...[
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: _vinoMid.withValues(alpha: 0.65),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => _uploadOrReplaceCode(p),
                            icon: Icon(Icons.sync_rounded, color: pal.primary),
                            label: Text(
                              'Subir código o actualizar',
                              style: TextStyle(
                                color: pal.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: const LinearGradient(
                                colors: [_vinoPrimary, _vinoMid],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _vinoPrimary.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () async {
                                await _updateProject(
                                  p,
                                  registerMovement: true,
                                  feedback: 'Proyecto guardado',
                                );
                                if (mounted) Navigator.pop(context);
                              },
                              icon: const Icon(Icons.save_rounded),
                              label: const Text(
                                'Guardar',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ] else if (!p.isRequested && !p.isDonated)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _vinoPrimary,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => showImpulsaRequestModal(
                              context: context,
                              project: p,
                              currentEmail: widget.currentEmail,
                              currentName: widget.currentName,
                            ),
                            icon: const Icon(Icons.send_rounded),
                            label: const Text(
                              'Solicitar proyecto',
                              style: TextStyle(fontWeight: FontWeight.w800),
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
        const SizedBox(height: 18),

        // 3. Repositorio de archivos y vista previa de código
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pal.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: pal.badgeBg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(Icons.code_rounded,
                        size: 17, color: pal.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Repositorio de código fuente',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    'Publicado: ${fmtImpulsaDate(p.createdAt)} · ${p.updatesCount} actualizaciones',
                    style: TextStyle(
                      color: pal.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      onChanged: (v) => setState(() => _fileSearch = v),
                      style: TextStyle(color: pal.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        hintText: 'Buscar archivo en el repo...',
                        filled: true,
                        fillColor: pal.subCard,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: pal.border),
                        ),
                      ),
                    ),
                  ),
                  if (editable) ...[
                    OutlinedButton.icon(
                      onPressed: () => _uploadOrReplaceCode(p),
                      icon: Icon(Icons.upload_file_rounded,
                          size: 18, color: pal.primary),
                      label: Text('Agregar archivo',
                          style: TextStyle(color: pal.textPrimary)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _uploadFolder(p),
                      icon: Icon(Icons.drive_folder_upload_rounded,
                          size: 18, color: pal.primary),
                      label: Text('Subir carpeta',
                          style: TextStyle(color: pal.textPrimary)),
                    ),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => _downloadFullProjectFolder(p),
                    icon: Icon(Icons.folder_zip_outlined,
                        size: 18, color: pal.primary),
                    label: Text('Descargar código',
                        style: TextStyle(color: pal.textPrimary)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: pal.subCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: pal.border),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: pal.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _buildFolderBreadcrumb(p, pal)),
                          Text(
                            isSearching
                                ? '${matchingFiles.length} coincidencia(s)'
                                : '${sortedFolders.length} carpeta(s) · ${directFiles.length} archivo(s)',
                            style: TextStyle(
                                color: pal.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (p.files.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          'No hay archivos subidos todavía.',
                          style: TextStyle(color: pal.textSecondary),
                        ),
                      )
                    else if (isSearching) ...[
                      if (matchingFiles.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'No se encontraron archivos con "$_fileSearch".',
                            style: TextStyle(color: pal.textSecondary),
                          ),
                        )
                      else
                        ...matchingFiles.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final f = entry.value;
                          final isSelected = activeFile?.path == f.path;
                          return _buildExplorerFileRow(
                            file: f,
                            displayTitle: f.path,
                            isSelected: isSelected,
                            showBottomBorder: idx < matchingFiles.length - 1,
                            pal: pal,
                          );
                        }),
                    ] else ...[
                      if (_currentFolderPath.isNotEmpty)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _navigateUpFolder,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                border: (sortedFolders.isNotEmpty ||
                                    directFiles.isNotEmpty)
                                    ? Border(
                                    bottom: BorderSide(color: pal.border))
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.subdirectory_arrow_left_rounded,
                                      size: 18, color: pal.primary),
                                  const SizedBox(width: 10),
                                  Text(
                                    '..  (Volver a la carpeta anterior)',
                                    style: TextStyle(
                                      color: pal.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ...sortedFolders.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final folderName = entry.value;
                        final hasMoreBelow = idx < sortedFolders.length - 1 ||
                            directFiles.isNotEmpty;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _currentFolderPath = _currentFolderPath.isEmpty
                                    ? folderName
                                    : '$_currentFolderPath/$folderName';
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                border: hasMoreBelow
                                    ? Border(
                                    bottom: BorderSide(color: pal.border))
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.folder_rounded,
                                      size: 19, color: Color(0xFFD97706)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      folderName,
                                      style: TextStyle(
                                        color: pal.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded,
                                      size: 18, color: pal.textSecondary),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      ...directFiles.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final f = entry.value;
                        final isSelected = activeFile?.path == f.path;
                        return _buildExplorerFileRow(
                          file: f,
                          displayTitle: f.name,
                          isSelected: isSelected,
                          showBottomBorder: idx < directFiles.length - 1,
                          pal: pal,
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      activeFile != null
                          ? 'Vista previa: ${activeFile.path}'
                          : 'Vista previa del código',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (activeFile != null)
                    TextButton.icon(
                      onPressed: () =>
                          _downloadFile(activeFile!.name, activeFile!.content),
                      icon: Icon(Icons.download_rounded,
                          size: 18, color: pal.primary),
                      label: Text('Descargar',
                          style: TextStyle(
                              color: pal.primary, fontWeight: FontWeight.bold)),
                    ),
                  if (editable && activeFile != null && !activeFile.isBinary)
                    TextButton.icon(
                      onPressed: () => _editSelectedFile(p, activeFile!),
                      icon: Icon(Icons.edit_note_rounded, color: pal.primary),
                      label: Text('Editar archivo',
                          style: TextStyle(
                              color: pal.primary, fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                constraints:
                const BoxConstraints(minHeight: 160, maxHeight: 280),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pal.codeBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: pal.border),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    activeFile?.content ??
                        '// Selecciona un archivo para visualizar su código.',
                    style: const TextStyle(
                      color: Color(0xFFD1FAE5),
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heroStatPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcademicMetaCard(ImpulsaProject p, ImpulsaPalette pal) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, size: 17, color: pal.primary),
              const SizedBox(width: 7),
              Text(
                'DATOS ACADÉMICOS Y FECHAS',
                style: TextStyle(
                  color: pal.primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 11.5,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _metaInfoTile(
            icon: Icons.account_balance_rounded,
            label: 'Carrera y Semestre',
            value: '${p.degree} · ${p.semester}° semestre',
            pal: pal,
          ),
          const SizedBox(height: 10),
          _metaInfoTile(
            icon: Icons.menu_book_rounded,
            label: 'Materia / Asignatura',
            value: p.subject,
            pal: pal,
          ),
          const SizedBox(height: 10),
          _metaInfoTile(
            icon: Icons.psychology_rounded,
            label: 'Docente / Asesor',
            value: p.professor,
            pal: pal,
          ),
          const SizedBox(height: 10),
          _metaInfoTile(
            icon: Icons.date_range_rounded,
            label: 'Periodo de desarrollo',
            value: '${fmtImpulsaDate(p.start)}  al  ${fmtImpulsaDate(p.end)}',
            pal: pal,
            accentValue: true,
          ),
        ],
      ),
    );
  }

  Widget _metaInfoTile({
    required IconData icon,
    required String label,
    required String value,
    required ImpulsaPalette pal,
    bool accentValue = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: pal.badgeBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: pal.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: pal.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(
                    color: accentValue ? pal.primary : pal.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthorsCard(ImpulsaProject p, ImpulsaPalette pal) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.subCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.groups_rounded, size: 18, color: pal.primary),
              const SizedBox(width: 7),
              Text(
                'AUTORES (${p.members.length})',
                style: TextStyle(
                  color: pal.primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 11.5,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...p.members.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;
            final avatarColor = ImpulsaPalette
                .memberColors[idx % ImpulsaPalette.memberColors.length];
            final isLeader = m.normalizedEmail == p.ownerEmail.toLowerCase();

            return Container(
              margin: EdgeInsets.only(
                  bottom: idx < p.members.length - 1 ? 10 : 0),
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: pal.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isLeader
                      ? _vinoMid.withValues(alpha: 0.45)
                      : pal.border,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: avatarColor,
                    child: Text(
                      m.initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                    padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isLeader ? pal.badgeBg : pal.subCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isLeader
                            ? _vinoMid.withValues(alpha: 0.5)
                            : pal.border,
                      ),
                    ),
                    child: Text(
                      isLeader ? 'Líder' : 'Equipo',
                      style: TextStyle(
                        color: isLeader ? pal.primary : pal.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildExplorerFileRow({
    required ImpulsaFile file,
    required String displayTitle,
    required bool isSelected,
    required bool showBottomBorder,
    required ImpulsaPalette pal,
  }) {
    return Material(
      color: isSelected ? pal.badgeBg : Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _selectedFilePath = file.path),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            border: showBottomBorder
                ? Border(bottom: BorderSide(color: pal.border))
                : null,
          ),
          child: Row(
            children: [
              Icon(
                file.isBinary
                    ? Icons.image_outlined
                    : Icons.description_outlined,
                size: 18,
                color: pal.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  displayTitle,
                  style: TextStyle(
                    color: pal.textPrimary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13.5,
                  ),
                ),
              ),
              Text(
                fmtImpulsaDate(file.updatedAt),
                style: TextStyle(
                  color: pal.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Descargar ${file.name}',
                icon: Icon(Icons.download_rounded,
                    size: 18, color: pal.primary),
                visualDensity: VisualDensity.compact,
                onPressed: () => _downloadFile(file.name, file.content),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProjectRequestsView(ImpulsaProject p, ImpulsaPalette pal) {
    return Container(
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: pal.border),
        boxShadow: [
          BoxShadow(
            color: _vinoPrimary.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_vinoPrimary, _vinoMid, _vinoDark],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.volunteer_activism_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Solicitudes de continuidad · ${p.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Todos los integrantes del equipo deben aceptar la carta de motivos para habilitar la donación.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${p.requests.length} ${p.requests.length == 1 ? 'solicitud' : 'solicitudes'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: p.requests.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: pal.badgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.mark_email_read_outlined,
                        color: pal.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Aún no hay solicitudes para este proyecto',
                      style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cuando un equipo envíe su carta de motivos aparecerá aquí.',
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
              padding: const EdgeInsets.all(20),
              itemCount: p.requests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final req = p.requests[i];
                return _InteractiveRequestCard(
                  project: p,
                  request: req,
                  pal: pal,
                  onReview: () => showImpulsaRequestReviewModal(
                    context: context,
                    project: p,
                    request: req,
                    currentEmail: widget.currentEmail,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedActionTile extends StatefulWidget {
  final ImpulsaPalette pal;
  final String label;
  final IconData icon;
  final bool active;
  final bool isDestructive;
  final int badgeCount;
  final VoidCallback onTap;

  const _AnimatedActionTile({
    required this.pal,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.isDestructive = false,
    this.badgeCount = 0,
  });

  @override
  State<_AnimatedActionTile> createState() => _AnimatedActionTileState();
}

class _AnimatedActionTileState extends State<_AnimatedActionTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    final active = widget.active;
    final destructive = widget.isDestructive;

    final Color borderColor = destructive
        ? Colors.redAccent.withValues(alpha: _hovered ? 0.8 : 0.45)
        : active
        ? const Color(0xFF83223E)
        : _hovered
        ? pal.primary.withValues(alpha: 0.7)
        : pal.border;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(_hovered ? 3.0 : 0.0, 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: active
              ? const LinearGradient(
            colors: [Color(0xFF691C32), Color(0xFF8C2543)],
          )
              : null,
          color: active
              ? null
              : destructive
              ? Colors.redAccent.withValues(alpha: _hovered ? 0.14 : 0.07)
              : _hovered
              ? pal.badgeBg
              : pal.subCard,
          border: Border.all(color: borderColor, width: active ? 1.4 : 1.0),
          boxShadow: (active || _hovered) && !destructive
              ? [
            BoxShadow(
              color: const Color(0xFF691C32)
                  .withValues(alpha: active ? 0.30 : 0.14),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    widget.icon,
                    size: 18,
                    color: destructive
                        ? Colors.redAccent
                        : active
                        ? Colors.white
                        : pal.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        color: destructive
                            ? Colors.redAccent
                            : active
                            ? Colors.white
                            : pal.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (widget.badgeCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white
                            : const Color(0xFF691C32),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${widget.badgeCount}',
                        style: TextStyle(
                          color: active
                              ? const Color(0xFF691C32)
                              : Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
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

class _InteractiveRequestCard extends StatefulWidget {
  final ImpulsaProject project;
  final ImpulsaRequest request;
  final ImpulsaPalette pal;
  final VoidCallback onReview;

  const _InteractiveRequestCard({
    required this.project,
    required this.request,
    required this.pal,
    required this.onReview,
  });

  @override
  State<_InteractiveRequestCard> createState() =>
      _InteractiveRequestCardState();
}

class _InteractiveRequestCardState extends State<_InteractiveRequestCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final req = widget.request;
    final pal = widget.pal;

    final bool isDonated = req.status == 'donated' || p.isDonated;
    final bool isApproved = req.status == 'approved_by_team';
    final bool isRejected = req.status == 'rejected';
    final bool isPending = !isDonated && !isApproved && !isRejected;

    final Color statusColor = isDonated
        ? const Color(0xFFD97706)
        : isApproved
        ? ImpulsaPalette.flagGreen
        : isRejected
        ? Colors.redAccent
        : const Color(0xFF83223E);

    final String statusLabel = isDonated
        ? 'Donado'
        : isApproved
        ? 'Aprobada por equipo'
        : isRejected
        ? 'Rechazada'
        : 'Pendiente de revisión';

    final int totalVotes =
    req.memberVotes.isEmpty ? 1 : req.memberVotes.length;
    final double voteProgress =
    (req.acceptedCount / totalVotes).clamp(0.0, 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3.0 : 0.0, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: pal.subCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? const Color(0xFF83223E)
                : isPending
                ? const Color(0xFF83223E).withValues(alpha: 0.45)
                : pal.border,
            width: _hovered ? 1.5 : 1.1,
          ),
          boxShadow: _hovered
              ? [
            BoxShadow(
              color: const Color(0xFF691C32).withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF691C32), Color(0xFF8C2543)],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF691C32).withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.groups_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Equipo: ${req.teamName}',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Semestre ${req.semester}° (${req.group}) · Carta: ${req.motivationLetterFileName}',
                    style: TextStyle(
                      color: pal.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 130,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: voteProgress,
                            minHeight: 6,
                            color: statusColor,
                            backgroundColor: pal.badgeBg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Votos: ${req.acceptedCount}/${req.memberVotes.length} aceptados',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: isPending
                    ? const Color(0xFF691C32)
                    : pal.badgeBg,
                foregroundColor: isPending ? Colors.white : pal.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: widget.onReview,
              icon: const Icon(Icons.visibility_rounded, size: 17),
              label: const Text(
                'Revisar carta',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}