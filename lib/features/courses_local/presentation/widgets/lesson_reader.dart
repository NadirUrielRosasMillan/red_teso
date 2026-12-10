import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/local_course_store.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'content_viewer.dart';
import '../../models/inline_question.dart';
import '../../models/rich_doc.dart';
import 'course_widgets.dart';

/// Clave de los apuntes generales del curso (no ligados a una leccion).
const String kGeneralNoteKey = '_general';

/// Reglas con las que el sistema decide que una leccion fue vista.
class LessonRules {
  LessonRules._();

  static int _words(String s) =>
      s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

  /// Tiempo minimo de estudio activo, segun el contenido de la leccion.
  static int minSeconds(CourseLesson l) {
    var s = 8.0;
    for (final b in l.blocks) {
      s += (b.kind == ContentKind.rich
              ? RichDoc.fromMap(b.data).wordCount
              : _words(b.content)) *
          0.12;
      if (b.kind == ContentKind.image) s += 5;
      if (b.kind == ContentKind.document || b.kind == ContentKind.program) {
        s += 3;
      }
      if (b.kind == ContentKind.question) s += 10;
    }
    return s.clamp(8, 300).round();
  }

  /// Espera para los enlaces de YouTube: dentro de YouTube no se puede
  /// verificar, asi que se pide el 60% de la duracion declarada de la leccion.
  static int youtubeWaitSeconds(CourseLesson l) {
    final m = RegExp(r'\d+').firstMatch(l.duration);
    final minutes = m == null ? 5 : int.parse(m.group(0)!);
    return (minutes * 60 * 0.6).clamp(30, 1200).round();
  }

  static bool hasContent(ContentBlock b) {
    if (b.kind == ContentKind.question) {
      return InlineQuestion.fromBlock(b).question.isValid;
    }
    if (b.kind == ContentKind.rich) return RichDoc.fromMap(b.data).hasContent;
    if (b.kind == ContentKind.text) return b.content.trim().isNotEmpty;
    return b.url.trim().isNotEmpty;
  }

  static LessonStatus evaluate(CourseLesson l, LessonProgress lp, int nowMs) {
    final blocks = <BlockStatus>[];
    for (final b in l.blocks) {
      if (!hasContent(b)) continue;
      final name = b.title.trim().isEmpty ? contentKindLabel(b.kind) : b.title;
      if (b.kind == ContentKind.question) {
        // Solo las preguntas obligatorias condicionan la leccion.
        if (!InlineQuestion.fromBlock(b).required) continue;
        final answered = lp.answers[b.id]?['n'] != null;
        blocks.add(BlockStatus(
          label: answered ? 'Pregunta respondida' : 'Pregunta pendiente',
          done: answered,
          fraction: answered ? 1 : 0,
        ));
        continue;
      }
      switch (b.kind) {
        case ContentKind.question:
          break;
        case ContentKind.rich:
        case ContentKind.text:
        case ContentKind.image:
          final done = lp.viewedBlocks.contains(b.id);
          blocks.add(BlockStatus(
            label: done ? '$name visto' : '$name por ver',
            done: done,
            fraction: done ? 1 : 0,
          ));
          break;
        case ContentKind.video:
          final dur = lp.durations[b.id] ?? 0;
          final watched = lp.watchedSeconds[b.id] ?? 0;
          final need = dur > 0 ? (dur * 0.9).ceil() : 30;
          final f = (watched / need).clamp(0.0, 1.0).toDouble();
          blocks.add(BlockStatus(
            label: 'Video ${(f * 100).round()}%',
            done: f >= 1,
            fraction: f,
          ));
          break;
        case ContentKind.youtube:
          final opened = lp.openedAt[b.id];
          final need = youtubeWaitSeconds(l);
          final f = opened == null
              ? 0.0
              : (((nowMs - opened) / 1000) / need).clamp(0.0, 1.0).toDouble();
          blocks.add(BlockStatus(
            label: opened == null ? 'YouTube sin abrir' : 'YouTube ${(f * 100).round()}%',
            done: f >= 1,
            fraction: f,
          ));
          break;
        case ContentKind.document:
        case ContentKind.program:
          final done = lp.openedAt.containsKey(b.id);
          blocks.add(BlockStatus(
            label: done ? '$name abierto' : '$name sin abrir',
            done: done,
            fraction: done ? 1 : 0,
          ));
          break;
      }
    }
    final minSec = minSeconds(l);
    return LessonStatus(
      blocks: blocks,
      seconds: lp.seconds,
      minSeconds: minSec,
    );
  }
}

class BlockStatus {
  const BlockStatus({
    required this.label,
    required this.done,
    required this.fraction,
  });

  final String label;
  final bool done;
  final double fraction;
}

class LessonStatus {
  const LessonStatus({
    required this.blocks,
    required this.seconds,
    required this.minSeconds,
  });

  final List<BlockStatus> blocks;
  final int seconds;
  final int minSeconds;

  bool get timeDone => seconds >= minSeconds;

  bool get complete => blocks.every((b) => b.done) && timeDone;

  double get overall {
    final time = (seconds / minSeconds).clamp(0.0, 1.0).toDouble();
    final sum = blocks.fold<double>(0, (a, b) => a + b.fraction) + time;
    return sum / (blocks.length + 1);
  }
}

/// Campo de apuntes personales con aspecto de nota.
class NoteField extends StatefulWidget {
  const NoteField({
    super.key,
    required this.initial,
    required this.onChanged,
    this.hint = 'Escribe tus apuntes aqui...',
    this.minLines = 3,
  });

  final String initial;
  final ValueChanged<String> onChanged;
  final String hint;
  final int minLines;

  @override
  State<NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<NoteField> {
  late final TextEditingController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctl,
      minLines: widget.minLines,
      maxLines: 12,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: widget.hint,
        filled: true,
        fillColor: CoursesColors.wine50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: CoursesColors.wine200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: CoursesColors.wine200),
        ),
      ),
    );
  }
}

/// Lector de una leccion. Si [track] es true (alumno inscrito) detecta lo que
/// realmente vio: texto e imagenes en pantalla, videos reproducidos, archivos
/// abiertos y tiempo de estudio activo. Cuando todo se cumple, completa la
/// leccion sola. Tambien guarda el punto donde se quedo (scroll y video).
class LessonReader extends StatefulWidget {
  const LessonReader({
    super.key,
    required this.course,
    required this.lesson,
    required this.track,
    required this.onOpenLesson,
    this.onBack,
    this.previous,
    this.next,
    this.moduleTitle = '',
    this.moduleNumber = 0,
    this.lessonNumber = 0,
    this.lessonTotal = 0,
  });

  final LocalCourse course;
  final CourseLesson lesson;
  final bool track;
  final ValueChanged<CourseLesson> onOpenLesson;
  final VoidCallback? onBack;
  final CourseLesson? previous;
  final CourseLesson? next;
  final String moduleTitle;
  final int moduleNumber;
  final int lessonNumber;
  final int lessonTotal;

  @override
  State<LessonReader> createState() => _LessonReaderState();
}

class _LessonReaderState extends State<LessonReader>
    with WidgetsBindingObserver {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _listKey = GlobalKey();
  final Map<String, GlobalKey> _keys = {};
  final Map<String, int> _seenTicks = {};
  final Set<String> _topSeen = {};
  final Set<String> _bottomSeen = {};
  Timer? _timer;
  Timer? _restore;
  DateTime _lastTouch = DateTime.now();
  bool _resumed = true;
  int _ticks = 0;

  LocalCourseStore get _store => LocalCourseStore.instance;

  @override
  void initState() {
    super.initState();
    if (!widget.track) return;
    WidgetsBinding.instance.addObserver(this);
    _store.setLastLesson(widget.course, widget.lesson.id);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _restore = Timer(const Duration(milliseconds: 500), () {
      final off = _store.scrollOffset(widget.course, widget.lesson.id);
      if (off > 0 && _scroll.hasClients) {
        final max = _scroll.position.maxScrollExtent;
        _scroll.jumpTo(off > max ? max : off);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _restore?.cancel();
    if (widget.track) {
      WidgetsBinding.instance.removeObserver(this);
      if (_scroll.hasClients) {
        _store.saveScroll(widget.course, widget.lesson.id, _scroll.offset);
      }
      _store.flushProgress(widget.course);
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
  }

  void _touch() => _lastTouch = DateTime.now();

  bool get _active =>
      _resumed && DateTime.now().difference(_lastTouch).inSeconds < 90;

  void _tick() {
    if (!mounted || !widget.track) return;
    final c = widget.course;
    final l = widget.lesson;
    final lp = _store.lessonProgress(c, l.id);
    if (lp == null) return;
    final done = _store.isLessonDone(c, l.id);

    var changed = false;
    if (!done) {
      if (_active) {
        lp.seconds += 1;
        changed = true;
      }
      if (_checkVisibility(lp)) changed = true;
    }
    _ticks++;
    if (changed && _ticks % 5 == 0) _store.markProgressDirty(c);

    if (!done) {
      final status = LessonRules.evaluate(
        l,
        lp,
        DateTime.now().millisecondsSinceEpoch,
      );
      if (status.complete) {
        _store.completeLesson(c, l.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Leccion completada. Ya puedes continuar.')),
        );
      }
    }
    if (changed && mounted) setState(() {});
  }

  /// Marca como vistos los bloques de texto, imagen y contenido enriquecido
  /// cuando el alumno vio su inicio y su final en pantalla (un contenido largo
  /// obliga a recorrerlo hasta el final).
  bool _checkVisibility(LessonProgress lp) {
    final listBox = _listKey.currentContext?.findRenderObject();
    if (listBox is! RenderBox || !listBox.attached) return false;
    final top = listBox.localToGlobal(Offset.zero).dy;
    final bottom = top + listBox.size.height;
    var changed = false;

    for (final b in widget.lesson.blocks) {
      if (lp.viewedBlocks.contains(b.id)) continue;
      if (b.kind != ContentKind.text &&
          b.kind != ContentKind.image &&
          b.kind != ContentKind.rich) {
        continue;
      }
      if (!LessonRules.hasContent(b)) continue;
      final box = _keys[b.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final bTop = box.localToGlobal(Offset.zero).dy;
      final h = box.size.height;
      if (h <= 0) continue;
      final bBottom = bTop + h;
      final overlap = (bottom < bBottom ? bottom : bBottom) -
          (top > bTop ? top : bTop);
      if (overlap <= 0) continue;

      _seenTicks[b.id] = (_seenTicks[b.id] ?? 0) + 1;
      if (bTop >= top - 40 && bTop <= bottom - 24) _topSeen.add(b.id);
      if (bBottom <= bottom + 6 && bBottom >= top + 24) _bottomSeen.add(b.id);
      if (_topSeen.contains(b.id) &&
          _bottomSeen.contains(b.id) &&
          (_seenTicks[b.id] ?? 0) >= 2) {
        lp.viewedBlocks.add(b.id);
        changed = true;
      }
    }
    return changed;
  }

  BlockTracking _tracking() {
    final c = widget.course;
    final l = widget.lesson;
    return BlockTracking(
      positionOf: (id) => _store.videoPosition(c, id),
      watchedOf: (id) =>
          _store.lessonProgress(c, l.id)?.watchedSeconds[id] ?? 0,
      onVideo: (id, watched, duration, position) {
        final lp = _store.lessonProgress(c, l.id);
        if (lp == null) return;
        lp.watchedSeconds[id] = watched;
        lp.durations[id] = duration;
        _store.saveVideoPosition(c, id, position);
        _touch();
      },
      answerOf: (id) => _store.inlineAnswer(c, l.id, id),
      onOpen: (id) {
        _store.openInlineQuestion(c, l.id, id);
        _touch();
      },
      onAnswer: (id, iq, answer, timedOut) {
        final f = _store.submitInlineAnswer(
          c,
          l.id,
          id,
          iq,
          answer,
          timedOut: timedOut,
        );
        _touch();
        if (mounted) setState(() {});
        return f;
      },
      onOpened: (id) {
        final lp = _store.lessonProgress(c, l.id);
        if (lp == null) return;
        lp.openedAt.putIfAbsent(id, () => DateTime.now().millisecondsSinceEpoch);
        _store.markProgressDirty(c);
        _touch();
        if (mounted) setState(() {});
      },
    );
  }

  String _fmt(int sec) =>
      '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final l = widget.lesson;
    final lp = widget.track ? _store.lessonProgress(c, l.id) : null;
    final done = widget.track && _store.isLessonDone(c, l.id);
    final status = lp == null
        ? null
        : LessonRules.evaluate(l, lp, DateTime.now().millisecondsSinceEpoch);
    final tracking = widget.track ? _tracking() : null;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerMove: (_) => _touch(),
      onPointerSignal: (_) => _touch(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollEndNotification && widget.track) {
            _store.saveScroll(c, l.id, _scroll.offset);
          }
          return false;
        },
        child: SizedBox.expand(
          key: _listKey,
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 760;
              final side = wide ? math.max(64.0, (box.maxWidth - 880) / 2) : 16.0;
              return ListView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(side, wide ? 36 : 16, side, 16),
                children: [
                  if (widget.onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Esquema del curso'),
                      ),
                    ),
                  _hero(l, done),
                  const SizedBox(height: 18),
                  if (widget.track && status != null) ...[
                    _progressCard(status, done),
                    const SizedBox(height: 22),
                  ],
                  if (l.blocks.isEmpty)
                    Text(
                      'Esta leccion aun no tiene contenido.',
                      style: TextStyle(color: CoursesColors.muted),
                    ),
                  for (final b in l.blocks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: KeyedSubtree(
                        key: _keys.putIfAbsent(b.id, () => GlobalKey()),
                        child: ContentBlockView(block: b, tracking: tracking),
                      ),
                    ),
                  if (widget.track) _notesCard(),
                  const SizedBox(height: 18),
                  _footer(done),
                  const SizedBox(height: 32),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _hero(CourseLesson l, bool done) {
    final parts = <String>[
      if (widget.moduleNumber > 0) 'MODULO ${widget.moduleNumber}',
      if (widget.moduleTitle.isNotEmpty) widget.moduleTitle.toUpperCase(),
    ];
    final number = widget.moduleNumber > 0 && widget.lessonNumber > 0
        ? '${widget.moduleNumber}.${widget.lessonNumber}'
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          parts.isEmpty ? 'LECCION' : parts.join('  \u00B7  '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: CoursesColors.wine600,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              if (number.isNotEmpty)
                TextSpan(
                  text: '$number  ',
                  style: TextStyle(color: CoursesColors.wine600),
                ),
              TextSpan(text: l.title),
            ],
          ),
          style: TextStyle(
            color: CoursesColors.ink,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -0.5,
          ),
        ),
        if (l.description.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            l.description,
            style: TextStyle(
              color: CoursesColors.muted,
              fontSize: 16.5,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CoursePill(
              text: l.duration,
              icon: Icons.schedule_outlined,
              background: CoursesColors.wine50,
              foreground: CoursesColors.wine800,
            ),
            if (widget.lessonTotal > 0)
              CoursePill(
                text: 'Leccion ${widget.lessonNumber} de ${widget.lessonTotal}',
                icon: Icons.layers_outlined,
                background: CoursesColors.gray100,
                foreground: CoursesColors.gray700,
              ),
            if (done)
              CoursePill(
                text: 'Completada',
                icon: Icons.check_circle_rounded,
                background: CoursesColors.wine600,
                foreground: CoursesColors.onBrand,
              ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Container(
              width: 56,
              height: 4,
              decoration: BoxDecoration(
                color: CoursesColors.wine600,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(child: Container(height: 1, color: CoursesColors.line)),
          ],
        ),
      ],
    );
  }

  Widget _progressCard(LessonStatus s, bool done) {
    final overall = done ? 1.0 : s.overall;
    return CoursePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                color: done ? CoursesColors.wine600 : CoursesColors.wine700,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  done ? 'Leccion completada' : 'Progreso de la leccion',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: CoursesColors.ink,
                  ),
                ),
              ),
              Text(
                '${(overall * 100).round()}%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.wine700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CourseProgressBar(value: overall),
          if (!done) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in s.blocks)
                  CoursePill(
                    text: b.label,
                    icon: b.done
                        ? Icons.check_circle_rounded
                        : Icons.hourglass_empty_rounded,
                    background:
                        b.done ? CoursesColors.wine100 : CoursesColors.gray100,
                    foreground:
                        b.done ? CoursesColors.wine800 : CoursesColors.gray700,
                  ),
                CoursePill(
                  text:
                      'Tiempo ${_fmt(s.seconds > s.minSeconds ? s.minSeconds : s.seconds)} de ${_fmt(s.minSeconds)}',
                  icon: Icons.timer_outlined,
                  background:
                      s.timeDone ? CoursesColors.wine100 : CoursesColors.gray100,
                  foreground:
                      s.timeDone ? CoursesColors.wine800 : CoursesColors.gray700,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'La leccion se completa sola cuando ves todo el contenido y le dedicas el tiempo necesario.',
              style: TextStyle(color: CoursesColors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _notesCard() {
    final c = widget.course;
    final l = widget.lesson;
    final existing = _store.noteFor(c, l.id);
    return CoursePanel(
      padding: EdgeInsets.zero,
      child: Theme(
        data: ThemeData(
          dividerColor: Colors.transparent,
          colorScheme: ColorScheme.fromSeed(seedColor: CoursesColors.primary),
        ),
        child: ExpansionTile(
          initiallyExpanded: existing.trim().isNotEmpty,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(Icons.edit_note_rounded,
              color: CoursesColors.wine700),
          title: const Text(
            'Mis apuntes',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text('Solo tu puedes verlos'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            NoteField(
              initial: existing,
              onChanged: (v) => _store.setNote(c, l.id, v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer(bool done) {
    final next = widget.next;
    final prev = widget.previous;
    final blocked =
        widget.track && widget.course.sequential && !done && next != null;
    final canNext = next != null && !blocked;

    Widget card({
      required String label,
      required String title,
      required bool forward,
      VoidCallback? onTap,
    }) {
      final enabled = onTap != null;
      return Material(
        color: forward && enabled ? CoursesColors.brand700 : CoursesColors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: forward && enabled ? Colors.transparent : CoursesColors.line,
              ),
            ),
            child: Row(
              children: [
                if (!forward)
                  Icon(Icons.arrow_back_rounded,
                      color: enabled ? CoursesColors.wine700 : CoursesColors.gray400),
                if (!forward) const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        forward ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: forward && enabled
                              ? CoursesColors.brand200
                              : CoursesColors.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: forward ? TextAlign.right : TextAlign.left,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: forward && enabled
                              ? CoursesColors.onBrand
                              : (enabled ? CoursesColors.ink : CoursesColors.gray400),
                        ),
                      ),
                    ],
                  ),
                ),
                if (forward) const SizedBox(width: 12),
                if (forward)
                  Icon(Icons.arrow_forward_rounded,
                      color: enabled ? CoursesColors.onBrand : CoursesColors.gray400),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 1, color: CoursesColors.line),
        const SizedBox(height: 18),
        if (blocked)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(Icons.lock_clock_outlined, size: 16, color: CoursesColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Completa esta leccion para abrir la siguiente.',
                    style: TextStyle(color: CoursesColors.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: card(
                label: 'ANTERIOR',
                title: prev?.title ?? 'Inicio del curso',
                forward: false,
                onTap: prev == null ? null : () => widget.onOpenLesson(prev),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: card(
                label: 'SIGUIENTE',
                title: next?.title ?? 'Fin del curso',
                forward: true,
                onTap: canNext ? () => widget.onOpenLesson(next) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
