import 'local_course.dart';

/// Pregunta dentro de una leccion (bloque de tipo question). Se guarda en
/// ContentBlock.data. A diferencia de la evaluacion, puede tener valor o no,
/// ser obligatoria y tener un tiempo que corre desde que el alumno la abre.
class InlineQuestion {
  InlineQuestion({
    required this.question,
    this.required = false,
    this.seconds = 0,
    this.points = 0,
    this.maxTries = 1,
    this.reveal = true,
  });

  QuizQuestion question;

  /// Si es true, la leccion no se completa hasta responderla.
  bool required;

  /// Tiempo en segundos desde que se abre (0 = sin limite).
  int seconds;

  /// Puntos que vale (0 = sin valor, solo practica).
  int points;

  /// Intentos permitidos (0 = ilimitados).
  int maxTries;

  /// Muestra la respuesta correcta y la retroalimentacion al responder.
  bool reveal;

  bool get graded => points > 0 && question.type != 'open';

  Map<String, dynamic> toMap() => {
        'q': question.toMap(),
        'req': required,
        'sec': seconds,
        'pts': points,
        'tries': maxTries,
        'rev': reveal,
      };

  /// Lee la pregunta guardada en un bloque (o crea una vacia).
  factory InlineQuestion.fromBlock(ContentBlock b) {
    final d = b.data;
    final raw = d['q'];
    final q = raw is Map
        ? QuizQuestion.fromMap(Map<String, dynamic>.from(raw))
        : QuizQuestion(id: b.id, options: ['', '', '']);
    return InlineQuestion(
      question: q,
      required: d['req'] == true,
      seconds: d['sec'] is num ? (d['sec'] as num).toInt() : 0,
      points: d['pts'] is num ? (d['pts'] as num).toInt() : 0,
      maxTries: d['tries'] is num ? (d['tries'] as num).toInt() : 1,
      reveal: d['rev'] is bool ? d['rev'] as bool : true,
    );
  }

  void saveTo(ContentBlock b) => b.data = toMap();
}

/// Convierte una respuesta a un valor que Firestore acepta.
Object? encodeAnswer(String type, Object? a) {
  if (type == 'match' && a is Map) {
    return {for (final e in a.entries) e.key.toString(): e.value};
  }
  return a;
}

/// Operacion inversa de [encodeAnswer].
Object? decodeAnswer(String type, Object? raw) {
  if (type == 'match' && raw is Map) {
    final out = <int, int>{};
    raw.forEach((k, v) {
      final i = int.tryParse(k.toString());
      if (i != null && v is num) out[i] = v.toInt();
    });
    return out;
  }
  if (type == 'fill' && raw is List) {
    return [for (final x in raw) x.toString()];
  }
  return raw;
}
