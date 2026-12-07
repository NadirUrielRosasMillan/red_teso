import 'package:flutter/material.dart';
import '../widgets/nexus_motion.dart';

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../local_courses_pages.dart';
import '../theme/courses_theme.dart';
import '../widgets/assignment_widgets.dart';
import '../widgets/course_widgets.dart';
import '../widgets/rubric_widgets.dart';

/// Editor de una tarea: instrucciones, fecha de entrega, tipos de entrega
/// permitidos, rubrica y acceso a las entregas de los alumnos.
class AssignmentEditorPage extends StatefulWidget {
  const AssignmentEditorPage({
    super.key,
    required this.course,
    required this.assignment,
  });

  final LocalCourse course;
  final CourseAssignment assignment;

  @override
  State<AssignmentEditorPage> createState() => _AssignmentEditorPageState();
}

class _AssignmentEditorPageState extends State<AssignmentEditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _instructions;

  CourseAssignment get _a => widget.assignment;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _a.title);
    _instructions = TextEditingController(text: _a.instructions);
  }

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    super.dispose();
  }

  void _changed() {
    LocalCourseStore.instance.changed();
    if (mounted) setState(() {});
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final current = _a.dueAt > 0
        ? DateTime.fromMillisecondsSinceEpoch(_a.dueAt)
        : now.add(const Duration(days: 7));
    final date = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (time == null) return;
    _a.dueAt = DateTime(date.year, date.month, date.day, time.hour, time.minute)
        .millisecondsSinceEpoch;
    _changed();
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          t,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: CoursesColors.gray700,
          ),
        ),
      );

  Widget _switch(String title, String? sub, bool v, ValueChanged<bool> on) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: v,
      title: Text(title),
      subtitle: sub == null ? null : Text(sub),
      onChanged: on,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = LocalCourseStore.instance;
    final pending = store.pendingGrading(widget.course, _a);
    return Theme(
      data: coursesTheme(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Editar tarea')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CoursePanel(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _title,
                        decoration: const InputDecoration(labelText: 'Titulo'),
                        onChanged: (v) {
                          _a.title = v;
                          _changed();
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _instructions,
                        minLines: 4,
                        maxLines: 12,
                        decoration: const InputDecoration(
                          labelText: 'Instrucciones',
                          alignLabelWithHint: true,
                        ),
                        onChanged: (v) {
                          _a.instructions = v;
                          _changed();
                        },
                      ),
                      _label('Puntos'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in const [10, 20, 50, 100])
                            ChoiceChip(
                              label: Text('$p'),
                              selected: _a.points == p,
                              showCheckmark: false,
                              selectedColor: CoursesColors.wine200,
                              onSelected: (_) {
                                _a.points = p;
                                _changed();
                              },
                            ),
                        ],
                      ),
                      _label('Fecha limite'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pickDue,
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(
                              _a.dueAt > 0
                                  ? fmtDateTime(_a.dueAt)
                                  : 'Elegir fecha y hora',
                            ),
                          ),
                          if (_a.dueAt > 0)
                            TextButton(
                              onPressed: () {
                                _a.dueAt = 0;
                                _changed();
                              },
                              child: const Text('Quitar fecha'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _switch(
                        'Aceptar entregas despues de la fecha',
                        'Se marcan como tardias.',
                        _a.allowLate,
                        (v) {
                          _a.allowLate = v;
                          _changed();
                        },
                      ),
                      _switch(
                        'Requerida para el certificado',
                        'Debe entregarse y calificarse con 60% o mas.',
                        _a.required,
                        (v) {
                          _a.required = v;
                          _changed();
                        },
                      ),
                      _label('El alumno puede entregar'),
                      _switch('Texto', null, _a.allowText, (v) {
                        _a.allowText = v;
                        _changed();
                      }),
                      _switch('Enlace', null, _a.allowLink, (v) {
                        _a.allowLink = v;
                        _changed();
                      }),
                      _switch('Archivos', null, _a.allowFile, (v) {
                        _a.allowFile = v;
                        _changed();
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RubricEditor(
                  rubric: _a.rubric,
                  onChanged: _changed,
                  hint:
                      'El alumno la ve antes de entregar. Al calificar, asignas puntos a cada criterio.',
                ),
                const SizedBox(height: 16),
                CoursePrimaryButton(
                  label: pending > 0
                      ? 'Ver entregas ($pending por calificar)'
                      : 'Ver entregas de los alumnos',
                  icon: Icons.inbox_outlined,
                  expand: true,
                  onPressed: () => Navigator.push(
                    context,
                    NexusPageRoute(
                      builder: (_) => SubmissionsPage(
                        course: widget.course,
                        assignment: _a,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
