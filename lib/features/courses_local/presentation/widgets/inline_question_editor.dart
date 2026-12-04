import 'package:flutter/material.dart';

import '../../models/inline_question.dart';
import '../../models/local_course.dart';
import '../pages/evaluation_editor_page.dart';
import '../theme/courses_theme.dart';

/// Editor de una pregunta dentro de una leccion: ajustes (obligatoria, valor,
/// tiempo, intentos) y la pregunta misma.
class InlineQuestionEditor extends StatefulWidget {
  const InlineQuestionEditor({
    super.key,
    required this.block,
    required this.onChanged,
  });

  final ContentBlock block;
  final VoidCallback onChanged;

  @override
  State<InlineQuestionEditor> createState() => _InlineQuestionEditorState();
}

class _InlineQuestionEditorState extends State<InlineQuestionEditor> {
  late final InlineQuestion _iq;

  @override
  void initState() {
    super.initState();
    _iq = InlineQuestion.fromBlock(widget.block);
  }

  void _changed() {
    _iq.saveTo(widget.block);
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(
          t,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: CoursesColors.gray700,
          ),
        ),
      );

  Widget _chips(
    List<int> values,
    int selected,
    String Function(int) label,
    ValueChanged<int> onPick,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: selected == v,
            showCheckmark: false,
            selectedColor: CoursesColors.green200,
            onSelected: (_) => onPick(v),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = _iq.question.type == 'open';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _iq.required,
          title: const Text('Obligatoria'),
          subtitle: const Text(
            'La leccion no se completa hasta que el alumno la responda.',
          ),
          onChanged: (v) {
            _iq.required = v;
            _changed();
          },
        ),
        if (!isOpen) ...[
          _label('Valor'),
          _chips(
            const [0, 1, 2, 3, 5, 10],
            _iq.points,
            (v) => v == 0 ? 'Sin valor' : '$v pts',
            (v) {
              _iq.points = v;
              _changed();
            },
          ),
        ],
        _label('Tiempo para responder'),
        _chips(
          const [0, 15, 30, 45, 60, 90, 120, 180, 300],
          _iq.seconds,
          (v) => v == 0 ? 'Sin limite' : '$v s',
          (v) {
            _iq.seconds = v;
            _changed();
          },
        ),
        if (_iq.seconds > 0)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'El cronometro empieza cuando el alumno abre la pregunta. Si se acaba, se registra como no respondida.',
              style: TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ),
        if (!isOpen) ...[
          _label('Intentos'),
          _chips(
            const [1, 2, 3, 0],
            _iq.maxTries,
            (v) => v == 0 ? 'Ilimitados' : '$v',
            (v) {
              _iq.maxTries = v;
              _changed();
            },
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _iq.reveal,
          title: const Text('Mostrar respuesta y retroalimentacion'),
          onChanged: (v) {
            _iq.reveal = v;
            _changed();
          },
        ),
        const SizedBox(height: 8),
        QuestionEditorCard(
          key: ValueKey('iq_${widget.block.id}'),
          question: _iq.question,
          types: kInlineQuestionTypes,
          compact: true,
          onChanged: _changed,
        ),
      ],
    );
  }
}
