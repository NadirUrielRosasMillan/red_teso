/// Valores de nivel. Deben coincidir con los del editor y los filtros.
/// Se escriben con escapes Unicode para que el archivo siga siendo ASCII.
const String kLevelBasic = 'B\u00E1sico';

enum LessonKind { video, text, live, resource }

enum ContentKind {
  rich,
  text,
  image,
  video,
  youtube,
  document,
  program,
  question,
}

/// Estado del certificado de un curso para el estudiante.
/// notOffered: el curso no emite certificado.
/// locked: ofrece certificado pero aun no cumple los requisitos.
/// eligible: cumple los requisitos, falta la emision.
/// issued: certificado ya obtenido.
enum CertificateState { notOffered, locked, eligible, issued }

// ---------------------------------------------------------------- helpers

String _str(Object? v, [String d = '']) => v == null ? d : v.toString();

int _int(Object? v, [int d = 0]) =>
    v is num ? v.toInt() : (int.tryParse(_str(v)) ?? d);

double _dbl(Object? v, [double d = 0]) =>
    v is num ? v.toDouble() : (double.tryParse(_str(v)) ?? d);

bool _bool(Object? v, [bool d = false]) => v is bool ? v : d;

List<Map<String, dynamic>> _maps(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map) Map<String, dynamic>.from(e),
      ]
    : <Map<String, dynamic>>[];

List<String> _strings(Object? v) =>
    v is List ? [for (final e in v) e.toString()] : <String>[];

// ----------------------------------------------------------------- bloques

class ContentBlock {
  ContentBlock({
    required this.id,
    required this.kind,
    this.title = '',
    this.content = '',
    this.url = '',
    this.caption = '',
    Map<String, dynamic>? data,
  }) : data = data ?? <String, dynamic>{};

  final String id;
  ContentKind kind;
  String title;
  String content;
  String url;
  String caption;

  /// Contenido estructurado (documento enriquecido). Ver RichDoc.
  Map<String, dynamic> data;

  Map<String, dynamic> toMap() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'content': content,
        'url': url,
        'caption': caption,
        if (data.isNotEmpty) 'data': data,
      };

  factory ContentBlock.fromMap(Map<String, dynamic> m) => ContentBlock(
        id: _str(m['id']),
        kind: ContentKind.values.firstWhere(
          (k) => k.name == _str(m['kind']),
          orElse: () => ContentKind.text,
        ),
        title: _str(m['title']),
        content: _str(m['content']),
        url: _str(m['url']),
        caption: _str(m['caption']),
        data: m['data'] is Map
            ? Map<String, dynamic>.from(m['data'] as Map)
            : null,
      );
}

class CourseLesson {
  CourseLesson({
    required this.id,
    required this.title,
    this.description = '',
    this.duration = '15 min',
    List<ContentBlock>? blocks,
  }) : blocks = blocks ?? [];

  final String id;
  String title;
  String description;
  String duration;
  final List<ContentBlock> blocks;

  String get preview => blocks
      .map((b) => b.content)
      .where((s) => s.trim().isNotEmpty)
      .join('\n\n');

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'duration': duration,
        'blocks': [for (final b in blocks) b.toMap()],
      };

  factory CourseLesson.fromMap(Map<String, dynamic> m) => CourseLesson(
        id: _str(m['id']),
        title: _str(m['title']),
        description: _str(m['description']),
        duration: _str(m['duration'], '15 min'),
        blocks: _maps(m['blocks']).map(ContentBlock.fromMap).toList(),
      );
}

class CourseModule {
  CourseModule({
    required this.id,
    required this.title,
    this.description = '',
    List<CourseLesson>? lessons,
  }) : lessons = lessons ?? [];

  final String id;
  String title;
  String description;
  final List<CourseLesson> lessons;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'lessons': [for (final l in lessons) l.toMap()],
      };

  factory CourseModule.fromMap(Map<String, dynamic> m) => CourseModule(
        id: _str(m['id']),
        title: _str(m['title']),
        description: _str(m['description']),
        lessons: _maps(m['lessons']).map(CourseLesson.fromMap).toList(),
      );
}

class LiveSession {
  LiveSession({
    required this.id,
    required this.title,
    this.date = '',
    this.time = '',
    this.mode = 'En l\u00EDnea',
    this.url = '',
    this.description = '',
  });

  final String id;
  String title;
  String date;
  String time;
  String mode;
  String url;
  String description;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'date': date,
        'time': time,
        'mode': mode,
        'url': url,
        'description': description,
      };

  factory LiveSession.fromMap(Map<String, dynamic> m) => LiveSession(
        id: _str(m['id']),
        title: _str(m['title']),
        date: _str(m['date']),
        time: _str(m['time']),
        mode: _str(m['mode'], 'En l\u00EDnea'),
        url: _str(m['url']),
        description: _str(m['description']),
      );
}

/// Aviso o novedad que el profesor publica en un curso.
class CourseNews {
  CourseNews({
    required this.id,
    required this.title,
    this.body = '',
    this.createdAt = 0,
  });

  final String id;
  String title;
  String body;
  int createdAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'createdAt': createdAt,
      };

  factory CourseNews.fromMap(Map<String, dynamic> m) => CourseNews(
        id: _str(m['id']),
        title: _str(m['title']),
        body: _str(m['body']),
        createdAt: _int(m['createdAt']),
      );
}

// ------------------------------------------------------------ evaluaciones

/// Tipos de pregunta disponibles.
const Map<String, String> kQuestionTypes = {
  'mc': 'Opcion multiple',
  'tf': 'Verdadero o falso',
  'match': 'Emparejar',
  'fill': 'Completar espacios',
};

/// Tipos disponibles en las preguntas dentro de una leccion (ademas de los
/// del examen, admiten respuesta abierta).
const Map<String, String> kInlineQuestionTypes = {
  ...kQuestionTypes,
  'open': 'Respuesta abierta',
};

/// Par de un ejercicio de emparejamiento (concepto y su definicion).
class MatchPair {
  MatchPair({this.left = '', this.right = ''});

  String left;
  String right;

  Map<String, dynamic> toMap() => {'l': left, 'r': right};

  factory MatchPair.fromMap(Map<String, dynamic> m) =>
      MatchPair(left: _str(m['l']), right: _str(m['r']));
}

/// Criterio de la rubrica que se muestra antes de la evaluacion.
class RubricCriterion {
  RubricCriterion({
    required this.id,
    this.title = '',
    this.description = '',
    this.points = 1,
  });

  final String id;
  String title;
  String description;
  int points;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'points': points,
      };

  factory RubricCriterion.fromMap(Map<String, dynamic> m) => RubricCriterion(
        id: _str(m['id']),
        title: _str(m['title']),
        description: _str(m['description']),
        points: _int(m['points'], 1),
      );
}

/// Pregunta de una evaluacion.
/// type: mc (opcion multiple), tf (verdadero o falso), match (emparejar),
/// fill (completar espacios, marcados en el texto como [[respuesta]]).
class QuizQuestion {
  QuizQuestion({
    required this.id,
    this.type = 'mc',
    this.text = '',
    List<String>? options,
    this.correctIndex = 0,
    this.explanation = '',
    this.points = 1,
    List<MatchPair>? pairs,
  })  : options = options ?? [],
        pairs = pairs ?? [];

  final String id;
  String type;
  String text;

  /// Opciones de mc. En tf el indice 0 es Verdadero y el 1 es Falso.
  final List<String> options;
  int correctIndex;

  /// Retroalimentacion opcional que ve el alumno al revisar.
  String explanation;
  int points;
  final List<MatchPair> pairs;

  /// true si la pregunta esta completa y puede mostrarse en el examen.
  bool get isValid {
    if (text.trim().isEmpty) return false;
    switch (type) {
      case 'tf':
        return correctIndex == 0 || correctIndex == 1;
      case 'match':
        return pairs.length >= 2 &&
            pairs.every(
              (p) => p.left.trim().isNotEmpty && p.right.trim().isNotEmpty,
            );
      case 'fill':
        return RegExp(r'\[\[(.+?)\]\]').hasMatch(text);
      case 'open':
        return true;
      default:
        if (correctIndex < 0 || correctIndex >= options.length) return false;
        return options.where((o) => o.trim().isNotEmpty).length >= 2 &&
            options[correctIndex].trim().isNotEmpty;
    }
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'text': text,
        'options': List<String>.of(options),
        'correctIndex': correctIndex,
        'explanation': explanation,
        'points': points,
        'pairs': [for (final p in pairs) p.toMap()],
      };

  factory QuizQuestion.fromMap(Map<String, dynamic> m) => QuizQuestion(
        id: _str(m['id']),
        type: _str(m['type'], 'mc'),
        text: _str(m['text']),
        options: _strings(m['options']),
        correctIndex: _int(m['correctIndex']),
        explanation: _str(m['explanation']),
        points: _int(m['points'], 1),
        pairs: _maps(m['pairs']).map(MatchPair.fromMap).toList(),
      );
}

class CourseEvaluation {
  CourseEvaluation({
    required this.id,
    required this.title,
    this.description = '',
    this.required = false,
    this.questions = 0,
    this.passingScore = 70,
    this.timeLimitMinutes = 0,
    this.maxAttempts = 0,
    this.shuffleQuestions = false,
    this.shuffleOptions = true,
    this.showFeedback = true,
    this.proctored = false,
    this.maxViolations = 3,
    List<RubricCriterion>? rubric,
    List<QuizQuestion>? items,
  })  : rubric = rubric ?? [],
        items = items ?? [];

  final String id;
  String title;

  /// Instrucciones que ve el alumno antes de comenzar.
  String description;
  bool required;

  /// Valor heredado. Si hay preguntas cargadas se usa questionCount.
  int questions;

  /// Calificacion minima (0 a 100) para aprobar.
  int passingScore;

  /// Minutos disponibles (0 = sin limite). Al terminar se entrega sola.
  int timeLimitMinutes;

  /// Intentos permitidos (0 = ilimitados).
  int maxAttempts;
  bool shuffleQuestions;
  bool shuffleOptions;

  /// Si es true, al terminar se muestran las respuestas correctas y la
  /// retroalimentacion de cada pregunta.
  bool showFeedback;

  /// Evaluacion supervisada: detecta salidas de la pantalla y bloquea
  /// copiar y pegar.
  bool proctored;

  /// Salidas permitidas antes de entregar automaticamente.
  int maxViolations;
  final List<RubricCriterion> rubric;
  final List<QuizQuestion> items;

  List<QuizQuestion> get validItems =>
      items.where((q) => q.isValid).toList();

  int get questionCount => items.isNotEmpty ? items.length : questions;

  int get totalPoints => validItems.fold(0, (a, q) => a + q.points);

  int get rubricPoints => rubric.fold(0, (a, r) => a + r.points);

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'required': required,
        'questions': items.length,
        'passingScore': passingScore,
        'timeLimitMinutes': timeLimitMinutes,
        'maxAttempts': maxAttempts,
        'shuffleQuestions': shuffleQuestions,
        'shuffleOptions': shuffleOptions,
        'showFeedback': showFeedback,
        'proctored': proctored,
        'maxViolations': maxViolations,
        'rubric': [for (final r in rubric) r.toMap()],
        'items': [for (final q in items) q.toMap()],
      };

  factory CourseEvaluation.fromMap(Map<String, dynamic> m) => CourseEvaluation(
        id: _str(m['id']),
        title: _str(m['title']),
        description: _str(m['description']),
        required: _bool(m['required']),
        questions: _int(m['questions']),
        passingScore: _int(m['passingScore'], 70),
        timeLimitMinutes: _int(m['timeLimitMinutes']),
        maxAttempts: _int(m['maxAttempts']),
        shuffleQuestions: _bool(m['shuffleQuestions']),
        shuffleOptions: _bool(m['shuffleOptions'], true),
        showFeedback: _bool(m['showFeedback'], true),
        proctored: _bool(m['proctored']),
        maxViolations: _int(m['maxViolations'], 3),
        rubric: _maps(m['rubric']).map(RubricCriterion.fromMap).toList(),
        items: _maps(m['items']).map(QuizQuestion.fromMap).toList(),
      );
}

/// Un intento de evaluacion del alumno.
class AttemptRecord {
  AttemptRecord({
    this.score = 0,
    this.startedAt = 0,
    this.endedAt = 0,
    this.violations = 0,
    this.auto = false,
    List<String>? log,
  }) : log = log ?? [];

  final int score;
  final int startedAt;
  final int endedAt;

  /// Salidas de la pantalla registradas durante el intento.
  final int violations;

  /// true si se entrego sola (tiempo agotado o demasiadas salidas).
  final bool auto;
  final List<String> log;

  Map<String, dynamic> toMap() => {
        'sc': score,
        'st': startedAt,
        'en': endedAt,
        'vi': violations,
        'au': auto,
        'lg': List<String>.of(log),
      };

  factory AttemptRecord.fromMap(Map<String, dynamic> m) => AttemptRecord(
        score: _int(m['sc']),
        startedAt: _int(m['st']),
        endedAt: _int(m['en']),
        violations: _int(m['vi']),
        auto: _bool(m['au']),
        log: _strings(m['lg']),
      );
}

// ---------------------------------------------------------------- progreso

/// Seguimiento de lo que el alumno realmente vio en una leccion.
class LessonProgress {
  LessonProgress({
    this.seconds = 0,
    Set<String>? viewedBlocks,
    Map<String, int>? watchedSeconds,
    Map<String, int>? durations,
    Map<String, int>? openedAt,
    Map<String, Map<String, dynamic>>? answers,
  })  : viewedBlocks = viewedBlocks ?? <String>{},
        watchedSeconds = watchedSeconds ?? <String, int>{},
        durations = durations ?? <String, int>{},
        openedAt = openedAt ?? <String, int>{},
        answers = answers ?? <String, Map<String, dynamic>>{};

  /// Segundos de estudio activo (app abierta y con interaccion).
  int seconds;

  /// Bloques de texto o imagen que aparecieron en pantalla.
  final Set<String> viewedBlocks;

  /// Segundos reproducidos de cada video (adelantar no suma).
  final Map<String, int> watchedSeconds;

  /// Duracion en segundos de cada video.
  final Map<String, int> durations;

  /// Momento en que abrio cada enlace, documento o programa.
  final Map<String, int> openedAt;

  /// Respuestas a las preguntas de la leccion, por id de bloque.
  /// Claves: op (abierta a las), v (respuesta), f (mejor fraccion), n (intentos),
  /// t (ultimo intento), to (se agoto el tiempo).
  final Map<String, Map<String, dynamic>> answers;

  Map<String, dynamic> toMap() => {
        's': seconds,
        'v': viewedBlocks.toList(),
        'w': Map<String, int>.of(watchedSeconds),
        'd': Map<String, int>.of(durations),
        'o': Map<String, int>.of(openedAt),
        'qa': {
          for (final e in answers.entries) e.key: Map<String, dynamic>.of(e.value),
        },
      };

  static Map<String, int> _intMap(Object? raw) {
    final out = <String, int>{};
    if (raw is Map) {
      raw.forEach((k, v) => out[k.toString()] = _int(v));
    }
    return out;
  }

  factory LessonProgress.fromMap(Map<String, dynamic> m) => LessonProgress(
        seconds: _int(m['s']),
        viewedBlocks: _strings(m['v']).toSet(),
        watchedSeconds: _intMap(m['w']),
        durations: _intMap(m['d']),
        openedAt: _intMap(m['o']),
        answers: _answersFrom(m['qa']),
      );

  static Map<String, Map<String, dynamic>> _answersFrom(Object? raw) {
    final out = <String, Map<String, dynamic>>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) out[k.toString()] = Map<String, dynamic>.from(v);
      });
    }
    return out;
  }
}

/// Avance de un estudiante en un curso. Se guarda en learning_enrollments.
class CourseProgress {
  CourseProgress({
    required this.courseId,
    this.userId = '',
    this.userName = '',
    this.userEmail = '',
    this.updatedAt = 0,
    this.newsSeenAt = 0,
    Set<String>? completedLessonIds,
    Set<String>? passedEvaluationIds,
    Map<String, int>? evaluationScores,
    this.enrolledAt = 0,
    this.certificateFolio = '',
    this.certificateIssuedAt = 0,
    this.lastLessonId = '',
    Map<String, LessonProgress>? lessons,
    Map<String, double>? scrollOffsets,
    Map<String, int>? videoPositions,
    Map<String, String>? notes,
    Map<String, List<AttemptRecord>>? attempts,
  })  : completedLessonIds = completedLessonIds ?? <String>{},
        passedEvaluationIds = passedEvaluationIds ?? <String>{},
        evaluationScores = evaluationScores ?? <String, int>{},
        lessons = lessons ?? <String, LessonProgress>{},
        scrollOffsets = scrollOffsets ?? <String, double>{},
        videoPositions = videoPositions ?? <String, int>{},
        notes = notes ?? <String, String>{},
        attempts = attempts ?? <String, List<AttemptRecord>>{};

  final String courseId;

  /// Datos del alumno (los ve el profesor en su panel).
  String userId;
  String userName;
  String userEmail;

  /// Ultima vez que se guardo avance (milisegundos).
  int updatedAt;

  /// Cuando el alumno vio por ultima vez los avisos del curso.
  int newsSeenAt;
  final Set<String> completedLessonIds;
  final Set<String> passedEvaluationIds;

  /// Mejor calificacion (0 a 100) por evaluacion.
  final Map<String, int> evaluationScores;
  int enrolledAt;
  String certificateFolio;
  int certificateIssuedAt;

  /// Seguimiento por leccion, y punto donde se quedo el alumno.
  final Map<String, LessonProgress> lessons;
  String lastLessonId;
  final Map<String, double> scrollOffsets;
  final Map<String, int> videoPositions;

  /// Apuntes personales por leccion (clave _general: apuntes del curso).
  final Map<String, String> notes;

  /// Intentos de cada evaluacion (calificacion, salidas y bitacora).
  final Map<String, List<AttemptRecord>> attempts;

  bool get certificateIssued => certificateFolio.isNotEmpty;

  Map<String, dynamic> toMap(String userId, String userName,
          {String userEmail = ''}) =>
      {
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
        'newsSeenAt': newsSeenAt,
        'courseId': courseId,
        'enrolledAt': enrolledAt,
        'completedLessonIds': completedLessonIds.toList(),
        'passedEvaluationIds': passedEvaluationIds.toList(),
        'evaluationScores': Map<String, int>.of(evaluationScores),
        'certificateFolio': certificateFolio,
        'certificateIssuedAt': certificateIssuedAt,
        'lastLessonId': lastLessonId,
        'lessons': {
          for (final e in lessons.entries) e.key: e.value.toMap(),
        },
        'scrollOffsets': Map<String, double>.of(scrollOffsets),
        'videoPositions': Map<String, int>.of(videoPositions),
        'notes': Map<String, String>.of(notes),
        'attempts': {
          for (final e in attempts.entries)
            e.key: [for (final a in e.value) a.toMap()],
        },
      };

  factory CourseProgress.fromMap(Map<String, dynamic> m) {
    final scores = <String, int>{};
    final raw = m['evaluationScores'];
    if (raw is Map) {
      raw.forEach((k, v) => scores[k.toString()] = _int(v));
    }
    return CourseProgress(
      courseId: _str(m['courseId']),
      userId: _str(m['userId']),
      userName: _str(m['userName']),
      userEmail: _str(m['userEmail']),
      updatedAt: _int(m['updatedAt']),
      newsSeenAt: _int(m['newsSeenAt']),
      completedLessonIds: _strings(m['completedLessonIds']).toSet(),
      passedEvaluationIds: _strings(m['passedEvaluationIds']).toSet(),
      evaluationScores: scores,
      enrolledAt: _int(m['enrolledAt']),
      certificateFolio: _str(m['certificateFolio']),
      certificateIssuedAt: _int(m['certificateIssuedAt']),
      lastLessonId: _str(m['lastLessonId']),
      lessons: _lessonsFrom(m['lessons']),
      scrollOffsets: _doubleMap(m['scrollOffsets']),
      videoPositions: LessonProgress._intMap(m['videoPositions']),
      notes: _stringMap(m['notes']),
      attempts: _attemptsFrom(m['attempts']),
    );
  }

  static Map<String, List<AttemptRecord>> _attemptsFrom(Object? raw) {
    final out = <String, List<AttemptRecord>>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List) {
          out[k.toString()] = [
            for (final a in v)
              if (a is Map) AttemptRecord.fromMap(Map<String, dynamic>.from(a)),
          ];
        }
      });
    }
    return out;
  }

  static Map<String, LessonProgress> _lessonsFrom(Object? raw) {
    final out = <String, LessonProgress>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) {
          out[k.toString()] = LessonProgress.fromMap(Map<String, dynamic>.from(v));
        }
      });
    }
    return out;
  }

  static Map<String, double> _doubleMap(Object? raw) {
    final out = <String, double>{};
    if (raw is Map) {
      raw.forEach((k, v) => out[k.toString()] = _dbl(v));
    }
    return out;
  }

  static Map<String, String> _stringMap(Object? raw) {
    final out = <String, String>{};
    if (raw is Map) {
      raw.forEach((k, v) => out[k.toString()] = _str(v));
    }
    return out;
  }
}

/// Datos de un certificado emitido (documento learning_certificates).
class CertificateData {
  const CertificateData({
    required this.folio,
    required this.studentName,
    required this.courseTitle,
    required this.instructor,
    required this.duration,
    required this.issuedAt,
    required this.percent,
  });

  final String folio;
  final String studentName;
  final String courseTitle;
  final String instructor;
  final String duration;
  final DateTime issuedAt;
  final int percent;

  factory CertificateData.fromMap(Map<String, dynamic> m) => CertificateData(
        folio: _str(m['folio']),
        studentName: _str(m['studentName']),
        courseTitle: _str(m['courseTitle']),
        instructor: _str(m['instructor']),
        duration: _str(m['duration']),
        issuedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['issuedAtMs'])),
        percent: _int(m['percent']),
      );
}

// ------------------------------------------------------------------ tareas

/// Tarea tipo Classroom: instrucciones, fecha de entrega y rubrica.
class CourseAssignment {
  CourseAssignment({
    required this.id,
    required this.title,
    this.instructions = '',
    this.dueAt = 0,
    this.points = 100,
    this.allowText = true,
    this.allowFile = true,
    this.allowLink = true,
    this.allowLate = true,
    this.required = false,
    List<RubricCriterion>? rubric,
  }) : rubric = rubric ?? [];

  final String id;
  String title;
  String instructions;

  /// Fecha limite en milisegundos (0 = sin fecha).
  int dueAt;
  int points;
  bool allowText;
  bool allowFile;
  bool allowLink;

  /// Si es false, no se aceptan entregas despues de la fecha limite.
  bool allowLate;

  /// Si es true, hay que entregarla y aprobarla para el certificado.
  bool required;
  final List<RubricCriterion> rubric;

  int get rubricPoints => rubric.fold(0, (a, r) => a + r.points);

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'instructions': instructions,
        'dueAt': dueAt,
        'points': points,
        'allowText': allowText,
        'allowFile': allowFile,
        'allowLink': allowLink,
        'allowLate': allowLate,
        'required': required,
        'rubric': [for (final r in rubric) r.toMap()],
      };

  factory CourseAssignment.fromMap(Map<String, dynamic> m) => CourseAssignment(
        id: _str(m['id']),
        title: _str(m['title']),
        instructions: _str(m['instructions']),
        dueAt: _int(m['dueAt']),
        points: _int(m['points'], 100),
        allowText: _bool(m['allowText'], true),
        allowFile: _bool(m['allowFile'], true),
        allowLink: _bool(m['allowLink'], true),
        allowLate: _bool(m['allowLate'], true),
        required: _bool(m['required']),
        rubric: _maps(m['rubric']).map(RubricCriterion.fromMap).toList(),
      );
}

/// Archivo adjunto en una entrega.
class SubmittedFile {
  const SubmittedFile({required this.name, required this.url});

  final String name;
  final String url;

  Map<String, dynamic> toMap() => {'n': name, 'u': url};

  factory SubmittedFile.fromMap(Map<String, dynamic> m) =>
      SubmittedFile(name: _str(m['n']), url: _str(m['u']));
}

/// Entrega de un alumno (documento de learning_submissions).
class AssignmentSubmission {
  AssignmentSubmission({
    required this.id,
    required this.courseId,
    required this.assignmentId,
    required this.userId,
    this.userName = '',
    this.ownerId = '',
    this.text = '',
    this.link = '',
    List<SubmittedFile>? files,
    this.submittedAt = 0,
    this.status = 'submitted',
    this.late = false,
    this.score,
    Map<String, int>? rubricScores,
    this.feedback = '',
    this.gradedAt = 0,
  })  : files = files ?? [],
        rubricScores = rubricScores ?? <String, int>{};

  final String id;
  final String courseId;
  final String assignmentId;
  final String userId;
  String userName;

  /// Profesor dueno del curso (permite que el vea las entregas).
  String ownerId;
  String text;
  String link;
  List<SubmittedFile> files;
  int submittedAt;

  /// submitted (entregada), graded (calificada), returned (devuelta).
  String status;
  bool late;
  double? score;
  Map<String, int> rubricScores;
  String feedback;
  int gradedAt;

  bool get isGraded => status == 'graded';

  Map<String, dynamic> toMap() => {
        'courseId': courseId,
        'assignmentId': assignmentId,
        'userId': userId,
        'userName': userName,
        'ownerId': ownerId,
        'text': text,
        'link': link,
        'files': [for (final f in files) f.toMap()],
        'submittedAt': submittedAt,
        'status': status,
        'late': late,
        if (score != null) 'score': score,
        'rubricScores': Map<String, int>.of(rubricScores),
        'feedback': feedback,
        'gradedAt': gradedAt,
      };

  factory AssignmentSubmission.fromMap(Map<String, dynamic> m, String id) {
    final scores = <String, int>{};
    final raw = m['rubricScores'];
    if (raw is Map) {
      raw.forEach((k, v) => scores[k.toString()] = _int(v));
    }
    return AssignmentSubmission(
      id: id,
      courseId: _str(m['courseId']),
      assignmentId: _str(m['assignmentId']),
      userId: _str(m['userId']),
      userName: _str(m['userName']),
      ownerId: _str(m['ownerId']),
      text: _str(m['text']),
      link: _str(m['link']),
      files: _maps(m['files']).map(SubmittedFile.fromMap).toList(),
      submittedAt: _int(m['submittedAt']),
      status: _str(m['status'], 'submitted'),
      late: _bool(m['late']),
      score: m['score'] is num ? (m['score'] as num).toDouble() : null,
      rubricScores: scores,
      feedback: _str(m['feedback']),
      gradedAt: _int(m['gradedAt']),
    );
  }
}

// ------------------------------------------------------------------- clips / reels

class LocalCourseClip {
  LocalCourseClip({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.videoUrl = '',
    this.thumbnailUrl = '',
    this.courseId = '',
    this.courseTitle = '',
    this.likes = 124,
    this.startSeconds = 0,
    this.durationSeconds = 15,
  });

  final String id;
  String title;
  String subtitle;
  String videoUrl;
  String thumbnailUrl;
  String courseId;
  String courseTitle;
  int likes;
  int startSeconds;
  int durationSeconds;

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'videoUrl': videoUrl,
        'thumbnailUrl': thumbnailUrl,
        'courseId': courseId,
        'courseTitle': courseTitle,
        'likes': likes,
        'startSeconds': startSeconds,
        'durationSeconds': durationSeconds,
      };

  factory LocalCourseClip.fromMap(Map<String, dynamic> m) => LocalCourseClip(
        id: _str(m['id']),
        title: _str(m['title']),
        subtitle: _str(m['subtitle']),
        videoUrl: _str(m['videoUrl']),
        thumbnailUrl: _str(m['thumbnailUrl']),
        courseId: _str(m['courseId']),
        courseTitle: _str(m['courseTitle']),
        likes: _int(m['likes'], 124),
        startSeconds: _int(m['startSeconds'], 0),
        durationSeconds: _int(m['durationSeconds'], 15),
      );
}

// ------------------------------------------------------------------- curso

class LocalCourse {
  LocalCourse({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    this.summary = '',
    this.career = 'Todas las carreras',
    this.level = kLevelBasic,
    this.modality = 'modulos',
    this.duration = '10 horas',
    this.price = 0,
    this.currency = 'MXN',
    this.published = true,
    this.certificate = true,
    this.videoUrl = '',
    this.instructor = '',
    this.coverUrl = '',
    this.enrolled = 0,
    this.rating = 0,
    this.ratingCount = 0,
    this.certificateMinProgress = 100,
    this.certificateRequiresEvaluations = true,
    this.sequential = true,
    this.ownerId = '',
    this.ownerName = '',
    this.createdAt = 0,
    List<String>? objectives,
    List<String>? requirements,
    List<CourseModule>? modules,
    List<LiveSession>? sessions,
    List<CourseEvaluation>? evaluations,
    List<CourseAssignment>? assignments,
    List<CourseNews>? news,
    List<LocalCourseClip>? clips,
  })  : news = news ?? [],
        objectives = objectives ?? [],
        requirements = requirements ?? [],
        modules = modules ?? [],
        sessions = sessions ?? [],
        evaluations = evaluations ?? [],
        assignments = assignments ?? [],
        clips = clips ?? [];

  final String id;
  String title;
  String category;
  String description;
  String summary;
  String career;
  String level;
  String modality;
  String duration;
  double price;
  String currency;
  bool published;
  bool certificate;
  String videoUrl;

  /// Nombre del docente (vacio si aun no se asigna).
  String instructor;

  /// URL de portada. Vacio: se muestra una portada generada por categoria.
  String coverUrl;

  /// Total de inscritos y valoracion promedio (0 = sin resenas).
  /// No se escriben desde el editor: los actualiza el servicio.
  int enrolled;
  double rating;
  int ratingCount;

  /// Porcentaje minimo de avance (0 a 100) para obtener el certificado.
  int certificateMinProgress;

  /// Si es true, las evaluaciones marcadas como requeridas deben aprobarse.
  bool certificateRequiresEvaluations;

  /// Si es true, cada leccion se abre cuando la anterior esta completa.
  bool sequential;

  /// Usuario (uid de Firebase) que creo el curso y su nombre.
  String ownerId;
  String ownerName;
  int createdAt;

  final List<String> objectives;
  final List<String> requirements;
  final List<CourseModule> modules;
  final List<LiveSession> sessions;

  /// Avisos y novedades del curso (el mas reciente al final).
  final List<CourseNews> news;
  final List<CourseEvaluation> evaluations;
  final List<CourseAssignment> assignments;
  final List<LocalCourseClip> clips;

  int get lessonCount =>
      modules.fold(0, (sum, module) => sum + module.lessons.length);
  bool get isLive => modality == 'en_linea';
  bool get isFree => price == 0;
  List<CourseEvaluation> get requiredEvaluations =>
      evaluations.where((e) => e.required).toList();

  /// Carreras a las que va dirigido el curso (guardadas separadas por |).
  List<String> get careerList {
    final parts = career
        .split('|')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parts.isEmpty ? ['Todas las carreras'] : parts;
  }

  /// true si el curso aplica a la carrera indicada.
  bool targetsCareer(String name) =>
      careerList.contains('Todas las carreras') || careerList.contains(name);

  /// Contenido editable del curso. Excluye enrolled, rating y ratingCount.
  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category,
        'description': description,
        'summary': summary,
        'career': career,
        'level': level,
        'modality': modality,
        'duration': duration,
        'price': price,
        'currency': currency,
        'published': published,
        'certificate': certificate,
        'videoUrl': videoUrl,
        'instructor': instructor,
        'coverUrl': coverUrl,
        'certificateMinProgress': certificateMinProgress,
        'certificateRequiresEvaluations': certificateRequiresEvaluations,
        'sequential': sequential,
        'ownerId': ownerId,
        'ownerName': ownerName,
        'createdAt': createdAt,
        'objectives': List<String>.of(objectives),
        'requirements': List<String>.of(requirements),
        'modules': [for (final m in modules) m.toMap()],
        'sessions': [for (final s in sessions) s.toMap()],
        'evaluations': [for (final e in evaluations) e.toMap()],
        'assignments': [for (final a in assignments) a.toMap()],
        'news': [for (final n in news) n.toMap()],
        'clips': [for (final c in clips) c.toMap()],
      };

  factory LocalCourse.fromMap(Map<String, dynamic> m, String id) =>
      LocalCourse(
        id: id,
        title: _str(m['title']),
        category: _str(m['category'], 'Sin categoria'),
        description: _str(m['description']),
        summary: _str(m['summary']),
        career: _str(m['career'], 'Todas las carreras'),
        level: _str(m['level'], kLevelBasic),
        modality: _str(m['modality'], 'modulos'),
        duration: _str(m['duration'], '10 horas'),
        price: _dbl(m['price']),
        currency: _str(m['currency'], 'MXN'),
        published: _bool(m['published']),
        certificate: _bool(m['certificate'], true),
        videoUrl: _str(m['videoUrl']),
        instructor: _str(m['instructor']),
        coverUrl: _str(m['coverUrl']),
        enrolled: _int(m['enrolled']),
        rating: _dbl(m['rating']),
        ratingCount: _int(m['ratingCount']),
        certificateMinProgress: _int(m['certificateMinProgress'], 100),
        certificateRequiresEvaluations:
            _bool(m['certificateRequiresEvaluations'], true),
        sequential: _bool(m['sequential'], true),
        ownerId: _str(m['ownerId']),
        ownerName: _str(m['ownerName']),
        createdAt: _int(m['createdAt']),
        objectives: _strings(m['objectives']),
        requirements: _strings(m['requirements']),
        modules: _maps(m['modules']).map(CourseModule.fromMap).toList(),
        sessions: _maps(m['sessions']).map(LiveSession.fromMap).toList(),
        evaluations:
            _maps(m['evaluations']).map(CourseEvaluation.fromMap).toList(),
        assignments:
            _maps(m['assignments']).map(CourseAssignment.fromMap).toList(),
        news: _maps(m['news']).map(CourseNews.fromMap).toList(),
        clips: _maps(m['clips']).map(LocalCourseClip.fromMap).toList(),
      );

  /// Copia todos los datos de [o] en este objeto, conservando la identidad
  /// (el editor y las pantallas abiertas siguen apuntando a la misma instancia).
  void updateFrom(LocalCourse o) {
    title = o.title;
    category = o.category;
    description = o.description;
    summary = o.summary;
    career = o.career;
    level = o.level;
    modality = o.modality;
    duration = o.duration;
    price = o.price;
    currency = o.currency;
    published = o.published;
    certificate = o.certificate;
    videoUrl = o.videoUrl;
    instructor = o.instructor;
    coverUrl = o.coverUrl;
    enrolled = o.enrolled;
    rating = o.rating;
    ratingCount = o.ratingCount;
    certificateMinProgress = o.certificateMinProgress;
    certificateRequiresEvaluations = o.certificateRequiresEvaluations;
    sequential = o.sequential;
    ownerId = o.ownerId;
    ownerName = o.ownerName;
    createdAt = o.createdAt;
    objectives
      ..clear()
      ..addAll(o.objectives);
    requirements
      ..clear()
      ..addAll(o.requirements);
    // Se actualizan en su lugar los modulos, lecciones y bloques que ya
    // existen (mismo id) para que una pantalla abierta, como el editor de
    // contenido, siga escribiendo sobre los objetos que se guardan.
    _mergeById<CourseModule>(modules, o.modules, (m) => m.id, (a, b) {
      a.title = b.title;
      a.description = b.description;
      _mergeById<CourseLesson>(a.lessons, b.lessons, (l) => l.id, (x, y) {
        x.title = y.title;
        x.description = y.description;
        x.duration = y.duration;
        _mergeById<ContentBlock>(x.blocks, y.blocks, (k) => k.id, (p, q) {
          p.kind = q.kind;
          p.title = q.title;
          p.content = q.content;
          p.url = q.url;
          p.caption = q.caption;
          p.data = q.data;
        });
      });
    });
    sessions
      ..clear()
      ..addAll(o.sessions);
    evaluations
      ..clear()
      ..addAll(o.evaluations);
    assignments
      ..clear()
      ..addAll(o.assignments);
    news
      ..clear()
      ..addAll(o.news);
    clips
      ..clear()
      ..addAll(o.clips);
  }
}

/// Reemplaza el contenido de [target] por [incoming] conservando las
/// instancias que ya existian con el mismo id (se copian sus datos).
void _mergeById<T>(
  List<T> target,
  List<T> incoming,
  String Function(T item) idOf,
  void Function(T current, T fresh) copy,
) {
  final old = <String, T>{for (final t in target) idOf(t): t};
  final next = <T>[];
  for (final n in incoming) {
    final o = old[idOf(n)];
    if (o != null && !identical(o, n)) {
      copy(o, n);
      next.add(o);
    } else {
      next.add(n);
    }
  }
  target
    ..clear()
    ..addAll(next);
}
