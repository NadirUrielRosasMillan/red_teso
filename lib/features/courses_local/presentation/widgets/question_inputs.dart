import 'package:flutter/material.dart';

import '../../data/exam_engine.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';

/// Opcion seleccionable con el estilo de las evaluaciones.
Widget questionOptionTile({
  required String text,
  required bool selected,
  VoidCallback? onTap,
  Color? background,
  Color? border,
  IconData? icon,
  Color? iconColor,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: background ??
              (selected ? CoursesColors.green100 : CoursesColors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: border ??
                (selected ? CoursesColors.green600 : CoursesColors.line),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon ??
                  (selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked),
              size: 20,
              color: iconColor ??
                  (selected ? CoursesColors.green600 : CoursesColors.gray400),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: CoursesColors.gray700,
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Controles para responder una pregunta segun su tipo: opcion multiple,
/// verdadero o falso, emparejar, completar espacios o respuesta abierta.
/// El valor se guarda con el indice ORIGINAL de cada opcion, asi mezclar el
/// orden no afecta la calificacion.
class QuestionAnswerField extends StatefulWidget {
  const QuestionAnswerField({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
    this.optionOrder,
    this.rightOrder,
    this.restricted = false,
    this.enabled = true,
  });

  final QuizQuestion question;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  /// Orden en que se muestran las opciones (indices originales).
  final List<int>? optionOrder;

  /// Orden en que se muestran las definiciones al emparejar.
  final List<int>? rightOrder;

  /// Bloquea pegar y seleccionar en los campos de texto (examen supervisado).
  final bool restricted;
  final bool enabled;

  @override
  State<QuestionAnswerField> createState() => _QuestionAnswerFieldState();
}

class _QuestionAnswerFieldState extends State<QuestionAnswerField> {
  late Object? _value;
  final Map<int, TextEditingController> _blanks = {};
  TextEditingController? _open;

  QuizQuestion get _q => widget.question;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
    if (_q.type == 'fill') {
      final list = _value is List ? _value as List : const [];
      final n = blankCount(_q.text);
      for (var i = 0; i < n; i++) {
        _blanks[i] = TextEditingController(
          text: i < list.length ? list[i].toString() : '',
        );
      }
    } else if (_q.type == 'open') {
      _open = TextEditingController(text: _value is String ? _value as String : '');
    }
  }

  @override
  void dispose() {
    for (final c in _blanks.values) {
      c.dispose();
    }
    _open?.dispose();
    super.dispose();
  }

  void _set(Object? v) {
    setState(() => _value = v);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    switch (_q.type) {
      case 'tf':
        return _tf();
      case 'match':
        return _match();
      case 'fill':
        return _fill();
      case 'open':
        return _openField();
      default:
        return _mc();
    }
  }

  Widget _mc() {
    final order = widget.optionOrder ??
        [
          for (var i = 0; i < _q.options.length; i++)
            if (_q.options[i].trim().isNotEmpty) i,
        ];
    return Column(
      children: [
        for (final i in order)
          questionOptionTile(
            text: _q.options[i],
            selected: _value == i,
            onTap: widget.enabled ? () => _set(i) : null,
          ),
      ],
    );
  }

  Widget _tf() {
    return Column(
      children: [
        questionOptionTile(
          text: 'Verdadero',
          selected: _value == 0,
          onTap: widget.enabled ? () => _set(0) : null,
        ),
        questionOptionTile(
          text: 'Falso',
          selected: _value == 1,
          onTap: widget.enabled ? () => _set(1) : null,
        ),
      ],
    );
  }

  Widget _match() {
    final order = widget.rightOrder ??
        List<int>.generate(_q.pairs.length, (i) => i);
    final answer = _value is Map ? Map<int, int>.from(_value as Map) : <int, int>{};
    return Column(
      children: [
        for (var i = 0; i < _q.pairs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _q.pairs[i].left,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: CoursesColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                PopupMenuButton<int>(
                  enabled: widget.enabled,
                  tooltip: 'Elegir definicion',
                  onSelected: (v) {
                    final m = Map<int, int>.of(answer);
                    m[i] = v;
                    _set(m);
                  },
                  itemBuilder: (_) => [
                    for (final r in order)
                      PopupMenuItem<int>(
                        value: r,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: Text(_q.pairs[r].right),
                        ),
                      ),
                  ],
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: answer.containsKey(i)
                          ? CoursesColors.green100
                          : CoursesColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: answer.containsKey(i)
                            ? CoursesColors.green600
                            : CoursesColors.line,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            answer.containsKey(i)
                                ? _q.pairs[answer[i]!].right
                                : 'Elegir definicion...',
                            style: TextStyle(
                              color: answer.containsKey(i)
                                  ? CoursesColors.ink
                                  : CoursesColors.muted,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _syncFill() {
    _set([
      for (var i = 0; i < _blanks.length; i++) _blanks[i]?.text ?? '',
    ]);
  }

  Widget _fill() {
    final spans = <InlineSpan>[];
    var k = 0;
    for (final part in parseFill(_q.text)) {
      if (!part.isBlank) {
        spans.add(TextSpan(text: part.literal));
      } else {
        final idx = k++;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: SizedBox(
                width: 150,
                child: TextField(
                  controller: _blanks[idx],
                  enabled: widget.enabled,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableInteractiveSelection: !widget.restricted,
                  contextMenuBuilder: widget.restricted
                      ? (context, state) => const SizedBox.shrink()
                      : null,
                  onChanged: (_) => _syncFill(),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Espacio ${idx + 1}',
                    filled: true,
                    fillColor: CoursesColors.green50,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: CoursesColors.green300),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 18,
          height: 1.9,
          color: CoursesColors.ink,
        ),
        children: spans,
      ),
    );
  }

  Widget _openField() {
    return TextField(
      controller: _open,
      enabled: widget.enabled,
      minLines: 4,
      maxLines: 10,
      enableInteractiveSelection: !widget.restricted,
      contextMenuBuilder: widget.restricted
          ? (context, state) => const SizedBox.shrink()
          : null,
      onChanged: (v) => _set(v),
      decoration: InputDecoration(
        hintText: 'Escribe tu respuesta (minimo 5 caracteres)...',
        filled: true,
        fillColor: CoursesColors.green50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: CoursesColors.green300),
        ),
      ),
    );
  }
}

/// Muestra la respuesta del alumno frente a la correcta, con la
/// retroalimentacion de la pregunta.
class QuestionReview extends StatelessWidget {
  const QuestionReview({
    super.key,
    required this.question,
    required this.answer,
    this.showExplanation = true,
  });

  final QuizQuestion question;
  final Object? answer;
  final bool showExplanation;

  @override
  Widget build(BuildContext context) {
    final q = question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _body(q),
        if (showExplanation && q.explanation.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CoursesColors.green50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              q.explanation,
              style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
            ),
          ),
        ],
      ],
    );
  }

  Widget _body(QuizQuestion q) {
    final a = answer;
    switch (q.type) {
      case 'open':
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CoursesColors.gray100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            a is String && a.trim().isNotEmpty ? a : 'Sin respuesta',
            style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
          ),
        );
      case 'match':
        final m = a is Map ? Map<int, int>.from(a) : <int, int>{};
        return Column(
          children: [
            for (var i = 0; i < q.pairs.length; i++)
              _line(
                '${q.pairs[i].left}  ->  ${m.containsKey(i) ? q.pairs[m[i]!].right : 'Sin respuesta'}',
                m[i] == i,
                correct: m[i] == i ? null : q.pairs[i].right,
              ),
          ],
        );
      case 'fill':
        final blanks = parseFill(q.text).where((p) => p.isBlank).toList();
        final list = a is List ? a : const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              parseFill(q.text)
                  .map((p) => p.isBlank ? '_____' : p.literal)
                  .join(),
              style: const TextStyle(color: CoursesColors.gray700, height: 1.5),
            ),
            const SizedBox(height: 8),
            for (var k = 0; k < blanks.length; k++)
              _line(
                'Espacio ${k + 1}: ${k < list.length && list[k].toString().trim().isNotEmpty ? list[k] : 'Sin respuesta'}',
                k < list.length &&
                    blanks[k]
                        .answers!
                        .map(normalizeAnswer)
                        .contains(normalizeAnswer(list[k].toString())),
                correct: blanks[k].answers!.join(' / '),
              ),
          ],
        );
      case 'tf':
        return Column(
          children: [
            for (var i = 0; i < 2; i++)
              _option(i == 0 ? 'Verdadero' : 'Falso', q.correctIndex == i, a == i),
          ],
        );
      default:
        return Column(
          children: [
            for (var i = 0; i < q.options.length; i++)
              if (q.options[i].trim().isNotEmpty)
                _option(q.options[i], q.correctIndex == i, a == i),
          ],
        );
    }
  }

  Widget _option(String text, bool isCorrect, bool chosen) {
    if (isCorrect) {
      return questionOptionTile(
        text: text,
        selected: true,
        background: CoursesColors.green100,
        border: CoursesColors.green600,
        icon: Icons.check_circle_rounded,
        iconColor: CoursesColors.green600,
      );
    }
    if (chosen) {
      return questionOptionTile(
        text: text,
        selected: true,
        background: CoursesColors.gray100,
        border: CoursesColors.gray400,
        icon: Icons.cancel_outlined,
        iconColor: CoursesColors.gray700,
      );
    }
    return questionOptionTile(text: text, selected: false);
  }

  Widget _line(String text, bool ok, {String? correct}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.cancel_outlined,
            size: 18,
            color: ok ? CoursesColors.green600 : CoursesColors.gray700,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              correct == null ? text : '$text   (Correcto: $correct)',
              style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
