import 'package:flutter/material.dart';
import 'impulsa_models.dart';

class ImpulsaKanbanBoardView extends StatefulWidget {
  final ImpulsaProject project;
  final bool editable;
  final String currentMemberEmail;
  final Future<void> Function() onSaveProject;

  const ImpulsaKanbanBoardView({
    super.key,
    required this.project,
    required this.editable,
    required this.currentMemberEmail,
    required this.onSaveProject,
  });

  @override
  State<ImpulsaKanbanBoardView> createState() => _ImpulsaKanbanBoardViewState();
}

class _ImpulsaKanbanBoardViewState extends State<ImpulsaKanbanBoardView> {
  static const List<String> _columns = [
    'TRABAJO PENDIENTE',
    'POR HACER',
    'EN CURSO',
    'PRUEBAS',
    'TERMINADO',
  ];

  static const List<Color> _stageGlowColors = [
    Color(0xFF64748B),
    Color(0xFF0284C7),
    Color(0xFF83223E),
    Color(0xFFD97706),
    Color(0xFF16A34A),
  ];

  int? _highlightedColumn;
  String? _filterByMemberEmail;

  Color _colorForMemberIndex(int idx) =>
      ImpulsaPalette.memberColors[idx % ImpulsaPalette.memberColors.length];

  Future<void> _addTaskDialog() async {
    final titleCtrl = TextEditingController();
    final weightCtrl = TextEditingController(text: '2');
    TaskImportance selectedImportance = TaskImportance.medium;
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    final createdTask = await showDialog<ImpulsaTask>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: pal.card,
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 18, 16, 18),
                  decoration: const BoxDecoration(
                    borderRadius:
                    BorderRadius.vertical(top: Radius.circular(21)),
                    gradient: LinearGradient(
                      colors: [Color(0xFF691C32), Color(0xFF470E1F)],
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.add_task_rounded,
                            color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Nueva tarea del proyecto',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: titleCtrl,
                        autofocus: true,
                        style: TextStyle(color: pal.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Descripción de la tarea',
                          filled: true,
                          fillColor: pal.subCard,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Nivel de importancia',
                        style: TextStyle(
                          color: pal.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: TaskImportance.values.map((imp) {
                          final selected = selectedImportance == imp;
                          return ChoiceChip(
                            label: Text(
                              '${imp.label} (Peso ${imp.defaultWeight.toInt()})',
                            ),
                            selected: selected,
                            selectedColor: imp.color.withValues(alpha: 0.2),
                            side: BorderSide(
                              color: selected ? imp.color : pal.border,
                            ),
                            labelStyle: TextStyle(
                              color: selected ? imp.color : pal.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            onSelected: (_) {
                              setModalState(() {
                                selectedImportance = imp;
                                weightCtrl.text =
                                    imp.defaultWeight.toInt().toString();
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(color: pal.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Peso numérico (define el % de avance)',
                          hintText: 'Ej. 4 para 40% si el total suma 10',
                          filled: true,
                          fillColor: pal.subCard,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancelar'),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF691C32),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              final title = titleCtrl.text.trim();
                              if (title.isEmpty) return;
                              final w =
                                  double.tryParse(weightCtrl.text.trim()) ??
                                      selectedImportance.defaultWeight;
                              Navigator.pop(
                                ctx,
                                ImpulsaTask(
                                  id: DateTime.now()
                                      .microsecondsSinceEpoch
                                      .toString(),
                                  title: title,
                                  stage: 0,
                                  importanceKey: selectedImportance.name,
                                  weight: w <= 0 ? 1.0 : w,
                                ),
                              );
                            },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text(
                              'Guardar tarea',
                              style: TextStyle(fontWeight: FontWeight.w700),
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
      ),
    );
    titleCtrl.dispose();
    weightCtrl.dispose();

    if (createdTask != null) {
      setState(() => widget.project.tasks.add(createdTask));
      await widget.onSaveProject();
    }
  }

  Future<void> _moveTaskToStage(ImpulsaTask task, int newStage) async {
    if (!widget.editable || task.stage == newStage) return;
    final clamped = newStage.clamp(0, _columns.length - 1);
    setState(() {
      task.stage = clamped;
      if (task.assignedEmails.isEmpty &&
          widget.currentMemberEmail.isNotEmpty) {
        task.assignedEmails.add(widget.currentMemberEmail);
      }
    });
    await widget.onSaveProject();
  }

  Future<void> _deleteTask(ImpulsaTask task) async {
    setState(() {
      widget.project.tasks.removeWhere((t) => t.id == task.id);
    });
    await widget.onSaveProject();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final pal = ImpulsaPalette(Theme.of(context).brightness == Brightness.dark);

    final progressPct = p.weightedProgressPercent;
    final daysRemaining = p.end.difference(DateTime.now()).inDays;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cabecera luminosa de métricas y avance
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: pal.border),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF691C32).withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _metricTile(
                    icon: Icons.play_circle_outline_rounded,
                    label: 'Inicio',
                    value: fmtImpulsaDate(p.start),
                    pal: pal,
                  ),
                  _metricTile(
                    icon: Icons.flag_outlined,
                    label: 'Cierre',
                    value: fmtImpulsaDate(p.end),
                    pal: pal,
                  ),
                  _metricTile(
                    icon: Icons.timelapse_rounded,
                    label: 'Días restantes',
                    value: '${daysRemaining < 0 ? 0 : daysRemaining}',
                    pal: pal,
                  ),
                  _metricTile(
                    icon: Icons.auto_graph_rounded,
                    label: 'Avance ponderado',
                    value: '$progressPct%',
                    pal: pal,
                    highlight: true,
                  ),
                  _metricTile(
                    icon: Icons.update_rounded,
                    label: 'Actualización',
                    value: fmtImpulsaDate(p.updatedAt),
                    pal: pal,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Barra de progreso animada con destello vino
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0,
                  end: p.weightedProgress.clamp(0.0, 1.0),
                ),
                duration: const Duration(milliseconds: 550),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: pal.badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: value <= 0 ? 0.01 : value,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF691C32),
                              Color(0xFFA62C4E),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF83223E)
                                  .withValues(alpha: 0.45),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Equipo:',
                          style: TextStyle(
                            color: pal.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        ...p.members.asMap().entries.map((entry) {
                          final color = _colorForMemberIndex(entry.key);
                          final m = entry.value;
                          final isSelected =
                              _filterByMemberEmail == m.normalizedEmail;
                          return InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              setState(() {
                                _filterByMemberEmail = isSelected
                                    ? null
                                    : m.normalizedEmail;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? color
                                    : color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: color, width: 1.2),
                                boxShadow: isSelected
                                    ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.4),
                                    blurRadius: 10,
                                  ),
                                ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_rounded,
                                    size: 14,
                                    color: isSelected ? Colors.white : color,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    m.name,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : pal.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (_filterByMemberEmail != null)
                          TextButton(
                            onPressed: () =>
                                setState(() => _filterByMemberEmail = null),
                            child: Text(
                              'Ver todos',
                              style: TextStyle(
                                color: pal.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.editable)
                    _GlowingPrimaryButton(
                      label: 'Nueva tarea',
                      icon: Icons.add_rounded,
                      onPressed: _addTaskDialog,
                    ),
                ],
              ),
              if (widget.editable) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.touch_app_rounded,
                        size: 14, color: pal.textSecondary),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Arrastra las tarjetas entre columnas o usa las flechas rápidas para actualizar su avance.',
                        style:
                        TextStyle(color: pal.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Columnas del tablero
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _columns.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, stageIdx) {
              final columnTasks = p.tasks.where((t) {
                if (t.stage != stageIdx) return false;
                if (_filterByMemberEmail != null) {
                  return t.assignedEmails
                      .map((e) => e.toLowerCase())
                      .contains(_filterByMemberEmail);
                }
                return true;
              }).toList();

              final isTargetHighlight = _highlightedColumn == stageIdx;
              final stageColor = _stageGlowColors[stageIdx];

              return DragTarget<ImpulsaTask>(
                onWillAcceptWithDetails: (details) {
                  if (!widget.editable) return false;
                  setState(() => _highlightedColumn = stageIdx);
                  return true;
                },
                onLeave: (_) {
                  if (_highlightedColumn == stageIdx) {
                    setState(() => _highlightedColumn = null);
                  }
                },
                onAcceptWithDetails: (details) async {
                  setState(() => _highlightedColumn = null);
                  await _moveTaskToStage(details.data, stageIdx);
                },
                builder: (context, candidateData, rejectedData) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    width: 268,
                    decoration: BoxDecoration(
                      color: isTargetHighlight
                          ? stageColor.withValues(alpha: 0.10)
                          : pal.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isTargetHighlight ? stageColor : pal.border,
                        width: isTargetHighlight ? 2 : 1,
                      ),
                      boxShadow: isTargetHighlight
                          ? [
                        BoxShadow(
                          color: stageColor.withValues(alpha: 0.28),
                          blurRadius: 18,
                          spreadRadius: 1,
                        ),
                      ]
                          : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Encabezado de columna con punto luminoso
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: stageColor.withValues(alpha: 0.08),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(17),
                            ),
                            border: Border(
                              bottom: BorderSide(color: pal.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: stageColor,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: stageColor.withValues(alpha: 0.7),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _columns[stageIdx],
                                  style: TextStyle(
                                    color: pal.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: stageColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${columnTasks.length}',
                                  style: TextStyle(
                                    color: stageColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Lista de tarjetas
                        Expanded(
                          child: columnTasks.isEmpty
                              ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.inbox_outlined,
                                    size: 28,
                                    color: pal.textSecondary
                                        .withValues(alpha: 0.45),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    widget.editable
                                        ? 'Suelta una tarea aquí'
                                        : 'Sin tareas en esta etapa',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: pal.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                              : ListView.builder(
                            padding: const EdgeInsets.all(10),
                            itemCount: columnTasks.length,
                            itemBuilder: (_, tIdx) {
                              final task = columnTasks[tIdx];
                              return _InteractiveTaskCard(
                                key: ValueKey(task.id),
                                task: task,
                                project: p,
                                pal: pal,
                                editable: widget.editable,
                                currentMemberEmail:
                                widget.currentMemberEmail,
                                stageIndex: stageIdx,
                                maxStages: _columns.length,
                                colorForMemberIndex:
                                _colorForMemberIndex,
                                onMoveStage: (nextStage) =>
                                    _moveTaskToStage(task, nextStage),
                                onToggleAssign: () async {
                                  if (task.assignedEmails.contains(
                                      widget.currentMemberEmail)) {
                                    task.assignedEmails.remove(
                                        widget.currentMemberEmail);
                                  } else {
                                    task.assignedEmails
                                        .add(widget.currentMemberEmail);
                                  }
                                  await widget.onSaveProject();
                                },
                                onDelete: () => _deleteTask(task),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _metricTile({
    required IconData icon,
    required String label,
    required String value,
    required ImpulsaPalette pal,
    bool highlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? pal.badgeBg : pal.subCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight
              ? pal.primary.withValues(alpha: 0.45)
              : pal.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 17,
            color: highlight ? pal.primary : pal.textSecondary,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: pal.textSecondary, fontSize: 11),
              ),
              Text(
                value,
                style: TextStyle(
                  color: highlight ? pal.primary : pal.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InteractiveTaskCard extends StatefulWidget {
  final ImpulsaTask task;
  final ImpulsaProject project;
  final ImpulsaPalette pal;
  final bool editable;
  final String currentMemberEmail;
  final int stageIndex;
  final int maxStages;
  final Color Function(int) colorForMemberIndex;
  final Future<void> Function(int nextStage) onMoveStage;
  final Future<void> Function() onToggleAssign;
  final Future<void> Function() onDelete;

  const _InteractiveTaskCard({
    super.key,
    required this.task,
    required this.project,
    required this.pal,
    required this.editable,
    required this.currentMemberEmail,
    required this.stageIndex,
    required this.maxStages,
    required this.colorForMemberIndex,
    required this.onMoveStage,
    required this.onToggleAssign,
    required this.onDelete,
  });

  @override
  State<_InteractiveTaskCard> createState() => _InteractiveTaskCardState();
}

class _InteractiveTaskCardState extends State<_InteractiveTaskCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final card = _buildCardBody(isDraggingFeedback: false);
    if (!widget.editable) return card;

    return Draggable<ImpulsaTask>(
      data: widget.task,
      feedback: Material(
        color: Colors.transparent,
        child: Transform.rotate(
          angle: 0.025,
          child: SizedBox(
            width: 248,
            child: _buildCardBody(isDraggingFeedback: true),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.28, child: card),
      child: card,
    );
  }

  Widget _buildCardBody({required bool isDraggingFeedback}) {
    final task = widget.task;
    final pal = widget.pal;
    final imp = task.importance;
    final pct = task.sharePercentage(widget.project.tasks).round();
    final alreadyTaken =
    task.assignedEmails.contains(widget.currentMemberEmail);
    final activeGlow = _hovered || isDraggingFeedback;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3.0 : 0.0, 0),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: pal.subCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: activeGlow ? const Color(0xFF83223E) : pal.border,
            width: activeGlow ? 1.5 : 1.0,
          ),
          boxShadow: activeGlow
              ? [
            BoxShadow(
              color: const Color(0xFF691C32).withValues(alpha: 0.26),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ]
              : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: imp.color,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: imp.color.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: imp.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${imp.label} · $pct%',
                    style: TextStyle(
                      color: imp.color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Spacer(),
                if (widget.editable && _hovered)
                  InkWell(
                    onTap: widget.onDelete,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: Colors.redAccent,
                      ),
                    ),
                  )
                else if (widget.editable)
                  Icon(
                    Icons.drag_indicator_rounded,
                    size: 16,
                    color: pal.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.title,
              style: TextStyle(
                color: pal.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: task.assignedEmails.map((email) {
                      final memberIdx = widget.project.members.indexWhere(
                            (m) => m.normalizedEmail == email.toLowerCase(),
                      );
                      final color = widget
                          .colorForMemberIndex(memberIdx >= 0 ? memberIdx : 0);
                      final initials = memberIdx >= 0
                          ? widget.project.members[memberIdx].initials
                          : 'AL';
                      return Tooltip(
                        message: memberIdx >= 0
                            ? widget.project.members[memberIdx].name
                            : email,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (widget.editable) ...[
                  if (widget.stageIndex > 0)
                    _miniMoveButton(
                      icon: Icons.chevron_left_rounded,
                      tooltip: 'Retroceder etapa',
                      pal: pal,
                      onTap: () => widget.onMoveStage(widget.stageIndex - 1),
                    ),
                  if (widget.stageIndex < widget.maxStages - 1)
                    _miniMoveButton(
                      icon: Icons.chevron_right_rounded,
                      tooltip: 'Avanzar etapa',
                      pal: pal,
                      onTap: () => widget.onMoveStage(widget.stageIndex + 1),
                    ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: widget.onToggleAssign,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: alreadyTaken
                            ? pal.badgeBg
                            : const Color(0xFF691C32).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        alreadyTaken ? 'Soltar' : 'Asignarme',
                        style: TextStyle(
                          color: pal.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniMoveButton({
    required IconData icon,
    required String tooltip,
    required ImpulsaPalette pal,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(icon, size: 18, color: pal.primary),
        ),
      ),
    );
  }
}

class _GlowingPrimaryButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const _GlowingPrimaryButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  State<_GlowingPrimaryButton> createState() => _GlowingPrimaryButtonState();
}

class _GlowingPrimaryButtonState extends State<_GlowingPrimaryButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, _hovered ? -2.0 : 0.0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            colors: [Color(0xFF691C32), Color(0xFF8C2543)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF691C32)
                  .withValues(alpha: _hovered ? 0.48 : 0.25),
              blurRadius: _hovered ? 16 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: widget.onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 18, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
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