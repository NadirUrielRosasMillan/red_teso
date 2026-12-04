import 'package:flutter/material.dart';

import '../../models/local_course.dart';
import '../../models/rich_doc.dart' show newElementId;
import '../theme/courses_theme.dart';
import 'course_widgets.dart';

/// Tabla de una rubrica (criterio, descripcion y puntos) para el alumno.
class RubricTable extends StatelessWidget {
  const RubricTable({super.key, required this.rubric});

  final List<RubricCriterion> rubric;

  @override
  Widget build(BuildContext context) {
    TableRow row(String a, String b, String c, {bool head = false}) {
      final style = TextStyle(
        fontSize: 14,
        height: 1.4,
        fontWeight: head ? FontWeight.w800 : FontWeight.w400,
        color: head ? CoursesColors.white : CoursesColors.gray700,
      );
      Widget cell(String t, {TextAlign align = TextAlign.left}) => Padding(
            padding: const EdgeInsets.all(10),
            child: Text(t, style: style, textAlign: align),
          );
      return TableRow(
        decoration: BoxDecoration(
          color: head ? CoursesColors.green700 : CoursesColors.white,
        ),
        children: [cell(a), cell(b), cell(c, align: TextAlign.center)],
      );
    }

    final total = rubric.fold(0, (a, r) => a + r.points);
    return CoursePanel(
      padding: EdgeInsets.zero,
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(3),
          1: FlexColumnWidth(5),
          2: FixedColumnWidth(76),
        },
        border: const TableBorder(
          horizontalInside: BorderSide(color: CoursesColors.line),
        ),
        children: [
          row('Criterio', 'Descripcion', 'Puntos', head: true),
          for (final r in rubric) row(r.title, r.description, '${r.points}'),
          row('Total', '', '$total'),
        ],
      ),
    );
  }
}

/// Editor de una rubrica: lista de criterios con descripcion y puntos.
class RubricEditor extends StatefulWidget {
  const RubricEditor({
    super.key,
    required this.rubric,
    required this.onChanged,
    this.hint =
        'El alumno la ve antes de comenzar: que se evalua y cuanto vale cada criterio.',
  });

  final List<RubricCriterion> rubric;
  final VoidCallback onChanged;
  final String hint;

  @override
  State<RubricEditor> createState() => _RubricEditorState();
}

class _RubricEditorState extends State<RubricEditor> {
  List<RubricCriterion> get _r => widget.rubric;

  void _changed() {
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final total = _r.fold(0, (a, c) => a + c.points);
    return CoursePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Rubrica de evaluacion',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
              ),
              CoursePrimaryButton(
                label: '+ Criterio',
                small: true,
                onPressed: () {
                  _r.add(RubricCriterion(id: newElementId(), points: 1));
                  _changed();
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.hint,
            style: const TextStyle(color: CoursesColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          if (_r.isEmpty)
            const Text(
              'Aun no hay criterios.',
              style: TextStyle(color: CoursesColors.gray700),
            ),
          for (var i = 0; i < _r.length; i++) _criterion(i),
          if (_r.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Total: $total puntos',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: CoursesColors.green700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _criterion(int i) {
    final r = _r[i];
    return Container(
      key: ValueKey(r.id),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CoursesColors.line),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  initialValue: r.title,
                  decoration: const InputDecoration(labelText: 'Criterio'),
                  onChanged: (v) {
                    r.title = v;
                    widget.onChanged();
                  },
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 90,
                child: TextFormField(
                  initialValue: '${r.points}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Puntos'),
                  onChanged: (v) {
                    r.points = int.tryParse(v.trim()) ?? 0;
                    widget.onChanged();
                  },
                  onEditingComplete: () => setState(() {}),
                ),
              ),
              IconButton(
                tooltip: 'Quitar criterio',
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  _r.removeAt(i);
                  _changed();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: r.description,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Descripcion'),
            onChanged: (v) {
              r.description = v;
              widget.onChanged();
            },
          ),
        ],
      ),
    );
  }
}
