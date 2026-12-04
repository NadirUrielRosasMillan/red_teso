import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:red_teso/core/widgets/theme_toggle_button.dart';
import 'impulsa_create_project_page.dart';
import 'impulsa_file_downloader.dart';
import 'impulsa_folder_picker.dart';
import 'impulsa_kanban_board.dart';
import 'impulsa_modals.dart';
import 'impulsa_models.dart';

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
  int _activeView = 0; // 0: Detalles/Código, 1: Tablero Kanban, 2: Solicitudes
  String _fileSearch = '';
  String _currentFolderPath = '';
  String? _selectedFilePath;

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
    final edited = await Navigator.push<ImpulsaProject>(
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
    if (!mounted || edited == null) return;

    await _updateProject(
      edited,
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
    final prefix =
    _currentFolderPath.isEmpty ? '' : '$_currentFolderPath/';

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
            style: FilledButton.styleFrom(backgroundColor: pal.primary),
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

  void _downloadCodeDialog(ImpulsaProject p) {
    final bundle = p.files.isEmpty
        ? '// Este proyecto aún no tiene archivos cargados.'
        : p.files
        .map((f) => '/* ===== ARCHIVO: ${f.path} ===== */\n${f.content}')
        .join('\n\n');
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.card,
        title: Text('Código fuente · ${p.name}',
            style: TextStyle(color: pal.textPrimary)),
        content: SizedBox(
          width: 650,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              bundle,
              style: TextStyle(
                color: pal.textPrimary,
                fontFamily: 'monospace',
                fontSize: 12.5,
              ),
            ),
          ),
        ),
        actions: [
          if (p.files.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () {
                final fileName = p.files.length == 1
                    ? p.files.first.name
                    : '${p.name.replaceAll(' ', '_')}_codigo.txt';
                final content =
                p.files.length == 1 ? p.files.first.content : bundle;
                _downloadFile(fileName, content);
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Descargar archivo'),
            ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: bundle));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Código copiado al portapapeles'),
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copiar todo el código'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: pal.primary),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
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

        final int pendingRequestsCount = project.isDonated
            ? 0
            : project.requests.where((r) => r.status == 'pending').length;

        return Scaffold(
          backgroundColor: pal.bg,
          appBar: AppBar(
            backgroundColor: pal.card,
            surfaceTintColor: pal.card,
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    project.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: pal.textPrimary,
                      fontWeight: FontWeight.w800,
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
                  child: _activeView == 1
                      ? ImpulsaKanbanBoardView(
                    project: project,
                    editable: editable,
                    currentMemberEmail: widget.currentEmail,
                    onSaveProject: () =>
                        _updateProject(project, registerMovement: true),
                  )
                      : _activeView == 2
                      ? _buildProjectRequestsView(project, pal)
                      : _buildPanel3DetailsAndCode(project, editable, pal),
                ),
              ),
              if (editable)
                Container(
                  width: 220,
                  margin: const EdgeInsets.fromLTRB(0, 20, 20, 20),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: pal.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pal.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'ACCIONES',
                        style: TextStyle(
                          color: pal.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _actionSideButton(
                        pal: pal,
                        label: _activeView == 1
                            ? 'Ver detalles 📄'
                            : 'Ir al tablero 📅',
                        icon: Icons.view_kanban_outlined,
                        active: _activeView == 1,
                        onTap: () => setState(
                                () => _activeView = _activeView == 1 ? 0 : 1),
                      ),
                      const SizedBox(height: 8),
                      _actionSideButton(
                        pal: pal,
                        label: 'Editar datos ✏️',
                        icon: Icons.edit_outlined,
                        active: false,
                        onTap: () => _editProjectInfo(project),
                      ),
                      const SizedBox(height: 8),
                      if (!project.isRequested && !project.isDonated) ...[
                        _actionSideButton(
                          pal: pal,
                          label: project.published
                              ? 'Ocultar 📱'
                              : 'Publicar 📱',
                          icon: Icons.public_rounded,
                          active: project.published,
                          onTap: () async {
                            project.published = !project.published;
                            await _updateProject(
                              project,
                              feedback: project.published
                                  ? 'Proyecto publicado en Red de Proyectos 📱'
                                  : 'Proyecto retirado de la red pública',
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                      _actionSideButton(
                        pal: pal,
                        label: pendingRequestsCount > 0
                            ? 'Solicitudes ⭐ ($pendingRequestsCount)'
                            : 'Solicitudes ⭐',
                        icon: Icons.star_outline_rounded,
                        active: _activeView == 2,
                        onTap: () => setState(
                                () => _activeView = _activeView == 2 ? 0 : 2),
                      ),
                      Divider(color: pal.border, height: 22),
                      OutlinedButton.icon(
                        onPressed: () => _confirmAndDeleteProject(project, pal),
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 18, color: Colors.redAccent),
                        label: const Text(
                          'Eliminar proyecto',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          backgroundColor:
                          Colors.redAccent.withValues(alpha: 0.08),
                          side: BorderSide(
                              color: Colors.redAccent.withValues(alpha: 0.45)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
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
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _actionSideButton({
    required ImpulsaPalette pal,
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: active ? Colors.white : pal.primary),
      label: Text(
        label,
        style: TextStyle(
          color: active ? Colors.white : pal.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        backgroundColor: active ? pal.primary : pal.subCard,
        side: BorderSide(color: active ? pal.primary : pal.border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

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

    // Construcción del nivel actual de carpetas y archivos
    final subFoldersSet = <String>{};
    final directFiles = <ImpulsaFile>[];
    if (!isSearching) {
      final prefix =
      _currentFolderPath.isEmpty ? '' : '$_currentFolderPath/';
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

    // Resolver archivo activo para la vista previa inferior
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

    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: pal.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                          borderRadius: BorderRadius.circular(10),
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
              Container(
                decoration: BoxDecoration(
                  color: pal.subCard,
                  borderRadius: BorderRadius.circular(12),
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
                  borderRadius: BorderRadius.circular(12),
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
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: pal.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (previewBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    previewBytes,
                    height: 185,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Descripción general',
                      style: TextStyle(
                          color: pal.textPrimary, fontWeight: FontWeight.w800)),
                  if (editable)
                    TextButton.icon(
                      onPressed: () => _editProjectInfo(p),
                      icon: Icon(Icons.edit_rounded,
                          size: 17, color: pal.primary),
                      label: Text(
                        'Editar información',
                        style: TextStyle(
                          color: pal.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(p.description, style: TextStyle(color: pal.textSecondary)),
              Divider(color: pal.border, height: 24),
              Wrap(
                spacing: 28,
                runSpacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Autores',
                          style: TextStyle(
                              color: pal.textPrimary,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      ...p.members.map(
                            (m) => Text(
                          '• ${m.name} (${m.normalizedEmail})',
                          style: TextStyle(color: pal.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Semestre: ${p.semester}° · Carrera: ${p.degree}',
                          style: TextStyle(color: pal.textPrimary)),
                      const SizedBox(height: 4),
                      Text('Materia: ${p.subject} · Asesor: ${p.professor}',
                          style: TextStyle(color: pal.textSecondary)),
                      const SizedBox(height: 4),
                      Text(
                        'Inicio: ${fmtImpulsaDate(p.start)}  ·  Cierre: ${fmtImpulsaDate(p.end)}',
                        style: TextStyle(
                            color: pal.primary, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (editable) ...[
                    OutlinedButton.icon(
                      onPressed: () => _uploadOrReplaceCode(p),
                      icon: Icon(Icons.sync_rounded, color: pal.primary),
                      label: Text('Subir código o actualizar',
                          style: TextStyle(color: pal.textPrimary)),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      style:
                      FilledButton.styleFrom(backgroundColor: pal.primary),
                      onPressed: () async {
                        await _updateProject(p,
                            registerMovement: true,
                            feedback: 'Proyecto guardado');
                        if (mounted) Navigator.pop(context);
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Guardar'),
                    ),
                  ] else if (!p.isRequested && !p.isDonated)
                    FilledButton.icon(
                      style:
                      FilledButton.styleFrom(backgroundColor: pal.primary),
                      onPressed: () => showImpulsaRequestModal(
                        context: context,
                        project: p,
                        currentEmail: widget.currentEmail,
                        currentName: widget.currentName,
                      ),
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('Solicitar'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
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
                    fontWeight:
                    isSelected ? FontWeight.w700 : FontWeight.w500,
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Solicitudes de donación para ${p.name}',
            style: TextStyle(
                color: pal.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Todos los integrantes del equipo deben aceptar la carta de motivos para habilitar la donación por el administrador.',
            style: TextStyle(color: pal.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: p.requests.isEmpty
                ? Center(
              child: Text(
                'Aún no hay solicitudes para este proyecto.',
                style: TextStyle(color: pal.textSecondary),
              ),
            )
                : ListView.separated(
              itemCount: p.requests.length,
              separatorBuilder: (_, __) => Divider(color: pal.border),
              itemBuilder: (_, i) {
                final req = p.requests[i];
                final isDone = req.status == 'donated' ||
                    req.status == 'approved_by_team' ||
                    p.isDonated;
                final statusLabel = req.status == 'donated' || p.isDonated
                    ? 'Donado 🌱'
                    : req.status == 'approved_by_team'
                    ? 'Aceptada'
                    : req.status == 'rejected'
                    ? 'Rechazada'
                    : 'Pendiente';

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: pal.badgeBg,
                    child: Icon(Icons.description_outlined,
                        color: pal.primary),
                  ),
                  title: Text(
                    'Equipo: ${req.teamName} · Semestre ${req.semester}° (${req.group})',
                    style: TextStyle(
                        color: pal.textPrimary,
                        fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Estado: $statusLabel · Votos: ${req.acceptedCount}/${req.memberVotes.length} aceptados · Carta: ${req.motivationLetterFileName}',
                    style: TextStyle(color: pal.textSecondary),
                  ),
                  trailing: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDone
                          ? pal.textSecondary.withValues(alpha: 0.25)
                          : pal.primary,
                      foregroundColor:
                      isDone ? pal.textPrimary : Colors.white,
                    ),
                    onPressed: () => showImpulsaRequestReviewModal(
                      context: context,
                      project: p,
                      request: req,
                      currentEmail: widget.currentEmail,
                    ),
                    icon: const Icon(Icons.visibility_rounded, size: 16),
                    label: const Text('Revisar carta'),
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