import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/foundation.dart';

import '../models/local_course.dart';
import '../models/inline_question.dart';
import 'certificate_pdf.dart';
import 'exam_engine.dart';

/// Resultado de entregar una evaluacion.
class EvaluationResult {
  const EvaluationResult({
    required this.correct,
    required this.total,
    required this.score,
    required this.passed,
    required this.fractions,
    this.auto = false,
    this.violations = 0,
  });

  /// Preguntas totalmente correctas y total de preguntas.
  final int correct;
  final int total;

  /// Calificacion de 0 a 100.
  final int score;
  final bool passed;

  /// Fraccion de acierto (0 a 1) de cada pregunta, por id.
  final Map<String, double> fractions;

  /// true si se entrego sola (tiempo agotado o demasiadas salidas).
  final bool auto;
  final int violations;
}

/// Estado compartido del modulo de cursos, guardado en Firebase.
///
/// Colecciones (todas nuevas, no tocan las existentes de red_teso):
/// - learning_courses/{courseId}: contenido del curso (modulos, lecciones,
///   sesiones, evaluaciones).
/// - learning_enrollments/{uid}_{courseId}: inscripcion y avance del alumno.
/// - learning_certificates/{folio}: certificados emitidos (verificables).
///
/// Los cambios del editor se detectan comparando el curso con la ultima
/// version guardada, por eso las pantallas solo llaman a changed().
class LocalCourseStore extends ChangeNotifier {
  LocalCourseStore._();

  static final LocalCourseStore instance = LocalCourseStore._();

  static const String coursesCol = 'learning_courses';
  static const String enrollCol = 'learning_enrollments';
  static const String certCol = 'learning_certificates';
  static const String subCol = 'learning_submissions';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  final List<LocalCourse> courses = [];
  final Map<String, CourseProgress> _progress = {};
  final Map<String, String> _lastSaved = {};
  final Map<String, Set<String>> _idsBySource = {};
  final Set<String> _remoteIds = {};
  final Set<String> _localOnly = {};
  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _syncTimer;

  String? _uid;
  String _role = '';
  String userName = '';

  /// true mientras llegan los primeros datos de Firestore.
  bool loading = false;

  /// Ultimo error de lectura o escritura, para mostrarlo en pantalla.
  String? error;

  // ------------------------------------------------------------- sesion

  String? get uid => _uid;
  String get role => _role;
  bool get isAttached => _uid != null;
  bool get isAdmin => _role == 'admin';
  bool get isTeacher => _role == 'profesor' || _role == 'admin';
  bool get canEnroll => _role == 'alumno';

  bool canEdit(LocalCourse c) => isAdmin || (isTeacher && c.ownerId == _uid);

  /// Cursos que el usuario puede editar (los suyos, o todos si es admin).
  List<LocalCourse> get manageableCourses =>
      courses.where(canEdit).toList(growable: false);

  /// Conecta el modulo con el usuario que inicio sesion. Se puede llamar
  /// varias veces: si el usuario y el rol no cambian, no hace nada.
  Future<void> attach({
    required String uid,
    required String role,
    String name = '',
  }) async {
    final r = role.trim().toLowerCase();
    if (_uid == uid && _role == r && _subs.isNotEmpty) return;

    await detach();
    _uid = uid;
    _role = r;
    userName = name.trim();
    loading = true;
    error = null;
    notifyListeners();

    if (userName.isEmpty) {
      try {
        final d = await _db.collection('users').doc(uid).get();
        userName = (d.data()?['name'] ?? '').toString().trim();
      } catch (e) {
        debugPrint('No se pudo leer el nombre del usuario: $e');
      }
    }

    final col = _db.collection(coursesCol);
    if (isAdmin) {
      _listenCourses('all', col);
    } else {
      _listenCourses('pub', col.where('published', isEqualTo: true));
      if (r == 'profesor') {
        _listenCourses('own', col.where('ownerId', isEqualTo: uid));
      }
    }
    _subs.add(
      _db
          .collection(enrollCol)
          .where('userId', isEqualTo: uid)
          .snapshots()
          .listen(_onEnrollments, onError: _onError),
    );
    final subs = _db.collection(subCol);
    if (r == 'alumno') {
      _subs.add(
        subs
            .where('userId', isEqualTo: uid)
            .snapshots()
            .listen(_onMySubmissions, onError: _onError),
      );
    } else if (isAdmin) {
      _subs.add(subs.snapshots().listen(_onTeacherSubmissions, onError: _onError));
    } else if (r == 'profesor') {
      _subs.add(
        subs
            .where('ownerId', isEqualTo: uid)
            .snapshots()
            .listen(_onTeacherSubmissions, onError: _onError),
      );
    }
  }

  /// Cierra las suscripciones y limpia los datos (cierre de sesion).
  Future<void> detach() async {
    final pendingProgress = _progressTimers.keys.toList();
    for (final t in _progressTimers.values) {
      t.cancel();
    }
    _progressTimers.clear();
    for (final id in pendingProgress) {
      await _saveProgress(id);
    }
    if (_syncTimer?.isActive ?? false) {
      _syncTimer!.cancel();
      await _syncNow();
    }
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    courses.clear();
    _progress.clear();
    _mySubs.clear();
    _teacherSubs.clear();
    _lastSaved.clear();
    _idsBySource.clear();
    _remoteIds.clear();
    _localOnly.clear();
    _uid = null;
    _role = '';
    userName = '';
    loading = false;
    error = null;
    notifyListeners();
  }

  // ------------------------------------------------------------- lectura

  void _listenCourses(String source, Query<Map<String, dynamic>> query) {
    _subs.add(
      query.snapshots().listen(
        (snap) => _onCourses(source, snap),
        onError: _onError,
      ),
    );
  }

  void _onError(Object e) {
    loading = false;
    if (e is FirebaseException) {
      error =
          'No se pudieron leer los datos (${e.code}). Revisa las reglas de Firestore.';
    } else {
      error = 'No se pudieron leer los datos: $e';
    }
    notifyListeners();
  }

  void _onCourses(String source, QuerySnapshot<Map<String, dynamic>> snap) {
    final ids = <String>{};
    for (final d in snap.docs) {
      ids.add(d.id);
      _upsert(d.id, d.data());
    }
    _idsBySource[source] = ids;

    final alive = <String>{for (final s in _idsBySource.values) ...s};
    courses.removeWhere((c) {
      if (_localOnly.contains(c.id)) return false;
      final gone = !alive.contains(c.id);
      if (gone) {
        _lastSaved.remove(c.id);
        _remoteIds.remove(c.id);
      }
      return gone;
    });
    courses.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    loading = false;
    error = null;
    notifyListeners();
  }

  void _upsert(String id, Map<String, dynamic> data) {
    final parsed = LocalCourse.fromMap(data, id);
    final json = canonicalJson(parsed.toMap());
    _remoteIds.add(id);
    _localOnly.remove(id);

    final index = courses.indexWhere((c) => c.id == id);
    if (index < 0) {
      courses.add(parsed);
      _lastSaved[id] = json;
      return;
    }

    final existing = courses[index];
    // Contadores que escriben otros usuarios.
    existing.enrolled = parsed.enrolled;
    existing.rating = parsed.rating;
    existing.ratingCount = parsed.ratingCount;

    // Si hay cambios locales sin guardar, no se pisan.
    final localDirty = _lastSaved[id] != canonicalJson(existing.toMap());
    if (localDirty) return;
    if (_lastSaved[id] != json) {
      existing.updateFrom(parsed);
      _lastSaved[id] = json;
    }
  }

  void _onEnrollments(QuerySnapshot<Map<String, dynamic>> snap) {
    final next = <String, CourseProgress>{};
    for (final d in snap.docs) {
      final p = CourseProgress.fromMap(d.data());
      if (p.courseId.isEmpty) continue;
      // Los cambios locales aun pendientes mandan sobre el servidor.
      if ((d.metadata.hasPendingWrites || _progressTimers.containsKey(p.courseId)) &&
          _progress.containsKey(p.courseId)) {
        next[p.courseId] = _progress[p.courseId]!;
      } else {
        next[p.courseId] = p;
      }
    }
    _progress
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  // ----------------------------------------------------------------- tareas

  void _onMySubmissions(QuerySnapshot<Map<String, dynamic>> snap) {
    _mySubs.clear();
    for (final d in snap.docs) {
      final s = AssignmentSubmission.fromMap(d.data(), d.id);
      _mySubs['${s.courseId}|${s.assignmentId}'] = s;
    }
    notifyListeners();
  }

  void _onTeacherSubmissions(QuerySnapshot<Map<String, dynamic>> snap) {
    _teacherSubs
      ..clear()
      ..addAll([
        for (final d in snap.docs) AssignmentSubmission.fromMap(d.data(), d.id),
      ]);
    notifyListeners();
  }

  /// Entrega del alumno actual para una tarea (o null si no ha entregado).
  AssignmentSubmission? mySubmission(LocalCourse c, CourseAssignment a) =>
      _mySubs['${c.id}|${a.id}'];

  /// Entregas de una tarea (vista del profesor), las mas recientes primero.
  List<AssignmentSubmission> submissionsOf(LocalCourse c, CourseAssignment a) {
    final list = _teacherSubs
        .where((s) => s.courseId == c.id && s.assignmentId == a.id)
        .toList();
    list.sort((x, y) => y.submittedAt.compareTo(x.submittedAt));
    return list;
  }

  /// Entregas del curso que esperan calificacion.
  int pendingGrading(LocalCourse c, [CourseAssignment? a]) => _teacherSubs
      .where((s) =>
          s.courseId == c.id &&
          s.status == 'submitted' &&
          (a == null || s.assignmentId == a.id))
      .length;

  bool isPastDue(CourseAssignment a) =>
      a.dueAt > 0 && DateTime.now().millisecondsSinceEpoch > a.dueAt;

  /// Entrega (o vuelve a entregar) una tarea. Devuelve null si salio bien o
  /// el motivo del error.
  Future<String?> submitAssignment(
    LocalCourse c,
    CourseAssignment a, {
    String text = '',
    String link = '',
    List<SubmittedFile> files = const [],
  }) async {
    if (!canEnroll || _uid == null) return 'Solo los alumnos pueden entregar tareas.';
    if (!isEnrolled(c)) return 'Inscribete al curso para entregar tareas.';
    final existing = mySubmission(c, a);
    if (existing != null && existing.isGraded) {
      return 'Esta tarea ya fue calificada.';
    }
    final late = isPastDue(a);
    if (late && !a.allowLate) return 'La fecha de entrega ya paso.';
    if (text.trim().isEmpty && link.trim().isEmpty && files.isEmpty) {
      return 'Agrega texto, un enlace o un archivo.';
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final name = userName.isEmpty ? 'Alumno' : userName;
    final id = '${c.id}_${a.id}_$_uid';
    try {
      final ref = _db.collection(subCol).doc(id);
      if (existing == null) {
        await ref.set(
          AssignmentSubmission(
            id: id,
            courseId: c.id,
            assignmentId: a.id,
            userId: _uid!,
            userName: name,
            ownerId: c.ownerId,
            text: text.trim(),
            link: link.trim(),
            files: files,
            submittedAt: now,
            status: 'submitted',
            late: late,
          ).toMap(),
        );
      } else {
        await ref.update({
          'text': text.trim(),
          'link': link.trim(),
          'files': [for (final f in files) f.toMap()],
          'submittedAt': now,
          'status': 'submitted',
          'late': late,
          'userName': name,
        });
      }
      return null;
    } on FirebaseException catch (e) {
      return 'No se pudo entregar la tarea (${e.code}).';
    }
  }

  /// El profesor califica una entrega, o la devuelve para que se corrija.
  Future<String?> gradeSubmission(
    AssignmentSubmission s, {
    required double score,
    required Map<String, int> rubricScores,
    required String feedback,
    required bool returned,
  }) async {
    if (!isTeacher) return 'Solo el profesor puede calificar.';
    try {
      await _db.collection(subCol).doc(s.id).update({
        'score': score,
        'rubricScores': rubricScores,
        'feedback': feedback,
        'status': returned ? 'returned' : 'graded',
        'gradedAt': DateTime.now().millisecondsSinceEpoch,
      });
      return null;
    } on FirebaseException catch (e) {
      return 'No se pudo guardar la calificacion (${e.code}).';
    }
  }

  // ------------------------------------------------------ cursos (escritura)

  void _touch() {
    notifyListeners();
    _scheduleSync();
  }

  void _scheduleSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 700), _syncNow);
  }

  Future<void> _syncNow() async {
    for (final c in List<LocalCourse>.of(courses)) {
      if (!canEdit(c)) continue;
      final err = await _writeCourse(c);
      if (err != null) {
        error = err;
        notifyListeners();
      } else if (error != null && error!.startsWith('No se pudo guardar')) {
        error = null;
        notifyListeners();
      }
    }
  }

  /// Escribe un curso en Firestore solo si cambio. Devuelve null si todo
  /// salio bien, o el mensaje de error.
  Future<String?> _writeCourse(LocalCourse c) async {
    final json = canonicalJson(c.toMap());
    if (_lastSaved[c.id] == json) return null;

    final previous = _lastSaved[c.id];
    _lastSaved[c.id] = json;
    try {
      final ref = _db.collection(coursesCol).doc(c.id);
      final data = c.toMap();
      data['updatedAt'] = FieldValue.serverTimestamp();
      if (_remoteIds.contains(c.id)) {
        await ref.update(data);
      } else {
        data['enrolled'] = 0;
        await ref.set(data);
        _remoteIds.add(c.id);
        _localOnly.remove(c.id);
      }
      return null;
    } on FirebaseException catch (e) {
      _restore(c.id, previous);
      final hint = e.code == 'permission-denied'
          ? 'Faltan permisos: publica las reglas de Firestore y revisa que tu usuario sea profesor.'
          : 'Revisa tu conexion a internet.';
      return 'No se pudo guardar "${c.title}" (${e.code}). $hint';
    } catch (e) {
      _restore(c.id, previous);
      return 'No se pudo guardar "${c.title}": $e';
    }
  }

  /// Guarda el curso ahora mismo y espera la respuesta de Firebase.
  /// Devuelve null si se guardo, o el motivo del fallo.
  Future<String?> saveCourse(LocalCourse c) async {
    if (!isAttached) {
      return 'El modulo no esta conectado a tu sesion. Entra desde ConectaTEC Aprende.';
    }
    if (!canEdit(c)) {
      return 'Tu usuario no puede editar este curso (rol: ${_role.isEmpty ? 'sin rol' : _role}).';
    }
    _syncTimer?.cancel();
    final err = await _writeCourse(c);
    error = err;
    notifyListeners();
    return err;
  }

  /// JSON canonico de un curso: claves ordenadas y numeros enteros sin
  /// decimales. Firestore devuelve los mapas con otro orden de claves y el
  /// web convierte 16.0 en 16; sin esto el eco de nuestra propia escritura
  /// parecia un cambio remoto, se reemplazaban modulos, lecciones y bloques
  /// por copias nuevas y lo que el profesor escribia despues se perdia (por
  /// eso habia que guardar dos veces).
  @visibleForTesting
  static String canonicalJson(Map<String, dynamic> m) => jsonEncode(_sortDeep(m));

  static Object? _sortDeep(Object? v) {
    if (v is Map) {
      final keys = [for (final k in v.keys) k.toString()]..sort();
      return {for (final k in keys) k: _sortDeep(v[k])};
    }
    if (v is List) return [for (final e in v) _sortDeep(e)];
    if (v is double && v.isFinite && v == v.truncateToDouble()) {
      return v.toInt();
    }
    return v;
  }

  void _restore(String id, String? previous) {
    if (previous == null) {
      _lastSaved.remove(id);
    } else {
      _lastSaved[id] = previous;
    }
  }

  void addCourse(LocalCourse course) {
    course.ownerId = _uid ?? '';
    course.ownerName = userName;
    if (course.createdAt == 0) {
      course.createdAt = DateTime.now().millisecondsSinceEpoch;
    }
    if (course.instructor.trim().isEmpty) course.instructor = userName;
    courses.insert(0, course);
    _localOnly.add(course.id);
    _touch();
  }

  /// Las pantallas llaman a changed() despues de modificar un curso.
  void changed() => _touch();

  void addModule(LocalCourse c, String title) {
    c.modules.add(CourseModule(id: _id(), title: title));
    _touch();
  }

  void addLesson(CourseModule m, String title) {
    m.lessons.add(CourseLesson(id: _id(), title: title));
    _touch();
  }

  void addBlock(CourseLesson l, ContentKind kind) {
    l.blocks.add(ContentBlock(id: _id(), kind: kind));
    _touch();
  }

  void removeCourse(LocalCourse c) {
    final id = c.id;
    final wasRemote = _remoteIds.contains(id);
    courses.remove(c);
    _lastSaved.remove(id);
    _localOnly.remove(id);
    _remoteIds.remove(id);
    notifyListeners();
    if (wasRemote && canEdit(c)) {
      _db.collection(coursesCol).doc(id).delete().catchError((Object e) {
        error = 'No se pudo eliminar el curso: $e';
        notifyListeners();
      });
    }
  }

  // ------------------------------------------------- inscripcion y avance

  String _enrollId(String courseId) => '${_uid}_$courseId';

  bool isEnrolled(LocalCourse c) => _progress.containsKey(c.id);

  Future<void> enroll(LocalCourse c) async {
    if (!canEnroll || _uid == null || isEnrolled(c)) return;
    final p = CourseProgress(
      courseId: c.id,
      enrolledAt: DateTime.now().millisecondsSinceEpoch,
    );
    _progress[c.id] = p;
    c.enrolled += 1;
    notifyListeners();
    try {
      await _db
          .collection(enrollCol)
          .doc(_enrollId(c.id))
          .set(p.toMap(_uid!, userName, userEmail: _myEmail));
      await _db
          .collection(coursesCol)
          .doc(c.id)
          .update({'enrolled': FieldValue.increment(1)});
    } on FirebaseException catch (e) {
      error = 'No se pudo registrar la inscripcion (${e.code}).';
      notifyListeners();
    }
  }

  Future<void> _saveProgress(String courseId) async {
    final p = _progress[courseId];
    if (p == null || _uid == null) return;
    try {
      await _db
          .collection(enrollCol)
          .doc(_enrollId(courseId))
          .set(p.toMap(_uid!, userName, userEmail: _myEmail),
              SetOptions(merge: true));
    } on FirebaseException catch (e) {
      error = 'No se pudo guardar tu avance (${e.code}).';
      notifyListeners();
    }
  }

  /// Avisos del curso que el alumno aun no ha visto.
  int unreadNews(LocalCourse c) {
    final p = _progress[c.id];
    if (p == null) return 0;
    return c.news.where((n) => n.createdAt > p.newsSeenAt).length;
  }

  int newsSeenAt(LocalCourse c) => _progress[c.id]?.newsSeenAt ?? 0;

  /// Marca todos los avisos de los cursos inscritos como vistos.
  void markAllNewsSeen() {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final c in courses) {
      final p = _progress[c.id];
      if (p == null || c.news.isEmpty) continue;
      if (c.news.every((n) => n.createdAt <= p.newsSeenAt)) continue;
      p.newsSeenAt = now;
      _scheduleProgressSave(c.id);
    }
    notifyListeners();
  }

  bool isLessonDone(LocalCourse c, String lessonId) =>
      _progress[c.id]?.completedLessonIds.contains(lessonId) ?? false;

  // ---------------------------------------- seguimiento automatico

  final Map<String, Timer> _progressTimers = {};
  final Map<String, AssignmentSubmission> _mySubs = {};
  final List<AssignmentSubmission> _teacherSubs = [];

  void _scheduleProgressSave(String courseId) {
    _progressTimers[courseId]?.cancel();
    _progressTimers[courseId] = Timer(const Duration(seconds: 4), () {
      _progressTimers.remove(courseId);
      _saveProgress(courseId);
    });
  }

  /// Guarda ya el avance pendiente (por ejemplo al salir del aula).
  Future<void> flushProgress(LocalCourse c) async {
    final t = _progressTimers.remove(c.id);
    if (t == null) return;
    t.cancel();
    await _saveProgress(c.id);
  }

  /// Seguimiento de una leccion, o null si el usuario no esta inscrito.
  LessonProgress? lessonProgress(LocalCourse c, String lessonId) {
    final p = _progress[c.id];
    if (p == null) return null;
    return p.lessons.putIfAbsent(lessonId, () => LessonProgress());
  }

  /// Avisa que el seguimiento cambio y debe guardarse (con retraso).
  void markProgressDirty(LocalCourse c) {
    if (_progress.containsKey(c.id)) _scheduleProgressSave(c.id);
  }

  /// La completa el sistema cuando detecta que el alumno vio el contenido.
  /// No hay boton para marcarla a mano.
  bool completeLesson(LocalCourse c, String lessonId) {
    final p = _progress[c.id];
    if (p == null || p.completedLessonIds.contains(lessonId)) return false;
    p.completedLessonIds.add(lessonId);
    _progressTimers.remove(c.id)?.cancel();
    notifyListeners();
    _saveProgress(c.id);
    return true;
  }

  // ------------------------------------ preguntas dentro de las lecciones

  /// Respuesta guardada de una pregunta de leccion (o null si no la abrio).
  Map<String, dynamic>? inlineAnswer(
    LocalCourse c,
    String lessonId,
    String blockId,
  ) =>
      _progress[c.id]?.lessons[lessonId]?.answers[blockId];

  /// Marca el momento en que el alumno abrio una pregunta con tiempo.
  void openInlineQuestion(LocalCourse c, String lessonId, String blockId) {
    final lp = lessonProgress(c, lessonId);
    if (lp == null) return;
    final entry = lp.answers.putIfAbsent(blockId, () => <String, dynamic>{});
    if (entry['op'] == null) {
      entry['op'] = DateTime.now().millisecondsSinceEpoch;
      _progressTimers.remove(c.id)?.cancel();
      _saveProgress(c.id);
    }
  }

  /// Registra una respuesta. Devuelve la fraccion de acierto de este intento
  /// (null en respuesta abierta, que no se califica sola).
  double? submitInlineAnswer(
    LocalCourse c,
    String lessonId,
    String blockId,
    InlineQuestion iq,
    Object? answer, {
    bool timedOut = false,
  }) {
    final lp = lessonProgress(c, lessonId);
    if (lp == null) return null;
    final q = iq.question;
    final entry = lp.answers.putIfAbsent(blockId, () => <String, dynamic>{});
    final tries = (entry['n'] is num ? (entry['n'] as num).toInt() : 0) + 1;
    final double? fraction = q.type == 'open' ? null : gradeQuestion(q, answer);

    entry['n'] = tries;
    entry['v'] = encodeAnswer(q.type, answer);
    entry['t'] = DateTime.now().millisecondsSinceEpoch;
    entry['to'] = timedOut;
    if (fraction != null) {
      final best = entry['f'] is num ? (entry['f'] as num).toDouble() : 0.0;
      entry['f'] = fraction > best ? fraction : best;
    }
    entry.remove('op');

    _progressTimers.remove(c.id)?.cancel();
    notifyListeners();
    _saveProgress(c.id);
    return fraction;
  }

  /// Puntos obtenidos y posibles en las preguntas con valor del curso.
  ({double earned, int possible}) inlinePoints(LocalCourse c) {
    var earned = 0.0;
    var possible = 0;
    for (final m in c.modules) {
      for (final l in m.lessons) {
        for (final b in l.blocks) {
          if (b.kind != ContentKind.question) continue;
          final iq = InlineQuestion.fromBlock(b);
          if (!iq.graded || !iq.question.isValid) continue;
          possible += iq.points;
          final f = inlineAnswer(c, l.id, b.id)?['f'];
          if (f is num) earned += f.toDouble() * iq.points;
        }
      }
    }
    return (earned: earned, possible: possible);
  }

  List<CourseLesson> _flatLessons(LocalCourse c) => [
        for (final m in c.modules)
          for (final l in m.lessons) l,
      ];

  /// Con avance secuencial, una leccion se abre cuando la anterior esta
  /// completa. Sin inscripcion (vista del profesor) todo esta abierto.
  bool isLessonUnlocked(LocalCourse c, CourseLesson lesson) {
    if (!c.sequential || !isEnrolled(c)) return true;
    final all = _flatLessons(c);
    final index = all.indexOf(lesson);
    for (var i = 0; i < index; i++) {
      if (!isLessonDone(c, all[i].id)) return false;
    }
    return true;
  }

  /// Primera leccion que el alumno aun no completa.
  CourseLesson? nextPendingLesson(LocalCourse c) {
    for (final l in _flatLessons(c)) {
      if (!isLessonDone(c, l.id)) return l;
    }
    return null;
  }

  int completedInModule(LocalCourse c, CourseModule m) =>
      m.lessons.where((l) => isLessonDone(c, l.id)).length;

  /// Avance del modulo de 0 a 100.
  int percentInModule(LocalCourse c, CourseModule m) {
    if (m.lessons.isEmpty) return 0;
    return (completedInModule(c, m) * 100 / m.lessons.length).floor();
  }

  // ------------------------------------------------------ reanudar

  String? lastLessonId(LocalCourse c) {
    final id = _progress[c.id]?.lastLessonId;
    return (id == null || id.isEmpty) ? null : id;
  }

  void setLastLesson(LocalCourse c, String lessonId) {
    final p = _progress[c.id];
    if (p == null || p.lastLessonId == lessonId) return;
    p.lastLessonId = lessonId;
    _scheduleProgressSave(c.id);
  }

  double scrollOffset(LocalCourse c, String lessonId) =>
      _progress[c.id]?.scrollOffsets[lessonId] ?? 0;

  void saveScroll(LocalCourse c, String lessonId, double offset) {
    final p = _progress[c.id];
    if (p == null) return;
    p.scrollOffsets[lessonId] = offset;
    _scheduleProgressSave(c.id);
  }

  int videoPosition(LocalCourse c, String blockId) =>
      _progress[c.id]?.videoPositions[blockId] ?? 0;

  void saveVideoPosition(LocalCourse c, String blockId, int ms) {
    final p = _progress[c.id];
    if (p == null) return;
    p.videoPositions[blockId] = ms;
    _scheduleProgressSave(c.id);
  }

  // ------------------------------------------------------ apuntes

  String noteFor(LocalCourse c, String key) => _progress[c.id]?.notes[key] ?? '';

  void setNote(LocalCourse c, String key, String text) {
    final p = _progress[c.id];
    if (p == null) return;
    p.notes[key] = text;
    _scheduleProgressSave(c.id);
  }

  int completedLessons(LocalCourse c) {
    final p = _progress[c.id];
    if (p == null) return 0;
    final ids = <String>{
      for (final m in c.modules)
        for (final l in m.lessons) l.id,
    };
    return p.completedLessonIds.where(ids.contains).length;
  }

  /// Avance de 0 a 100.
  int percentFor(LocalCourse c) {
    final total = c.lessonCount;
    if (total == 0) return 0;
    return (completedLessons(c) * 100 / total).floor();
  }

  // ------------------------------------------------------- evaluaciones

  /// Mejor calificacion del alumno en la evaluacion, o null si no la ha hecho.
  int? bestScore(LocalCourse c, CourseEvaluation e) =>
      _progress[c.id]?.evaluationScores[e.id];

  bool isEvaluationPassed(LocalCourse c, CourseEvaluation e) =>
      _progress[c.id]?.passedEvaluationIds.contains(e.id) ?? false;

  /// Intentos del alumno en una evaluacion.
  List<AttemptRecord> attemptsOf(LocalCourse c, CourseEvaluation e) =>
      List<AttemptRecord>.of(_progress[c.id]?.attempts[e.id] ?? const []);

  int attemptsUsed(LocalCourse c, CourseEvaluation e) =>
      _progress[c.id]?.attempts[e.id]?.length ?? 0;

  /// Intentos que le quedan, o null si son ilimitados.
  int? attemptsLeft(LocalCourse c, CourseEvaluation e) {
    if (e.maxAttempts <= 0) return null;
    final left = e.maxAttempts - attemptsUsed(c, e);
    return left < 0 ? 0 : left;
  }

  /// Califica el intento, guarda el mejor resultado y la bitacora (salidas de
  /// pantalla incluidas). La calificacion se calcula en el dispositivo.
  EvaluationResult submitExam(
    LocalCourse c,
    CourseEvaluation e,
    ExamSession session,
    Map<String, Object?> answers, {
    required int startedAt,
    int violations = 0,
    bool auto = false,
    List<String> log = const [],
  }) {
    final grade = gradeExam(session, answers);
    final passed =
        session.questions.isNotEmpty && grade.score >= e.passingScore;

    final p = _progress[c.id];
    if (p != null) {
      final best = p.evaluationScores[e.id] ?? -1;
      if (grade.score > best) p.evaluationScores[e.id] = grade.score;
      if (passed) p.passedEvaluationIds.add(e.id);
      p.attempts.putIfAbsent(e.id, () => <AttemptRecord>[]).add(
            AttemptRecord(
              score: grade.score,
              startedAt: startedAt,
              endedAt: DateTime.now().millisecondsSinceEpoch,
              violations: violations,
              auto: auto,
              log: log.take(25).toList(),
            ),
          );
      _progressTimers.remove(c.id)?.cancel();
      notifyListeners();
      _saveProgress(c.id);
    }
    return EvaluationResult(
      correct: grade.fullyCorrect,
      total: session.questions.length,
      score: grade.score,
      passed: passed,
      fractions: grade.fractions,
      auto: auto,
      violations: violations,
    );
  }

  // ------------------------------------------------------- certificado

  bool meetsCertificateRequirements(LocalCourse c) {
    final p = _progress[c.id];
    if (p == null) return false;
    if (percentFor(c) < c.certificateMinProgress) return false;
    if (c.certificateRequiresEvaluations) {
      for (final e in c.requiredEvaluations) {
        if (!p.passedEvaluationIds.contains(e.id)) return false;
      }
    }
    // Las tareas requeridas deben estar calificadas con al menos el 60%.
    for (final a in c.assignments) {
      if (!a.required) continue;
      final sub = mySubmission(c, a);
      if (sub == null || !sub.isGraded || a.points <= 0) return false;
      if ((sub.score ?? 0) < a.points * 0.6) return false;
    }
    return true;
  }

  CertificateState certificateStateFor(LocalCourse c) {
    if (!c.certificate) return CertificateState.notOffered;
    final p = _progress[c.id];
    if (p != null && p.certificateIssued) return CertificateState.issued;
    if (meetsCertificateRequirements(c)) return CertificateState.eligible;
    return CertificateState.locked;
  }

  /// Datos del certificado del usuario para el curso, si ya lo obtuvo.
  CertificateData? certificateDataFor(LocalCourse c) {
    final p = _progress[c.id];
    if (p == null || !p.certificateIssued) return null;
    return CertificateData(
      folio: p.certificateFolio,
      studentName: userName.isEmpty ? 'Alumno' : userName,
      courseTitle: c.title,
      instructor: c.instructor.isEmpty ? c.ownerName : c.instructor,
      duration: c.duration,
      issuedAt: DateTime.fromMillisecondsSinceEpoch(p.certificateIssuedAt),
      percent: percentFor(c),
    );
  }

  /// Emite el certificado si se cumplen los requisitos. Devuelve el folio,
  /// o null si no se pudo emitir.
  Future<String?> issueCertificate(LocalCourse c) async {
    final p = _progress[c.id];
    if (p == null || _uid == null || !c.certificate) return null;
    if (p.certificateIssued) return p.certificateFolio;
    if (!meetsCertificateRequirements(c)) return null;

    final folio = _newFolio();
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      await _db.collection(certCol).doc(folio).set({
        'folio': folio,
        'userId': _uid,
        'studentName': userName.isEmpty ? 'Alumno' : userName,
        'courseId': c.id,
        'courseTitle': c.title,
        'instructor': c.instructor.isEmpty ? c.ownerName : c.instructor,
        'duration': c.duration,
        'percent': percentFor(c),
        'issuedAtMs': now,
        'issuedAt': FieldValue.serverTimestamp(),
      });
      p.certificateFolio = folio;
      p.certificateIssuedAt = now;
      notifyListeners();
      await _saveProgress(c.id);
      await _queueCertificateEmail(c);
      return folio;
    } on FirebaseException catch (e) {
      error = 'No se pudo emitir el certificado (${e.code}).';
      notifyListeners();
      return null;
    }
  }

  String get _myEmail {
    try {
      return FirebaseAuth.instance.currentUser?.email ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Escribe en la coleccion `mail` el correo con el certificado. Lo envia la
  /// extension "Trigger Email" de Firebase (requiere plan Blaze). Si la
  /// extension no esta instalada, el documento queda sin procesar y no pasa
  /// nada mas. Nunca interrumpe la emision del certificado.
  Future<void> _queueCertificateEmail(LocalCourse c) async {
    final to = _myEmail;
    final data = certificateDataFor(c);
    if (to.isEmpty || data == null) return;
    try {
      final message = <String, dynamic>{
        'subject': 'Tu certificado de ${c.title}',
        'text':
            'Felicidades ${data.studentName}. Concluiste el curso "${c.title}". '
            'Tu folio es ${data.folio}. Puedes descargar el certificado en PDF desde la app, '
            'en la pestana Certificado del curso.',
        'html': '<p>Felicidades <b>${_esc(data.studentName)}</b>.</p>'
            '<p>Concluiste el curso <b>${_esc(c.title)}</b>.</p>'
            '<p>Folio: <b>${data.folio}</b></p>'
            '<p>Tambien lo encuentras en la app, en la pestana Certificado del curso.</p>',
      };
      try {
        final bytes = await CertificatePdf.build(data);
        if (bytes.length < 600 * 1024) {
          message['attachments'] = [
            {
              'filename': 'certificado-${data.folio}.pdf',
              'content': base64Encode(bytes),
              'encoding': 'base64',
              'contentType': 'application/pdf',
            },
          ];
        }
      } catch (e) {
        debugPrint('No se pudo adjuntar el PDF: $e');
      }
      await _db.collection('mail').add({
        'to': [to],
        'userId': _uid,
        'message': message,
      });
    } catch (e) {
      debugPrint('No se pudo encolar el correo: $e');
    }
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  // ------------------------------------------------ panel del profesor

  /// Alumnos inscritos en un curso con su avance. Solo profesor dueno o admin.
  Future<List<CourseProgress>> loadRoster(LocalCourse c) async {
    if (!canEdit(c)) return const [];
    final q = await _db
        .collection(enrollCol)
        .where('courseId', isEqualTo: c.id)
        .get();
    final out = <CourseProgress>[];
    for (final d in q.docs) {
      final m = d.data();
      final p = CourseProgress.fromMap(m);
      if (p.userId.isEmpty) p.userId = (m['userId'] ?? '').toString();
      out.add(p);
    }
    return out;
  }

  /// Busca un certificado por folio. Devuelve null si no existe.
  Future<CertificateData?> verifyCertificate(String folio) async {
    final clean = folio.trim().toUpperCase();
    if (clean.isEmpty) return null;
    final d = await _db.collection(certCol).doc(clean).get();
    final data = d.data();
    if (!d.exists || data == null) return null;
    return CertificateData.fromMap(data);
  }

  static String _newFolio() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    final code =
        List.generate(8, (_) => chars[rnd.nextInt(chars.length)]).join();
    return 'CT-${DateTime.now().year}-$code';
  }

  static String _id() => DateTime.now().microsecondsSinceEpoch.toString();
}
