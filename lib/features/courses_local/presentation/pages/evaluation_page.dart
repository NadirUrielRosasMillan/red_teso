import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/exam_engine.dart';
import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import '../widgets/course_widgets.dart';
import '../widgets/exam_guard.dart';
import '../widgets/question_inputs.dart';
import '../widgets/rubric_widgets.dart';

enum _Phase { intro, exam, result }

/// Evaluacion del alumno: instrucciones y rubrica, examen cronometrado con
/// preguntas mezcladas (opcion multiple, verdadero o falso, emparejar y
/// completar espacios), supervision opcional y revision con retroalimentacion.
class EvaluationPage extends StatefulWidget {
  const EvaluationPage({
    super.key,
    required this.course,
    required this.evaluation,
  });

  final LocalCourse course;
  final CourseEvaluation evaluation;

  @override
  State<EvaluationPage> createState() => _EvaluationPageState();
}

class _EvaluationPageState extends State<EvaluationPage> {
  _Phase _phase = _Phase.intro;
  ExamSession? _session;
  final Map<String, Object?> _answers = {};
  int _index = 0;
  int _startedAt = 0;
  Timer? _timer;
  int _remaining = 0;
  int _violations = 0;
  final List<String> _log = [];
  int _lastExitMs = 0;
  int _lastBlockedMs = 0;
  bool _submitted = false;
  String _autoReason = '';
  EvaluationResult? _result;

  CourseEvaluation get _e => widget.evaluation;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // -------------------------------------------------------------- utilidades

  String _two(int n) => n.toString().padLeft(2, '0');

  String _clock() {
    final n = DateTime.now();
    return '${_two(n.hour)}:${_two(n.minute)}:${_two(n.second)}';
  }

  String _mmss(int sec) => '${_two(sec ~/ 60)}:${_two(sec % 60)}';

  String _date(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ------------------------------------------------------------------- flujo

  void _start() {
    final store = LocalCourseStore.instance;
    if (store.attemptsLeft(widget.course, _e) == 0) return;
    if (_e.validItems.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _session = buildExamSession(_e, now);
      _answers.clear();
      _index = 0;
      _startedAt = now;
      _violations = 0;
      _log.clear();
      _lastExitMs = 0;
      _lastBlockedMs = 0;
      _submitted = false;
      _autoReason = '';
      _result = null;
      _remaining = _e.timeLimitMinutes * 60;
      _phase = _Phase.exam;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _phase != _Phase.exam) return;
    if (_e.timeLimitMinutes > 0) {
      final elapsed =
          (DateTime.now().millisecondsSinceEpoch - _startedAt) ~/ 1000;
      final left = _e.timeLimitMinutes * 60 - elapsed;
      if (left <= 0) {
        _submit(auto: true, reason: 'Se agoto el tiempo');
        return;
      }
      setState(() => _remaining = left);
    }
  }

  void _onExit(String why) {
    if (_phase != _Phase.exam || !_e.proctored || _submitted) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastExitMs < 2000) return;
    _lastExitMs = now;
    setState(() {
      _violations += 1;
      _log.add('${_clock()} $why');
    });
    if (_violations >= _e.maxViolations) {
      _submit(auto: true, reason: 'Limite de salidas alcanzado');
      return;
    }
    final left = _e.maxViolations - _violations;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(
          'Salida registrada: $why. Te quedan $left antes de la entrega automatica.',
        ),
      ),
    );
  }

  void _onBlocked(String why) {
    if (_phase != _Phase.exam || _submitted) return;
    _log.add('${_clock()} $why (bloqueado)');
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastBlockedMs < 3000) return;
    _lastBlockedMs = now;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text('Accion bloqueada durante la evaluacion.'),
      ),
    );
  }

  void _submit({bool auto = false, String? reason}) {
    final s = _session;
    if (_submitted || s == null) return;
    _submitted = true;
    _timer?.cancel();
    if (reason != null) {
      _log.add('${_clock()} $reason');
      _autoReason = reason;
    }
    final r = LocalCourseStore.instance.submitExam(
      widget.course,
      _e,
      s,
      _answers,
      startedAt: _startedAt,
      violations: _violations,
      auto: auto,
      log: _log,
    );
    if (!mounted) return;
    setState(() {
      _result = r;
      _phase = _Phase.result;
    });
  }

  Future<void> _askSubmit() async {
    final s = _session!;
    final pending =
        s.questions.where((q) => !isAnswered(q, _answers[q.id])).length;
    final ok = await _confirm(
      'Entregar evaluacion',
      pending == 0
          ? 'Ya respondiste todas las preguntas. Despues de entregar no podras cambiar tus respuestas.'
          : 'Te faltan $pending pregunta(s) por responder. Las que dejes sin responder cuentan como incorrectas.',
      'Entregar',
    );
    if (ok) _submit();
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: PopScope(
        canPop: _phase != _Phase.exam,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          final leave = await _confirm(
            'Salir de la evaluacion',
            'Si sales, la evaluacion se entrega con las respuestas que llevas.',
            'Entregar y salir',
          );
          if (leave) _submit(auto: true, reason: 'El alumno salio de la evaluacion');
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: _phase != _Phase.exam,
            title: Text(_e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          body: switch (_phase) {
            _Phase.intro => _intro(),
            _Phase.exam => ExamGuard(
                enabled: _e.proctored,
                onExit: _onExit,
                onBlocked: _onBlocked,
                child: _exam(),
              ),
            _Phase.result => _resultView(),
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- inicio

  Widget _chip(String text, IconData icon, {bool strong = false}) {
    return CoursePill(
      text: text,
      icon: icon,
      background: strong ? CoursesColors.green200 : CoursesColors.gray100,
      foreground: strong ? CoursesColors.green900 : CoursesColors.gray700,
    );
  }

  Widget _intro() {
    final store = LocalCourseStore.instance;
    final left = store.attemptsLeft(widget.course, _e);
    final attempts = store.attemptsOf(widget.course, _e);
    final valid = _e.validItems;
    final best = store.bestScore(widget.course, _e);
    final canStart = valid.isNotEmpty && left != 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CoursePanel(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _e.title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: CoursesColors.ink,
                    ),
                  ),
                  if (_e.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      _e.description,
                      style: const TextStyle(
                        color: CoursesColors.gray700,
                        height: 1.5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip('${valid.length} preguntas', Icons.quiz_outlined),
                      _chip('${_e.totalPoints} puntos', Icons.stars_outlined),
                      _chip('Aprueba con ${_e.passingScore}%',
                          Icons.flag_outlined),
                      _chip(
                        _e.timeLimitMinutes > 0
                            ? '${_e.timeLimitMinutes} minutos'
                            : 'Sin limite de tiempo',
                        Icons.timer_outlined,
                      ),
                      _chip(
                        left == null
                            ? 'Intentos ilimitados'
                            : 'Intentos restantes: $left de ${_e.maxAttempts}',
                        Icons.repeat_rounded,
                      ),
                      if (_e.shuffleQuestions || _e.shuffleOptions)
                        _chip('Orden mezclado', Icons.shuffle_rounded),
                      if (_e.proctored)
                        _chip('Supervisada', Icons.shield_outlined, strong: true),
                      if (_e.required)
                        _chip('Requerida', Icons.workspace_premium_outlined,
                            strong: true),
                      if (best != null)
                        _chip('Tu mejor resultado: $best%',
                            Icons.emoji_events_outlined,
                            strong: true),
                    ],
                  ),
                ],
              ),
            ),
            if (_e.rubric.isNotEmpty) ...[
              const CourseSectionTitle('Rubrica de evaluacion'),
              RubricTable(rubric: _e.rubric),
            ],
            if (_e.proctored) ...[
              const CourseSectionTitle('Reglas de la evaluacion supervisada'),
              CoursePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _rule('No cambies de aplicacion, pestana o ventana: cada salida queda registrada.'),
                    _rule('Al llegar a ${_e.maxViolations} salidas, la evaluacion se entrega sola.'),
                    _rule('Copiar, pegar y seleccionar texto estan bloqueados.'),
                    if (_e.timeLimitMinutes > 0)
                      _rule('Tienes ${_e.timeLimitMinutes} minutos. Al terminar el tiempo, se entrega sola.'),
                    _rule('Si usas el boton atras, la evaluacion se entrega con lo que lleves.'),
                    _rule('Tu profesor ve las salidas y los intentos bloqueados de cada intento.'),
                  ],
                ),
              ),
            ],
            if (attempts.isNotEmpty) ...[
              const CourseSectionTitle('Tus intentos'),
              CoursePanel(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  children: [
                    for (var i = 0; i < attempts.length; i++)
                      ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: CoursesColors.green100,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: CoursesColors.green800,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        title: Text('${attempts[i].score}%'),
                        subtitle: Text(
                          '${_date(attempts[i].endedAt)} - ${attempts[i].violations} salidas${attempts[i].auto ? ' - entrega automatica' : ''}',
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            CoursePrimaryButton(
              label: attempts.isEmpty
                  ? 'Comenzar evaluacion'
                  : 'Comenzar nuevo intento',
              icon: Icons.play_arrow_rounded,
              expand: true,
              onPressed: canStart ? _start : null,
            ),
            if (valid.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'El profesor aun no completa las preguntas de esta evaluacion.',
                  style: TextStyle(color: CoursesColors.muted),
                ),
              ),
            if (left == 0)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Ya usaste todos tus intentos.',
                  style: TextStyle(color: CoursesColors.muted),
                ),
              ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _rule(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined,
              size: 18, color: CoursesColors.green700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: CoursesColors.gray700, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ examen

  Widget _exam() {
    final s = _session!;
    final q = s.questions[_index];
    return Column(
      children: [
        _examHeader(s),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CoursePanel(
                    padding: const EdgeInsets.all(20),
                    child: _question(q, s),
                  ),
                ],
              ),
            ),
          ),
        ),
        _examFooter(s),
      ],
    );
  }

  Widget _examHeader(ExamSession s) {
    final answered =
        s.questions.where((q) => isAnswered(q, _answers[q.id])).length;
    return Container(
      color: CoursesColors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: CourseProgressBar(
              value: s.questions.isEmpty ? 0 : answered / s.questions.length,
              label:
                  'Pregunta ${_index + 1} de ${s.questions.length} - respondidas: $answered',
            ),
          ),
          if (_e.timeLimitMinutes > 0) ...[
            const SizedBox(width: 12),
            CoursePill(
              text: _mmss(_remaining),
              icon: Icons.timer_outlined,
              background:
                  _remaining < 60 ? CoursesColors.ink : CoursesColors.green100,
              foreground:
                  _remaining < 60 ? CoursesColors.white : CoursesColors.green900,
            ),
          ],
          if (_e.proctored) ...[
            const SizedBox(width: 8),
            CoursePill(
              text: 'Salidas $_violations/${_e.maxViolations}',
              icon: Icons.shield_outlined,
              background: _violations == 0
                  ? CoursesColors.green100
                  : CoursesColors.gray100,
              foreground: _violations == 0
                  ? CoursesColors.green900
                  : CoursesColors.ink,
            ),
          ],
        ],
      ),
    );
  }

  Widget _examFooter(ExamSession s) {
    final last = _index == s.questions.length - 1;
    return Container(
      decoration: const BoxDecoration(
        color: CoursesColors.white,
        border: Border(top: BorderSide(color: CoursesColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < s.questions.length; i++)
                    InkWell(
                      onTap: () => setState(() => _index = i),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isAnswered(s.questions[i], _answers[s.questions[i].id])
                              ? CoursesColors.green600
                              : CoursesColors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: i == _index
                                ? CoursesColors.ink
                                : CoursesColors.line,
                            width: i == _index ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isAnswered(s.questions[i], _answers[s.questions[i].id])
                                ? CoursesColors.white
                                : CoursesColors.gray700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          _index > 0 ? () => setState(() => _index--) : null,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Anterior'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: last
                        ? CoursePrimaryButton(
                            label: 'Entregar',
                            icon: Icons.check_rounded,
                            expand: true,
                            onPressed: _askSubmit,
                          )
                        : FilledButton.icon(
                            onPressed: () => setState(() => _index++),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                            label: const Text('Siguiente'),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(QuizQuestion q, ExamSession s) {
    final pts = q.points == 1 ? '1 punto' : '${q.points} puntos';
    final Widget body = QuestionAnswerField(
      key: ValueKey(q.id),
      question: q,
      value: _answers[q.id],
      optionOrder: s.optionOrder[q.id],
      rightOrder: s.rightOrder[q.id],
      restricted: _e.proctored,
      onChanged: (v) => setState(() => _answers[q.id] = v),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _chip(kQuestionTypes[q.type] ?? 'Pregunta', Icons.help_outline),
            _chip(pts, Icons.stars_outlined),
          ],
        ),
        const SizedBox(height: 14),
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
        if (q.type == 'match')
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Elige la definicion que corresponde a cada concepto.',
              style: TextStyle(color: CoursesColors.muted),
            ),
          ),
        if (q.type == 'fill')
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Completa los espacios en blanco.',
              style: TextStyle(color: CoursesColors.muted),
            ),
          ),
        const SizedBox(height: 14),
        body,
      ],
    );
  }

  // --------------------------------------------------------------- resultado

  Widget _resultView() {
    final r = _result!;
    final store = LocalCourseStore.instance;
    final left = store.attemptsLeft(widget.course, _e);
    final s = _session!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CoursePanel(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Text(
                    '${r.score}%',
                    style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w800,
                      color: r.passed
                          ? CoursesColors.green600
                          : CoursesColors.gray700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CoursePill(
                    text: r.passed ? 'Aprobada' : 'No aprobada',
                    icon: r.passed
                        ? Icons.check_circle_rounded
                        : Icons.info_outline,
                    background:
                        r.passed ? CoursesColors.green600 : CoursesColors.gray100,
                    foreground:
                        r.passed ? CoursesColors.white : CoursesColors.gray700,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${r.correct} de ${r.total} preguntas totalmente correctas',
                    style: const TextStyle(color: CoursesColors.muted),
                  ),
                  if (r.auto) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Se entrego automaticamente: ${_autoReason.isEmpty ? 'entrega automatica' : _autoReason}.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: CoursesColors.gray700),
                    ),
                  ],
                  if (_e.proctored && r.violations > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Salidas registradas: ${r.violations}',
                      style: const TextStyle(color: CoursesColors.muted),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      if (left != 0)
                        OutlinedButton.icon(
                          onPressed: () => setState(() => _phase = _Phase.intro),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Nuevo intento'),
                        ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Volver al aula'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_e.showFeedback) ...[
              const CourseSectionTitle('Revision'),
              for (var i = 0; i < s.questions.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _review(i, s.questions[i], r),
                ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text(
                  'Tu profesor no muestra las respuestas correctas en esta evaluacion.',
                  style: TextStyle(color: CoursesColors.muted),
                ),
              ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _review(int i, QuizQuestion q, EvaluationResult r) {
    final f = r.fractions[q.id] ?? 0;
    final ok = f >= 1;
    final partial = f > 0 && f < 1;
    final label = ok ? 'Correcta' : (partial ? 'Parcial' : 'Incorrecta');
    final earned = f * q.points;
    final earnedText =
        earned == earned.roundToDouble() ? '${earned.round()}' : earned.toStringAsFixed(1);
    return CoursePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pregunta ${i + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
              ),
              CoursePill(
                text: '$label - $earnedText/${q.points}',
                icon: ok ? Icons.check_circle_rounded : Icons.cancel_outlined,
                background: ok ? CoursesColors.green100 : CoursesColors.gray100,
                foreground: ok ? CoursesColors.green800 : CoursesColors.gray700,
              ),
            ],
          ),
          const SizedBox(height: 8),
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
          QuestionReview(question: q, answer: _answers[q.id]),
        ],
      ),
    );
  }
}
