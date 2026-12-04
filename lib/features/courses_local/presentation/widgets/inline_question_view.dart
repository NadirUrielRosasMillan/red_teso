import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/exam_engine.dart';
import '../../models/inline_question.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'content_viewer.dart';
import 'course_widgets.dart';
import 'question_inputs.dart';

/// Pregunta dentro de una leccion. Puede ser obligatoria, tener valor y un
/// tiempo que corre desde que el alumno la abre. Sin seguimiento (vista del
/// profesor) se puede probar sin guardar nada.
class InlineQuestionView extends StatefulWidget {
  const InlineQuestionView({super.key, required this.block, this.tracking});

  final ContentBlock block;
  final BlockTracking? tracking;

  @override
  State<InlineQuestionView> createState() => _InlineQuestionViewState();
}

class _InlineQuestionViewState extends State<InlineQuestionView> {
  Timer? _timer;
  int _remaining = 0;
  int _openedMs = 0;
  bool _opened = false;
  bool _retrying = false;
  int _round = 0;
  Object? _answer;

  // Vista previa (sin seguimiento)
  bool _localDone = false;
  double? _localFraction;
  Object? _localAnswer;

  InlineQuestion get _iq => InlineQuestion.fromBlock(widget.block);

  Map<String, dynamic>? get _saved =>
      widget.tracking?.answerOf(widget.block.id);

  bool get _savedAnswered => _saved != null && _saved!['n'] != null;

  @override
  void initState() {
    super.initState();
    final iq = _iq;
    final saved = _saved;
    // Si abrio una pregunta con tiempo y salio, el reloj siguio corriendo.
    if (iq.seconds > 0 && saved != null && saved['op'] is num && !_savedAnswered) {
      _openedMs = (saved['op'] as num).toInt();
      _opened = true;
      final left = iq.seconds -
          (DateTime.now().millisecondsSinceEpoch - _openedMs) ~/ 1000;
      if (left <= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _submit(timedOut: true);
        });
      } else {
        _remaining = left;
        _startTimer();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final left = _iq.seconds -
          (DateTime.now().millisecondsSinceEpoch - _openedMs) ~/ 1000;
      if (left <= 0) {
        _submit(timedOut: true);
      } else {
        setState(() => _remaining = left);
      }
    });
  }

  void _open() {
    _openedMs = DateTime.now().millisecondsSinceEpoch;
    widget.tracking?.onOpen(widget.block.id);
    setState(() {
      _opened = true;
      _remaining = _iq.seconds;
    });
    _startTimer();
  }

  void _submit({bool timedOut = false}) {
    final iq = _iq;
    _timer?.cancel();
    final track = widget.tracking;
    if (track != null) {
      track.onAnswer(widget.block.id, iq, _answer, timedOut);
    } else {
      _localAnswer = _answer;
      _localFraction =
          iq.question.type == 'open' ? null : gradeQuestion(iq.question, _answer);
      _localDone = true;
    }
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _opened = false;
    });
  }

  void _retry() {
    setState(() {
      _retrying = true;
      _answer = null;
      _opened = false;
      _round++;
      _localDone = false;
    });
  }

  String _mmss(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final iq = _iq;
    final q = iq.question;
    final answered = widget.tracking != null
        ? (_savedAnswered && !_retrying)
        : _localDone;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: CoursesColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CoursesColors.green300),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(iq, answered),
          Padding(
            padding: const EdgeInsets.all(18),
            child: answered
                ? _result(iq)
                : (iq.seconds > 0 && !_opened ? _closedCard(iq) : _form(q, iq)),
          ),
        ],
      ),
    );
  }

  Widget _header(InlineQuestion iq, bool answered) {
    return Container(
      width: double.infinity,
      color: CoursesColors.green50,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.help_center_outlined,
              size: 20, color: CoursesColors.green700),
          const Text(
            'PREGUNTA DE LA LECCION',
            style: TextStyle(
              color: CoursesColors.green800,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 1,
            ),
          ),
          CoursePill(
            text: iq.required ? 'Obligatoria' : 'Opcional',
            icon: iq.required ? Icons.lock_outline : Icons.lock_open_outlined,
            background: iq.required ? CoursesColors.green200 : CoursesColors.gray100,
            foreground: iq.required ? CoursesColors.green900 : CoursesColors.gray700,
          ),
          CoursePill(
            text: iq.graded ? '${iq.points} pts' : 'Sin valor',
            icon: Icons.stars_outlined,
            background: CoursesColors.gray100,
            foreground: CoursesColors.gray700,
          ),
          if (iq.seconds > 0 && !answered)
            CoursePill(
              text: _opened ? _mmss(_remaining) : '${iq.seconds} s',
              icon: Icons.timer_outlined,
              background: (_opened && _remaining <= 10)
                  ? CoursesColors.ink
                  : CoursesColors.gray100,
              foreground: (_opened && _remaining <= 10)
                  ? CoursesColors.white
                  : CoursesColors.gray700,
            ),
        ],
      ),
    );
  }

  Widget _closedCard(InlineQuestion iq) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          iq.required
              ? 'Debes responder esta pregunta para completar la leccion.'
              : 'Pregunta de practica.',
          style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
        ),
        const SizedBox(height: 6),
        Text(
          'Al abrirla empieza el cronometro: tendras ${iq.seconds} segundos para responder.',
          style: const TextStyle(color: CoursesColors.muted),
        ),
        const SizedBox(height: 14),
        CoursePrimaryButton(
          label: 'Abrir pregunta',
          icon: Icons.play_arrow_rounded,
          onPressed: _open,
        ),
      ],
    );
  }

  Widget _form(QuizQuestion q, InlineQuestion iq) {
    final ready = isAnswered(q, _answer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (q.type != 'fill')
          Text(
            q.text,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: CoursesColors.ink,
              height: 1.35,
            ),
          ),
        if (q.type != 'fill') const SizedBox(height: 12),
        if (q.type == 'fill')
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Completa los espacios en blanco.',
              style: TextStyle(color: CoursesColors.muted),
            ),
          ),
        QuestionAnswerField(
          key: ValueKey('${widget.block.id}_$_round'),
          question: q,
          value: _answer,
          onChanged: (v) => setState(() => _answer = v),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: ready ? _submit : null,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Enviar respuesta'),
          ),
        ),
      ],
    );
  }

  Widget _result(InlineQuestion iq) {
    final q = iq.question;
    final saved = _saved;
    final tracked = widget.tracking != null;
    final Object? answer = tracked
        ? decodeAnswer(q.type, saved?['v'])
        : _localAnswer;
    final tries = tracked && saved?['n'] is num ? (saved!['n'] as num).toInt() : 1;
    final timedOut = tracked && saved?['to'] == true;
    final double? best = tracked
        ? (saved?['f'] is num ? (saved!['f'] as num).toDouble() : null)
        : _localFraction;
    final bool isOpen = q.type == 'open';
    final bool correct = best != null && best >= 1;
    final canRetry = !isOpen &&
        !correct &&
        (iq.maxTries == 0 || tries < iq.maxTries);

    final earned = (best ?? 0) * iq.points;
    final earnedText =
        earned == earned.roundToDouble() ? '${earned.round()}' : earned.toStringAsFixed(1);

    String title;
    if (isOpen) {
      title = 'Respuesta registrada';
    } else if (correct) {
      title = iq.graded ? 'Correcta: $earnedText de ${iq.points} pts' : 'Correcta';
    } else if (best != null && best > 0) {
      title = iq.graded ? 'Parcial: $earnedText de ${iq.points} pts' : 'Parcial';
    } else {
      title = iq.graded ? 'Incorrecta: 0 de ${iq.points} pts' : 'Incorrecta';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            CoursePill(
              text: title,
              icon: (isOpen || correct)
                  ? Icons.check_circle_rounded
                  : Icons.info_outline,
              background: (isOpen || correct)
                  ? CoursesColors.green600
                  : CoursesColors.gray100,
              foreground: (isOpen || correct)
                  ? CoursesColors.white
                  : CoursesColors.gray700,
            ),
            if (timedOut)
              const CoursePill(
                text: 'Se agoto el tiempo',
                icon: Icons.timer_off_outlined,
                background: CoursesColors.gray100,
                foreground: CoursesColors.gray700,
              ),
            if (iq.maxTries != 1)
              CoursePill(
                text: iq.maxTries == 0
                    ? 'Intento $tries'
                    : 'Intento $tries de ${iq.maxTries}',
                icon: Icons.repeat_rounded,
                background: CoursesColors.gray100,
                foreground: CoursesColors.gray700,
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (q.type != 'fill')
          Text(
            q.text,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: CoursesColors.ink,
            ),
          ),
        const SizedBox(height: 10),
        if (iq.reveal || isOpen)
          QuestionReview(question: q, answer: answer)
        else
          const Text(
            'Tu respuesta quedo registrada.',
            style: TextStyle(color: CoursesColors.muted),
          ),
        if (canRetry) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _retry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Intentar de nuevo'),
          ),
        ],
      ],
    );
  }
}
