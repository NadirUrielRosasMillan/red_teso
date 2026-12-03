import 'package:flutter/material.dart';

import '../../data/exam_engine.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../../models/rich_doc.dart' show newElementId;
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';
import '../widgets/rubric_widgets.dart';

/// Editor de una evaluacion: ajustes (tiempo, intentos, mezcla, supervision),
/// rubrica y preguntas de varios tipos. Cada cambio se guarda en Firebase
/// junto con el curso.
class EvaluationEditorPage extends StatefulWidget {
  const EvaluationEditorPage({
    super.key,
    required this.course,
    required this.evaluation,
  });

  final LocalCourse course;
  final CourseEvaluation evaluation;

  @override
  State<EvaluationEditorPage> createState() => _EvaluationEditorPageState();
}

class _EvaluationEditorPageState extends State<EvaluationEditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _description;

  CourseEvaluation get _e => widget.evaluation;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _e.title);
    _description = TextEditingController(text: _e.description);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _changed() {
    LocalCourseStore.instance.changed();
    if (mounted) setState(() {});
  }

  QuizQuestion _newQuestion(String type) {
    final q = QuizQuestion(id: newElementId(), type: type);
    switch (type) {
      case 'mc':
        q.options.addAll(['', '', '']);
        break;
      case 'tf':
        q.options.addAll(['Verdadero', 'Falso']);
        break;
      case 'match':
        q.pairs.addAll([MatchPair(), MatchPair()]);
        break;
    }
    return q;
  }

  Widget _chips<T>({
    required List<T> values,
    required T selected,
    required String Function(T v) label,
    required ValueChanged<T> onPick,
  }) {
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

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: CoursesColors.gray700,
          ),
        ),
      );

  Widget _switch(String title, String? subtitle, bool value,
      ValueChanged<bool> onChanged) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final invalid = _e.items.where((q) => !q.isValid).length;
    return Theme(
      data: coursesTheme(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Editar evaluacion')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _settingsCard(),
                const SizedBox(height: 16),
                _rubricCard(),
                const CourseSectionTitle('Preguntas'),
                if (invalid > 0)
                  CourseErrorBanner(
                    message:
                        '$invalid pregunta(s) incompleta(s). No aparecen en el examen hasta que las completes: enunciado, respuesta correcta y, segun el tipo, opciones, pares o espacios marcados con [[respuesta]].',
                  ),
                for (var i = 0; i < _e.items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: QuestionEditorCard(
                      key: ValueKey(_e.items[i].id),
                      index: i,
                      question: _e.items[i],
                      onChanged: _changed,
                      onDelete: () {
                        _e.items.removeAt(i);
                        _changed();
                      },
                    ),
                  ),
                const SizedBox(height: 4),
                const Text(
                  'Agregar pregunta',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: CoursesColors.gray700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final en in kQuestionTypes.entries)
                      OutlinedButton.icon(
                        onPressed: () {
                          _e.items.add(_newQuestion(en.key));
                          _changed();
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(en.value),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 46),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ ajustes

  Widget _settingsCard() {
    return CoursePanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Titulo'),
            onChanged: (v) {
              _e.title = v;
              _changed();
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Instrucciones para el alumno',
            ),
            onChanged: (v) {
              _e.description = v;
              _changed();
            },
          ),
          _label('Calificacion minima para aprobar'),
          _chips<int>(
            values: const [50, 60, 70, 80, 90, 100],
            selected: _e.passingScore,
            label: (v) => '$v%',
            onPick: (v) {
              _e.passingScore = v;
              _changed();
            },
          ),
          _label('Tiempo limite'),
          _chips<int>(
            values: const [0, 10, 15, 20, 30, 45, 60, 90, 120],
            selected: _e.timeLimitMinutes,
            label: (v) => v == 0 ? 'Sin limite' : '$v min',
            onPick: (v) {
              _e.timeLimitMinutes = v;
              _changed();
            },
          ),
          _label('Intentos permitidos'),
          _chips<int>(
            values: const [1, 2, 3, 5, 0],
            selected: _e.maxAttempts,
            label: (v) => v == 0 ? 'Ilimitados' : '$v',
            onPick: (v) {
              _e.maxAttempts = v;
              _changed();
            },
          ),
          const SizedBox(height: 8),
          _switch(
            'Requerida para el certificado',
            null,
            _e.required,
            (v) {
              _e.required = v;
              _changed();
            },
          ),
          _switch(
            'Mezclar el orden de las preguntas',
            'Cada alumno e intento ve un orden distinto.',
            _e.shuffleQuestions,
            (v) {
              _e.shuffleQuestions = v;
              _changed();
            },
          ),
          _switch(
            'Mezclar las opciones de cada pregunta',
            'Aplica a opcion multiple y a las definiciones al emparejar.',
            _e.shuffleOptions,
            (v) {
              _e.shuffleOptions = v;
              _changed();
            },
          ),
          _switch(
            'Mostrar respuestas y retroalimentacion al terminar',
            'Si lo apagas, el alumno solo ve su calificacion.',
            _e.showFeedback,
            (v) {
              _e.showFeedback = v;
              _changed();
            },
          ),
          _switch(
            'Evaluacion supervisada',
            'Registra cada salida de la pantalla, bloquea copiar y pegar y pide pantalla completa en web.',
            _e.proctored,
            (v) {
              _e.proctored = v;
              _changed();
            },
          ),
          if (_e.proctored) ...[
            _label('Salidas permitidas antes de entregar sola la evaluacion'),
            _chips<int>(
              values: const [1, 2, 3, 5],
              selected: _e.maxViolations,
              label: (v) => '$v',
              onPick: (v) {
                _e.maxViolations = v;
                _changed();
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Una app no puede impedir que el alumno cambie de aplicacion: lo detecta, lo registra y entrega la evaluacion al llegar al limite. Veras las salidas de cada intento.',
              style: TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ rubrica

  Widget _rubricCard() =>
      RubricEditor(rubric: _e.rubric, onChanged: _changed);
}

/// Tarjeta de una pregunta, con el editor propio de cada tipo. La usan las
/// evaluaciones y las preguntas dentro de las lecciones (compact).
class QuestionEditorCard extends StatefulWidget {
  const QuestionEditorCard({
    super.key,
    this.index = 0,
    required this.question,
    required this.onChanged,
    this.onDelete,
    this.types = kQuestionTypes,
    this.compact = false,
  });

  final int index;
  final QuizQuestion question;
  final VoidCallback onChanged;
  final VoidCallback? onDelete;

  /// Tipos de pregunta que se pueden elegir.
  final Map<String, String> types;

  /// Sin titulo, sin boton de eliminar y sin puntos (los define quien la usa).
  final bool compact;

  @override
  State<QuestionEditorCard> createState() => _QuestionEditorCardState();
}

class _QuestionEditorCardState extends State<QuestionEditorCard> {
  late final TextEditingController _text;
  late final TextEditingController _explanation;
  final List<TextEditingController> _options = [];
  final List<TextEditingController> _lefts = [];
  final List<TextEditingController> _rights = [];

  QuizQuestion get _q => widget.question;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: _q.text);
    _explanation = TextEditingController(text: _q.explanation);
    _syncControllers();
  }

  @override
  void dispose() {
    _text.dispose();
    _explanation.dispose();
    for (final c in [..._options, ..._lefts, ..._rights]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Mantiene un controlador por cada opcion y por cada par.
  void _syncControllers() {
    while (_options.length < _q.options.length) {
      _options.add(TextEditingController(text: _q.options[_options.length]));
    }
    while (_lefts.length < _q.pairs.length) {
      final p = _q.pairs[_lefts.length];
      _lefts.add(TextEditingController(text: p.left));
      _rights.add(TextEditingController(text: p.right));
    }
  }

  void _setType(String t) {
    if (_q.type == t) return;
    setState(() {
      _q.type = t;
      switch (t) {
        case 'mc':
          while (_q.options.length < 3) {
            _q.options.add('');
          }
          if (_q.correctIndex >= _q.options.length) _q.correctIndex = 0;
          break;
        case 'tf':
          if (_q.correctIndex > 1) _q.correctIndex = 0;
          break;
        case 'match':
          while (_q.pairs.length < 2) {
            _q.pairs.add(MatchPair());
          }
          break;
      }
      _syncControllers();
    });
    widget.onChanged();
  }

  void _insertBlank() {
    final sel = _text.selection;
    final t = _text.text;
    final start = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    final picked = start != end ? t.substring(start, end) : 'respuesta';
    final next = t.replaceRange(start, end, '[[$picked]]');
    _text.text = next;
    _q.text = next;
    widget.onChanged();
  }

  InputDecoration _deco(String label) => InputDecoration(labelText: label);

  @override
  Widget build(BuildContext context) {
    final valid = _q.isValid;
    return CoursePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.compact ? 'Pregunta' : 'Pregunta ${widget.index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
              ),
              if (!valid)
                const CoursePill(
                  text: 'Incompleta',
                  icon: Icons.info_outline,
                  background: CoursesColors.gray100,
                  foreground: CoursesColors.gray700,
                ),
              if (widget.onDelete != null)
                IconButton(
                  tooltip: 'Eliminar pregunta',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: widget.onDelete,
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final en in widget.types.entries)
                ChoiceChip(
                  label: Text(en.value),
                  selected: _q.type == en.key,
                  showCheckmark: false,
                  selectedColor: CoursesColors.green200,
                  onSelected: (_) => _setType(en.key),
                ),
            ],
          ),
          if (!widget.compact) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Puntos:',
                style: TextStyle(color: CoursesColors.gray700),
              ),
              for (final p in const [1, 2, 3, 5, 10])
                ChoiceChip(
                  label: Text('$p'),
                  selected: _q.points == p,
                  showCheckmark: false,
                  selectedColor: CoursesColors.green200,
                  onSelected: (_) {
                    setState(() => _q.points = p);
                    widget.onChanged();
                  },
                ),
            ],
          ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 1,
            maxLines: 6,
            decoration: _deco(
              _q.type == 'fill'
                  ? 'Oracion (marca los espacios como [[respuesta]])'
                  : 'Enunciado',
            ),
            onChanged: (v) {
              _q.text = v;
              widget.onChanged();
            },
          ),
          const SizedBox(height: 12),
          _typeEditor(),
          const SizedBox(height: 12),
          TextField(
            controller: _explanation,
            minLines: 1,
            maxLines: 4,
            decoration: _deco('Retroalimentacion (opcional)'),
            onChanged: (v) {
              _q.explanation = v;
              widget.onChanged();
            },
          ),
        ],
      ),
    );
  }

  Widget _typeEditor() {
    switch (_q.type) {
      case 'tf':
        return Row(
          children: [
            const Text(
              'Respuesta correcta:',
              style: TextStyle(color: CoursesColors.gray700),
            ),
            const SizedBox(width: 10),
            for (var i = 0; i < 2; i++) ...[
              ChoiceChip(
                label: Text(i == 0 ? 'Verdadero' : 'Falso'),
                selected: _q.correctIndex == i,
                showCheckmark: false,
                selectedColor: CoursesColors.green200,
                onSelected: (_) {
                  setState(() => _q.correctIndex = i);
                  widget.onChanged();
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        );
      case 'match':
        return _matchEditor();
      case 'fill':
        return _fillEditor();
      case 'open':
        return const Text(
          'El alumno escribe su respuesta (minimo 5 caracteres). No se califica sola: en la retroalimentacion puedes escribir una respuesta de referencia que vera al responder.',
          style: TextStyle(color: CoursesColors.muted, fontSize: 12),
        );
      default:
        return _mcEditor();
    }
  }

  Widget _mcEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Opciones (toca el circulo de la correcta)',
          style: TextStyle(color: CoursesColors.muted, fontSize: 12),
        ),
        for (var i = 0; i < _options.length; i++)
          Row(
            children: [
              IconButton(
                tooltip: 'Marcar como correcta',
                icon: Icon(
                  _q.correctIndex == i
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: _q.correctIndex == i
                      ? CoursesColors.green600
                      : CoursesColors.gray400,
                ),
                onPressed: () {
                  setState(() => _q.correctIndex = i);
                  widget.onChanged();
                },
              ),
              Expanded(
                child: TextField(
                  controller: _options[i],
                  decoration: _deco('Opcion ${i + 1}'),
                  onChanged: (v) {
                    _q.options[i] = v;
                    widget.onChanged();
                  },
                ),
              ),
              if (_options.length > 2)
                IconButton(
                  tooltip: 'Quitar opcion',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      _q.options.removeAt(i);
                      _options.removeAt(i).dispose();
                      if (_q.correctIndex == i) {
                        _q.correctIndex = 0;
                      } else if (_q.correctIndex > i) {
                        _q.correctIndex -= 1;
                      }
                    });
                    widget.onChanged();
                  },
                ),
            ],
          ),
        if (_options.length < 6)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _q.options.add('');
                  _syncControllers();
                });
                widget.onChanged();
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar opcion'),
            ),
          ),
      ],
    );
  }

  Widget _matchEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pares: concepto y su definicion. El alumno los ve mezclados.',
          style: TextStyle(color: CoursesColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _lefts.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lefts[i],
                    decoration: _deco('Concepto ${i + 1}'),
                    onChanged: (v) {
                      _q.pairs[i].left = v;
                      widget.onChanged();
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Icons.swap_horiz, color: CoursesColors.gray400),
                ),
                Expanded(
                  child: TextField(
                    controller: _rights[i],
                    decoration: _deco('Definicion ${i + 1}'),
                    onChanged: (v) {
                      _q.pairs[i].right = v;
                      widget.onChanged();
                    },
                  ),
                ),
                if (_lefts.length > 2)
                  IconButton(
                    tooltip: 'Quitar par',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() {
                        _q.pairs.removeAt(i);
                        _lefts.removeAt(i).dispose();
                        _rights.removeAt(i).dispose();
                      });
                      widget.onChanged();
                    },
                  ),
              ],
            ),
          ),
        if (_lefts.length < 8)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _q.pairs.add(MatchPair());
                  _syncControllers();
                });
                widget.onChanged();
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar par'),
            ),
          ),
      ],
    );
  }

  Widget _fillEditor() {
    final blanks = parseFill(_q.text).where((p) => p.isBlank).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _insertBlank,
              icon: const Icon(Icons.edit_note, size: 18),
              label: const Text('Convertir seleccion en espacio'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Selecciona una palabra y pulsa el boton, o escribe [[respuesta]]. Para aceptar varias respuestas usa [[Paris|paris]].',
          style: TextStyle(color: CoursesColors.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (blanks.isEmpty)
          const Text(
            'Aun no hay espacios marcados.',
            style: TextStyle(color: CoursesColors.gray700),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < blanks.length; i++)
                CoursePill(
                  text: 'Espacio ${i + 1}: ${blanks[i].answers!.join(' / ')}',
                  icon: Icons.check_circle_outline,
                ),
            ],
          ),
      ],
    );
  }
}
