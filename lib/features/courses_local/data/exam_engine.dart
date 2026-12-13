import 'dart:math';

import '../models/local_course.dart';

/// Parte de una oracion para completar: texto fijo o espacio en blanco.
class FillPart {
  const FillPart.text(String this.literal) : answers = null;
  const FillPart.blank(List<String> this.answers) : literal = null;

  final String? literal;

  /// Respuestas aceptadas del espacio (separadas con | al escribirlas).
  final List<String>? answers;

  bool get isBlank => answers != null;
}

/// Convierte "La capital es [[Paris|paris]] y..." en partes.
List<FillPart> parseFill(String text) {
  final parts = <FillPart>[];
  final re = RegExp(r'\[\[(.+?)\]\]');
  var last = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > last) parts.add(FillPart.text(text.substring(last, m.start)));
    final answers = m
        .group(1)!
        .split('|')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    parts.add(FillPart.blank(answers));
    last = m.end;
  }
  if (last < text.length) parts.add(FillPart.text(text.substring(last)));
  return parts;
}

int blankCount(String text) => parseFill(text).where((p) => p.isBlank).length;

/// Minusculas, sin acentos y sin espacios de mas, para comparar respuestas.
String normalizeAnswer(String s) {
  const map = {
    '\u00E1': 'a',
    '\u00E9': 'e',
    '\u00ED': 'i',
    '\u00F3': 'o',
    '\u00FA': 'u',
    '\u00FC': 'u',
    '\u00F1': 'n',
  };
  final b = StringBuffer();
  for (final ch in s.toLowerCase().trim().split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Orden en que se muestran las preguntas y sus opciones en un intento.
/// Las respuestas se guardan con el indice ORIGINAL, asi mezclar no afecta
/// la calificacion.
class ExamSession {
  ExamSession({
    required this.questions,
    required this.optionOrder,
    required this.rightOrder,
    required this.seed,
  });

  final List<QuizQuestion> questions;

  /// Para mc y tf: indices originales de las opciones, en el orden mostrado.
  final Map<String, List<int>> optionOrder;

  /// Para match: indices de los pares cuyas definiciones se muestran mezcladas.
  final Map<String, List<int>> rightOrder;
  final int seed;
}

ExamSession buildExamSession(CourseEvaluation e, int seed) {
  final rnd = Random(seed);
  final qs = List<QuizQuestion>.of(e.validItems);
  if (e.shuffleQuestions) qs.shuffle(rnd);
  final options = <String, List<int>>{};
  final rights = <String, List<int>>{};
  for (final q in qs) {
    if (q.type == 'mc') {
      final idx = [
        for (var i = 0; i < q.options.length; i++)
          if (q.options[i].trim().isNotEmpty) i,
      ];
      if (e.shuffleOptions) idx.shuffle(rnd);
      options[q.id] = idx;
    } else if (q.type == 'tf') {
      options[q.id] = [0, 1];
    } else if (q.type == 'match') {
      final idx = List<int>.generate(q.pairs.length, (i) => i)..shuffle(rnd);
      rights[q.id] = idx;
    }
  }
  return ExamSession(
    questions: qs,
    optionOrder: options,
    rightOrder: rights,
    seed: seed,
  );
}

/// true si la pregunta ya tiene respuesta completa.
bool isAnswered(QuizQuestion q, Object? a) {
  switch (q.type) {
    case 'mc':
    case 'tf':
      return a is int;
    case 'match':
      return a is Map && a.length == q.pairs.length;
    case 'fill':
      return a is List &&
          a.length == blankCount(q.text) &&
          a.every((x) => x.toString().trim().isNotEmpty);
    case 'open':
      return a is String && a.trim().length >= 5;
    default:
      return false;
  }
}

/// Fraccion de acierto de una pregunta (0 a 1; parcial en emparejar y
/// completar).
double gradeQuestion(QuizQuestion q, Object? a) {
  switch (q.type) {
    case 'mc':
    case 'tf':
      return (a is int && a == q.correctIndex) ? 1 : 0;
    case 'match':
      if (a is! Map || q.pairs.isEmpty) return 0;
      var ok = 0;
      for (var i = 0; i < q.pairs.length; i++) {
        if (a[i] == i) ok++;
      }
      return ok / q.pairs.length;
    case 'fill':
      final blanks = parseFill(q.text).where((p) => p.isBlank).toList();
      if (a is! List || blanks.isEmpty) return 0;
      var ok = 0;
      for (var i = 0; i < blanks.length; i++) {
        if (i >= a.length) break;
        final given = normalizeAnswer(a[i].toString());
        final accepted = blanks[i].answers!.map(normalizeAnswer);
        if (given.isNotEmpty && accepted.contains(given)) ok++;
      }
      return ok / blanks.length;
    default:
      return 0;
  }
}

class ExamGrade {
  const ExamGrade({
    required this.score,
    required this.earned,
    required this.totalPoints,
    required this.fractions,
    required this.fullyCorrect,
  });

  /// Calificacion de 0 a 100.
  final int score;
  final double earned;
  final int totalPoints;
  final Map<String, double> fractions;
  final int fullyCorrect;
}

ExamGrade gradeExam(ExamSession s, Map<String, Object?> answers) {
  var earned = 0.0;
  var total = 0;
  var full = 0;
  final fractions = <String, double>{};
  for (final q in s.questions) {
    final f = gradeQuestion(q, answers[q.id]);
    fractions[q.id] = f;
    earned += f * q.points;
    total += q.points;
    if (f >= 1) full++;
  }
  final score = total == 0 ? 0 : (earned * 100 / total).round();
  return ExamGrade(
    score: score,
    earned: earned,
    totalPoints: total,
    fractions: fractions,
    fullyCorrect: full,
  );
}
