import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/local_course.dart';
import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';
import '../widgets/rich_doc_view.dart';
import '../widgets/rich_media.dart';
import '../widgets/rich_text_support.dart';

/// Paleta de colores del editor: guindas, neutros y acentos.
const List<int> _kSwatches = [
  0xFF141214, 0xFF3B383A, 0xFF6E6A6C, 0xFFA6A2A4, 0xFFE6E3E4, 0xFFFFFFFF,
  0xFF3E0A1A, 0xFF6D1A36, 0xFF86213F, 0xFFA0304F, 0xFFD9A6B4, 0xFFF7E9ED,
  0xFFB71C1C, 0xFFE65100, 0xFFF9A825, 0xFFFFF59D, 0xFFFFE0B2, 0xFFFFCDD2,
  0xFF1B5E20, 0xFF2E7D32, 0xFFC8E6C9, 0xFF0D47A1, 0xFF1565C0, 0xFFBBDEFB,
  0xFF4A148C, 0xFF6A1B9A, 0xFFE1BEE7, 0xFF006064, 0xFF00838F, 0xFFB2EBF2,
];

/// Editor de contenido de una leccion, con herramientas como las de Word y
/// PowerPoint: estilos de titulo, fuentes, tamanos, interlineado, espaciado,
/// tablas ajustables, imagenes con texto al lado y portadas. Cada elemento
/// se puede mover arrastrando. Los cambios se guardan solos en el bloque.
class RichDocEditorPage extends StatefulWidget {
  const RichDocEditorPage({
    super.key,
    required this.block,
    required this.onChanged,
  });

  final ContentBlock block;
  final VoidCallback onChanged;

  @override
  State<RichDocEditorPage> createState() => _RichDocEditorPageState();
}

class _RichDocEditorPageState extends State<RichDocEditorPage> {
  late final RichDoc _doc;
  final Map<String, RichSpanController> _ctrls = {};
  final Map<String, TextEditingController> _plain = {};
  final Map<String, FocusNode> _focus = {};
  // Llaves fijas de los campos de parrafo: al cambiar a lista, cita o
  // sombreado el campo cambia de lugar en el arbol y asi no pierde el foco.
  final Map<String, GlobalKey> _fieldKeys = {};
  String? _activeId;
  int _cellR = -1;
  int _cellC = -1;
  bool _preview = false;
  int _rev = 0;

  // Deshacer y rehacer.
  final List<String> _undo = [];
  final List<String> _redo = [];
  late String _snap;
  Timer? _snapTimer;

  @override
  void initState() {
    super.initState();
    _doc = RichDoc.fromMap(widget.block.data);
    if (_doc.els.isEmpty) _doc.els.add(RichElement.paragraph());
    _activeId = _doc.els.first.id;
    _snap = jsonEncode(_doc.toMap());
  }

  @override
  void dispose() {
    _snapTimer?.cancel();
    for (final c in _ctrls.values) {
      c.dispose();
    }
    for (final c in _plain.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _persist() {
    widget.block.data = _doc.toMap();
    widget.onChanged();
    _snapTimer?.cancel();
    _snapTimer = Timer(const Duration(milliseconds: 450), _takeSnapshot);
  }

  void _takeSnapshot() {
    final now = jsonEncode(_doc.toMap());
    if (now == _snap) return;
    _undo.add(_snap);
    if (_undo.length > 80) _undo.removeAt(0);
    _redo.clear();
    _snap = now;
    if (mounted) setState(() {});
  }

  void _restore(String json) {
    final next = RichDoc.fromMap(jsonDecode(json));
    final oldCtrls = [..._ctrls.values, ..._plain.values];
    final oldFocus = [..._focus.values];
    _ctrls.clear();
    _plain.clear();
    _focus.clear();
    _fieldKeys.clear();
    setState(() {
      _doc.els
        ..clear()
        ..addAll(next.els);
      _doc.bg = next.bg;
      _rev++;
      if (!_doc.els.any((e) => e.id == _activeId)) {
        _activeId = _doc.els.isEmpty ? null : _doc.els.first.id;
      }
      _cellR = -1;
      _cellC = -1;
    });
    _snap = json;
    widget.block.data = _doc.toMap();
    widget.onChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in oldCtrls) {
        c.dispose();
      }
      for (final f in oldFocus) {
        f.dispose();
      }
    });
  }

  void _doUndo() {
    _snapTimer?.cancel();
    _takeSnapshot();
    if (_undo.isEmpty) return;
    _redo.add(_snap);
    _restore(_undo.removeLast());
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(_snap);
    _restore(_redo.removeLast());
  }

  void _finish() {
    _snapTimer?.cancel();
    widget.block.data = _doc.toMap();
    widget.onChanged();
    Navigator.pop(context);
  }

  void _say(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  // --------------------------------------------------------- controladores

  RichSpanController _ctrlFor(RichElement e) {
    return _ctrls.putIfAbsent(e.id, () {
      final c = RichSpanController(text: e.text, runs: e.spans);
      var seen = c.version;
      c.addListener(() {
        if (c.version != seen || c.text != e.text) {
          seen = c.version;
          e.text = c.text;
          e.spans = c.toRuns();
          if (e.type == 'p' && c.text.contains('\n') && _splits(e)) {
            scheduleMicrotask(() => _splitParagraph(e, c));
          }
          _persist();
        }
        if (mounted && _activeId == e.id) setState(() {});
      });
      return c;
    });
  }

  TextEditingController _plainFor(String key, String initial,
      ValueChanged<String> onChanged) {
    return _plain.putIfAbsent(key, () {
      final c = TextEditingController(text: initial);
      c.addListener(() {
        onChanged(c.text);
      });
      return c;
    });
  }

  FocusNode _focusFor(String key, String elementId, {VoidCallback? onFocus}) {
    return _focus.putIfAbsent(key, () {
      final f = FocusNode();
      f.addListener(() {
        if (!f.hasFocus || !mounted) return;
        if (onFocus != null) {
          setState(() {
            _activeId = elementId;
            onFocus();
          });
        } else if (_activeId != elementId) {
          setState(() {
            _activeId = elementId;
            _cellR = -1;
            _cellC = -1;
          });
        }
      });
      return f;
    });
  }

  /// Los titulos y las listas pasan al siguiente parrafo con Enter, como en
  /// Word. El texto normal admite saltos de linea.
  bool _splits(RichElement e) => e.heading != 0 || e.list != 'none';

  void _splitParagraph(RichElement e, RichSpanController c) {
    final text = c.text;
    final i = text.indexOf('\n');
    if (i < 0 || !mounted) return;
    final head = text.substring(0, i);
    final tail = text.substring(i + 1);
    final runs = c.toRuns();
    final tailRuns = <SpanRun>[
      for (final r in runs)
        if (r.end > i + 1)
          SpanRun(math.max(0, r.start - i - 1), r.end - i - 1, r.attrs),
    ];
    final index = _doc.els.indexOf(e);
    // Enter en una vineta vacia termina la lista.
    if (e.list != 'none' && head.trim().isEmpty && tail.isEmpty) {
      c.value = const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
      setState(() => e.list = 'none');
      _persist();
      return;
    }
    c.value = TextEditingValue(
      text: head,
      selection: TextSelection.collapsed(offset: head.length),
    );
    final next = RichElement(
      id: newElementId(),
      type: 'p',
      text: tail,
      spans: tailRuns,
      list: e.list,
      indent: e.indent,
      align: e.list != 'none' ? e.align : 'left',
      family: e.list != 'none' ? e.family : 'default',
    );
    setState(() {
      _doc.els.insert(index + 1, next);
      _activeId = next.id;
    });
    _persist();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final f = _focus[next.id];
      f?.requestFocus();
      final nc = _ctrls[next.id];
      if (nc != null) {
        nc.selection = const TextSelection.collapsed(offset: 0);
      }
    });
  }

  RichSpanController? get _ctrl {
    final id = _activeId;
    return id == null ? null : _ctrls[id];
  }

  RichElement? get _el {
    for (final e in _doc.els) {
      if (e.id == _activeId) return e;
    }
    return null;
  }

  int get _activeIndex => _doc.els.indexWhere((e) => e.id == _activeId);

  bool get _hasText {
    final t = _el?.type;
    return t == 'p' || t == 'co' || t == 'img';
  }

  // ----------------------------------------------------------- acciones

  void _inline(SpanAttrs Function(SpanAttrs a) f) {
    final c = _ctrl;
    if (c == null || !_hasText) {
      _say('Toca un texto para darle formato.');
      return;
    }
    c.applyFormat(f);
  }

  bool _on(bool Function(SpanAttrs a) test) =>
      _hasText && (_ctrl?.selectionHas(test) ?? false);

  void _para(void Function(RichElement e) change) {
    final e = _el;
    if (e == null || e.type != 'p') {
      _say('Toca un parrafo para cambiar su formato.');
      return;
    }
    setState(() => change(e));
    _persist();
  }

  void _edit(RichElement e, VoidCallback change) {
    setState(change);
    _persist();
  }

  double _baseSize(RichElement e) {
    switch (e.type) {
      case 'p':
        return e.size ?? RichStyle.defaultSize(e.heading);
      case 'co':
        return e.size ?? 15.5;
      case 'img':
        return e.size ?? 16.5;
      default:
        return 16;
    }
  }

  double? get _currentSize {
    final e = _el;
    if (e == null || !_hasText) return null;
    final c = _ctrl;
    if (c == null) return _baseSize(e);
    final sel = c.selection;
    final a = c.attrsAt(sel.isValid ? (sel.isCollapsed ? sel.start : sel.start + 1) : 0);
    return a.size ?? _baseSize(e);
  }

  String get _currentFamily {
    final e = _el;
    if (e == null || !_hasText) return 'default';
    final c = _ctrl;
    final sel = c?.selection;
    final a = c?.attrsAt(
      sel != null && sel.isValid ? (sel.isCollapsed ? sel.start : sel.start + 1) : 0,
    );
    return a?.family ?? (e.type == 'p' ? e.family : 'default');
  }

  void _stepSize(int dir) {
    final now = _currentSize;
    if (now == null) {
      _say('Toca un texto para cambiar el tamano.');
      return;
    }
    final sizes = RichStyle.sizes;
    int next;
    if (dir > 0) {
      next = sizes.firstWhere((s) => s > now, orElse: () => sizes.last);
    } else {
      next = sizes.lastWhere((s) => s < now, orElse: () => sizes.first);
    }
    _inline((a) => a.withSize(next.toDouble()));
  }

  Future<int?> _pickColor(String title) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 340,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in _kSwatches)
                InkWell(
                  onTap: () => Navigator.pop(ctx, c),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(color: CoursesColors.gray400),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('Quitar color'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  void _insert(List<RichElement> items) {
    final at = _activeIndex < 0 ? _doc.els.length : _activeIndex + 1;
    setState(() {
      _doc.els.insertAll(at, items);
      _activeId = items.first.id;
      _cellR = -1;
      _cellC = -1;
    });
    _persist();
  }

  void _delete(RichElement e) {
    setState(() {
      final i = _doc.els.indexOf(e);
      _doc.els.remove(e);
      if (_activeId == e.id) {
        _activeId = _doc.els.isEmpty
            ? null
            : _doc.els[math.min(i, _doc.els.length - 1)].id;
      }
      if (_doc.els.isEmpty) {
        final p = RichElement.paragraph();
        _doc.els.add(p);
        _activeId = p.id;
      }
    });
    _persist();
  }

  void _duplicate(RichElement e) {
    final copy = RichElement.fromMap(e.toMap()..['id'] = newElementId());
    final i = _doc.els.indexOf(e);
    setState(() {
      _doc.els.insert(i + 1, copy);
      _activeId = copy.id;
    });
    _persist();
  }

  void _move(RichElement e, int delta) {
    final i = _doc.els.indexOf(e);
    final j = i + delta;
    if (j < 0 || j >= _doc.els.length) return;
    setState(() {
      _doc.els.removeAt(i);
      _doc.els.insert(j, e);
    });
    _persist();
  }

  List<RichElement> _template(String name) {
    RichElement p(String text, {int heading = 0, String list = 'none'}) =>
        RichElement(
          id: newElementId(),
          type: 'p',
          text: text,
          heading: heading,
          list: list,
        );
    RichElement box(String kind, String text) =>
        RichElement.calloutBox(kind)..text = text;

    switch (name) {
      case 'portada':
        return [
          RichElement.banner(
            title: 'Titulo de la leccion',
            subtitle: 'Una frase corta que invite al alumno a seguir leyendo.',
          ),
        ];
      case 'netacad':
        return [
          p('1.1.1 Titulo del tema', heading: 1),
          RichElement.image(url: 'ico:persona', layout: 'left')
            ..title = 'Subtitulo del tema'
            ..text =
                'Explica aqui la idea principal con un lenguaje cercano. A la izquierda queda la ilustracion y a la derecha el texto, como en los cursos de NetAcad.',
        ];
      case 'objetivos':
        return [
          p('Objetivos de la leccion', heading: 2),
          p('Describe lo que el alumno lograra', list: 'check'),
          p('Segundo objetivo', list: 'check'),
          p('Tercer objetivo', list: 'check'),
          RichElement.divider(),
        ];
      case 'concepto':
        return [
          box('important', 'Escribe aqui la idea clave que el alumno no debe olvidar.'),
          p('Ejemplo', heading: 3),
          box('example', 'Muestra un caso practico que ilustre el concepto.'),
        ];
      case 'comparativa':
        final t = RichElement.table(rows: 4, cols: 3);
        t.cells[0] = ['Concepto', 'Opcion A', 'Opcion B'];
        return [p('Comparativa', heading: 2), t];
      default:
        return [
          RichElement.divider('thick'),
          p('Resumen', heading: 2),
          p('Punto clave 1', list: 'bullet'),
          p('Punto clave 2', list: 'bullet'),
          p('Punto clave 3', list: 'bullet'),
          box('tip', 'Repasa estos puntos antes de continuar con la siguiente leccion.'),
        ];
    }
  }

  // ------------------------------------------------------ dialogos insertar

  Future<void> _insertTable() async {
    final size = await showDialog<(int, int)>(
      context: context,
      builder: (ctx) => const _TableSizeDialog(),
    );
    if (size == null) return;
    _insert([RichElement.table(rows: size.$1, cols: size.$2)]);
  }

  Future<String?> _pickImage(String current) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => _ImagePickerDialog(current: current),
    );
  }

  Future<void> _insertImage(String layout) async {
    final src = await _pickImage('');
    if (src == null) return;
    final e = RichElement.image(url: src, layout: layout);
    if (layout == 'left' || layout == 'right') {
      e.title = 'Titulo';
      e.text = 'Escribe aqui el texto que acompana a la imagen.';
    }
    _insert([e]);
  }

  // ------------------------------------------------------------- toolbar

  /// Ancho de cada boton de la barra; se reduce cuando la ventana es angosta.
  double _tbW = 36;

  /// Barra compacta: menus mas angostos y sin atajos repetidos.
  bool _compact = false;

  Widget _tb(
    IconData icon,
    String tip,
    VoidCallback? onTap, {
    bool active = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tip,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: _tbW,
            height: 36,
            decoration: BoxDecoration(
              color: active ? CoursesColors.wine100 : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 20,
              color: onTap == null
                  ? CoursesColors.gray400
                  : (active ? CoursesColors.wine800 : CoursesColors.gray700),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData? icon, String label, {double? width, bool enabled = true}) {
    return Container(
      height: 36,
      width: width,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: CoursesColors.white,
        border: Border.all(color: CoursesColors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: CoursesColors.gray700),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: enabled ? CoursesColors.ink : CoursesColors.gray400,
              ),
            ),
          ),
          const Icon(Icons.arrow_drop_down, size: 18),
        ],
      ),
    );
  }

  Widget _group(String label, List<Widget> children) {
    return Container(
      padding: EdgeInsets.fromLTRB(_compact ? 3 : 6, 4, _compact ? 3 : 6, 2),
      margin: EdgeInsets.only(right: _compact ? 3 : 6),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: CoursesColors.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: children),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: CoursesColors.muted,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper({
    required String tip,
    required String value,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
    Widget? middle,
    double width = 44,
  }) {
    return Tooltip(
      message: tip,
      child: Container(
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: CoursesColors.white,
          border: Border.all(color: CoursesColors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onMinus,
              child: SizedBox(
                width: 28,
                height: 36,
                child: Icon(Icons.remove, size: 16, color: CoursesColors.gray700),
              ),
            ),
            middle ??
                SizedBox(
                  width: width,
                  child: Text(
                    value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: CoursesColors.ink,
                    ),
                  ),
                ),
            InkWell(
              onTap: onPlus,
              child: SizedBox(
                width: 28,
                height: 36,
                child: Icon(Icons.add, size: 16, color: CoursesColors.gray700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Widget _styleMenu(RichElement? e) {
    final isP = e != null && e.type == 'p';
    final label = isP ? RichStyle.headingLabels[e.heading] ?? 'Texto normal' : 'Estilo';
    return PopupMenuButton<int>(
      tooltip: 'Estilo del parrafo (titulos)',
      enabled: isP,
      onSelected: (v) => _para((p) {
        p.heading = v;
        p.size = null;
      }),
      itemBuilder: (_) => [
        for (final en in RichStyle.headingLabels.entries)
          PopupMenuItem(
            value: en.key,
            child: Text(
              en.value,
              style: RichStyle.paragraph(
                RichElement(id: 'x', type: 'p', heading: en.key),
              ).copyWith(
                fontSize: math.min(RichStyle.defaultSize(en.key), 26),
                height: 1.2,
              ),
            ),
          ),
      ],
      child: _chip(Icons.title, label, width: _compact ? 118 : 156, enabled: isP),
    );
  }

  Widget _fontMenu() {
    final fam = _currentFamily;
    return PopupMenuButton<String>(
      tooltip: 'Tipo de letra',
      onSelected: (f) => _inline((a) => a.withFamily(f == 'default' ? null : f)),
      itemBuilder: (_) => [
        for (final en in RichStyle.familyLabels.entries)
          PopupMenuItem(
            value: en.key,
            child: Text(
              en.value,
              style: RichStyle.family(en.key, const TextStyle(fontSize: 15)),
            ),
          ),
      ],
      child: _chip(
        Icons.font_download_outlined,
        RichStyle.familyLabels[fam] ?? 'Predeterminada',
        width: _compact ? 118 : 150,
      ),
    );
  }

  Widget _sizeControl() {
    final size = _currentSize;
    return _stepper(
      tip: 'Tamano de letra',
      value: size == null ? '-' : _fmt(size),
      onMinus: () => _stepSize(-1),
      onPlus: () => _stepSize(1),
      middle: PopupMenuButton<int>(
        tooltip: 'Elegir tamano',
        onSelected: (v) => _inline((a) => a.withSize(v.toDouble())),
        itemBuilder: (_) => [
          for (final s in RichStyle.sizes)
            PopupMenuItem(value: s, height: 36, child: Text('$s')),
        ],
        child: SizedBox(
          width: 40,
          child: Text(
            size == null ? '-' : _fmt(size),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CoursesColors.ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _lineSpacingMenu(RichElement? e) {
    final isP = e != null && e.type == 'p';
    return PopupMenuButton<String>(
      tooltip: 'Interlineado y espaciado del parrafo',
      enabled: isP,
      onSelected: (v) => _para((p) {
        if (v.startsWith('lh:')) {
          p.lineHeight = double.parse(v.substring(3));
        } else if (v == 'sb+') {
          p.spaceBefore = (p.spaceBefore ?? richParagraphSpacing(p).top) + 8;
        } else if (v == 'sb-') {
          p.spaceBefore = 0;
        } else if (v == 'sa+') {
          p.spaceAfter = (p.spaceAfter ?? richParagraphSpacing(p).bottom) + 8;
        } else if (v == 'sa-') {
          p.spaceAfter = 0;
        } else if (v == 'reset') {
          p.lineHeight = null;
          p.spaceBefore = null;
          p.spaceAfter = null;
          p.letterSpacing = null;
        }
      }),
      itemBuilder: (_) => [
        for (final h in RichElement.lineHeights)
          CheckedPopupMenuItem(
            value: 'lh:$h',
            checked: isP && (e.lineHeight ?? -1) == h,
            child: Text(_fmt(h)),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'sb+', child: Text('Agregar espacio antes')),
        const PopupMenuItem(value: 'sb-', child: Text('Quitar espacio antes')),
        const PopupMenuItem(value: 'sa+', child: Text('Agregar espacio despues')),
        const PopupMenuItem(value: 'sa-', child: Text('Quitar espacio despues')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'reset', child: Text('Espaciado original')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: SizedBox(
          width: _tbW,
          height: 36,
          child: Icon(
            Icons.format_line_spacing,
            size: 20,
            color: isP ? CoursesColors.gray700 : CoursesColors.gray400,
          ),
        ),
      ),
    );
  }

  Widget _insertMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Insertar',
      onSelected: (v) {
        switch (v) {
          case 'p':
            _insert([RichElement.paragraph()]);
            break;
          case 'h1':
            _insert([RichElement.paragraph(heading: 1)]);
            break;
          case 'h2':
            _insert([RichElement.paragraph(heading: 2)]);
            break;
          case 'hr':
            _insert([RichElement.divider()]);
            break;
          case 'tbl':
            _insertTable();
            break;
          case 'co':
            _insert([RichElement.calloutBox()]);
            break;
          case 'img-left':
            _insertImage('left');
            break;
          case 'img-right':
            _insertImage('right');
            break;
          case 'img-full':
            _insertImage('center');
            break;
          case 'ban':
            _insert(_template('portada'));
            break;
          default:
            _insert(_template(v));
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'h1', child: _MenuRow(Icons.title, 'Titulo')),
        PopupMenuItem(value: 'h2', child: _MenuRow(Icons.text_fields, 'Subtitulo')),
        PopupMenuItem(value: 'p', child: _MenuRow(Icons.notes, 'Parrafo')),
        PopupMenuItem(value: 'tbl', child: _MenuRow(Icons.table_chart_outlined, 'Tabla')),
        PopupMenuItem(
          value: 'img-left',
          child: _MenuRow(Icons.vertical_split_outlined, 'Imagen con texto a la derecha'),
        ),
        PopupMenuItem(
          value: 'img-right',
          child: _MenuRow(Icons.vertical_split_outlined, 'Imagen con texto a la izquierda'),
        ),
        PopupMenuItem(value: 'img-full', child: _MenuRow(Icons.image_outlined, 'Imagen centrada')),
        PopupMenuItem(value: 'ban', child: _MenuRow(Icons.slideshow_outlined, 'Portada tipo diapositiva')),
        PopupMenuItem(value: 'co', child: _MenuRow(Icons.campaign_outlined, 'Cuadro destacado')),
        PopupMenuItem(value: 'hr', child: _MenuRow(Icons.horizontal_rule, 'Separador')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'netacad', child: _MenuRow(Icons.auto_awesome_outlined, 'Plantilla: tema con ilustracion')),
        PopupMenuItem(value: 'objetivos', child: _MenuRow(Icons.flag_outlined, 'Plantilla: objetivos')),
        PopupMenuItem(value: 'concepto', child: _MenuRow(Icons.lightbulb_outline, 'Plantilla: concepto clave')),
        PopupMenuItem(value: 'comparativa', child: _MenuRow(Icons.compare_arrows, 'Plantilla: comparativa')),
        PopupMenuItem(value: 'resumen', child: _MenuRow(Icons.summarize_outlined, 'Plantilla: resumen')),
      ],
      child: Container(
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: CoursesColors.brand700,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, size: 18, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'Insertar',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 18, color: Colors.white),
          ],
        ),
      ),
    );
  }

  /// Barra de herramientas tipo Word. Siempre ocupa una sola fila: se
  /// compacta segun el ancho disponible y, si aun asi no cabe, se desplaza
  /// de lado (con la rueda del raton, arrastrando o con las flechas).
  Widget _toolbar(bool wide) {
    return ExcludeFocus(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: CoursesColors.gray100,
          border: Border(bottom: BorderSide(color: CoursesColors.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        child: LayoutBuilder(
          builder: (context, box) {
            // Ancho que ocupa la barra completa con cada tamano.
            _compact = box.maxWidth < 1600;
            _tbW = box.maxWidth < 1600 ? 33 : 36;
            return _ScrollStrip(
              child: Row(children: _toolbarGroups(wide)),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _toolbarGroups(bool wide) {
    final e = _el;
    final isP = e != null && e.type == 'p';
    final text = _hasText;
    VoidCallback? paraOnly(VoidCallback f) => isP ? f : null;
    VoidCallback? textOnly(VoidCallback f) => text ? f : null;

    final groups = <Widget>[
      _group('Historial', [
        _tb(Icons.undo_rounded, 'Deshacer (Ctrl+Z)', _undo.isEmpty && _snapTimer?.isActive != true ? null : _doUndo),
        _tb(Icons.redo_rounded, 'Rehacer (Ctrl+Y)', _redo.isEmpty ? null : _doRedo),
      ]),
      _group('Estilos', [_styleMenu(e)]),
      _group('Fuente', [
        _fontMenu(),
        _sizeControl(),
        _tb(Icons.format_bold, 'Negrita (Ctrl+B)', textOnly(() {
          final v = _on((a) => a.bold);
          _inline((a) => a.withBold(!v));
        }), active: _on((a) => a.bold)),
        _tb(Icons.format_italic, 'Cursiva (Ctrl+I)', textOnly(() {
          final v = _on((a) => a.italic);
          _inline((a) => a.withItalic(!v));
        }), active: _on((a) => a.italic)),
        _tb(Icons.format_underlined, 'Subrayado (Ctrl+U)', textOnly(() {
          final v = _on((a) => a.underline);
          _inline((a) => a.withUnderline(!v));
        }), active: _on((a) => a.underline)),
        _tb(Icons.format_strikethrough, 'Tachado', textOnly(() {
          final v = _on((a) => a.strike);
          _inline((a) => a.withStrike(!v));
        }), active: _on((a) => a.strike)),
        _tb(Icons.format_color_text, 'Color de letra', textOnly(() async {
          final c = await _pickColor('Color de letra');
          if (c == null) return;
          _inline((a) => a.withColor(c == -1 ? null : c));
        })),
        _tb(Icons.border_color_outlined, 'Resaltar texto', textOnly(() async {
          final c = await _pickColor('Resaltado del texto');
          if (c == null) return;
          _inline((a) => a.withBg(c == -1 ? null : c));
        })),
        _tb(Icons.format_clear, 'Quitar formato', textOnly(() {
          _ctrl?.clearFormat();
        })),
      ]),
      _group('Parrafo', [
        _tb(Icons.format_align_left, 'Alinear a la izquierda',
            paraOnly(() => _para((p) => p.align = 'left')),
            active: isP && e.align == 'left'),
        _tb(Icons.format_align_center, 'Centrar',
            paraOnly(() => _para((p) => p.align = 'center')),
            active: isP && e.align == 'center'),
        _tb(Icons.format_align_right, 'Alinear a la derecha',
            paraOnly(() => _para((p) => p.align = 'right')),
            active: isP && e.align == 'right'),
        _tb(Icons.format_align_justify, 'Justificar',
            paraOnly(() => _para((p) => p.align = 'justify')),
            active: isP && e.align == 'justify'),
        _tb(Icons.format_list_bulleted, 'Vinetas',
            paraOnly(() => _para(
                (p) => p.list = p.list == 'bullet' ? 'none' : 'bullet')),
            active: isP && e.list == 'bullet'),
        _tb(Icons.format_list_numbered, 'Numeracion',
            paraOnly(() => _para(
                (p) => p.list = p.list == 'number' ? 'none' : 'number')),
            active: isP && e.list == 'number'),
        _tb(Icons.checklist_rounded, 'Lista con palomitas',
            paraOnly(() => _para(
                (p) => p.list = p.list == 'check' ? 'none' : 'check')),
            active: isP && e.list == 'check'),
        _tb(Icons.format_indent_decrease, 'Reducir sangria',
            paraOnly(() => _para((p) {
                  if (p.indent > 0) p.indent -= 1;
                }))),
        _tb(Icons.format_indent_increase, 'Aumentar sangria',
            paraOnly(() => _para((p) {
                  if (p.indent < 4) p.indent += 1;
                }))),
        _lineSpacingMenu(e),
        _tb(Icons.format_color_fill, 'Sombreado del parrafo',
            paraOnly(() async {
          final c = await _pickColor('Sombreado del parrafo');
          if (c == null) return;
          _para((p) => p.bg = c == -1 ? null : c);
        })),
      ]),
      _group('Insertar', [
        _insertMenu(),
        // En la barra compacta estos atajos viven solo en el menu Insertar.
        if (!_compact) ...[
          _tb(Icons.table_chart_outlined, 'Insertar tabla', _insertTable),
          _tb(Icons.vertical_split_outlined, 'Imagen con texto',
              () => _insertImage('left')),
          _tb(Icons.slideshow_outlined, 'Portada tipo diapositiva',
              () => _insert(_template('portada'))),
        ],
      ]),
      _group('Pagina', [
        _tb(Icons.palette_outlined, 'Color de fondo de la pagina', () async {
          final c = await _pickColor('Fondo de la pagina');
          if (c == null) return;
          setState(() => _doc.bg = c == -1 ? null : c);
          _persist();
        }),
      ]),
    ];
    return groups;
  }

  /// Barra que cambia segun el elemento elegido (tabla, imagen, portada...).
  Widget? _contextBar() {
    final e = _el;
    if (e == null) return null;
    List<Widget> items;
    String title;
    IconData icon;
    switch (e.type) {
      case 'tbl':
        title = 'Tabla';
        icon = Icons.table_chart_outlined;
        items = _tableTools(e);
        break;
      case 'img':
        title = 'Imagen';
        icon = Icons.image_outlined;
        items = _imageTools(e);
        break;
      case 'ban':
        title = 'Portada';
        icon = Icons.slideshow_outlined;
        items = _bannerTools(e);
        break;
      case 'co':
        title = 'Cuadro';
        icon = Icons.campaign_outlined;
        items = [
          for (final en in kCalloutLabels.entries)
            _choice(en.value, e.callout == en.key,
                () => _edit(e, () => e.callout = en.key)),
        ];
        break;
      case 'p':
        title = 'Espaciado';
        icon = Icons.format_line_spacing;
        final sp = richParagraphSpacing(e);
        items = [
          _stepper(
            tip: 'Interlineado',
            value: _fmt(e.lineHeight ?? RichStyle.paragraph(e).height ?? 1.5),
            onMinus: () => _edit(e, () {
              final v = (e.lineHeight ?? RichStyle.paragraph(e).height ?? 1.5) - 0.1;
              e.lineHeight = double.parse(math.max(0.8, v).toStringAsFixed(2));
            }),
            onPlus: () => _edit(e, () {
              final v = (e.lineHeight ?? RichStyle.paragraph(e).height ?? 1.5) + 0.1;
              e.lineHeight = double.parse(math.min(3.5, v).toStringAsFixed(2));
            }),
          ),
          _label('Interlineado'),
          _stepper(
            tip: 'Espacio antes del parrafo',
            value: _fmt(sp.top),
            onMinus: () => _edit(e, () => e.spaceBefore = math.max(0, sp.top - 4)),
            onPlus: () => _edit(e, () => e.spaceBefore = sp.top + 4),
          ),
          _label('Antes'),
          _stepper(
            tip: 'Espacio despues del parrafo',
            value: _fmt(sp.bottom),
            onMinus: () => _edit(e, () => e.spaceAfter = math.max(0, sp.bottom - 4)),
            onPlus: () => _edit(e, () => e.spaceAfter = sp.bottom + 4),
          ),
          _label('Despues'),
          _stepper(
            tip: 'Espaciado entre letras',
            value: _fmt(e.letterSpacing ?? 0),
            onMinus: () => _edit(e, () => e.letterSpacing =
                double.parse(((e.letterSpacing ?? 0) - 0.5).toStringAsFixed(1))),
            onPlus: () => _edit(e, () => e.letterSpacing =
                double.parse(((e.letterSpacing ?? 0) + 0.5).toStringAsFixed(1))),
          ),
          _label('Entre letras'),
        ];
        break;
      default:
        return null;
    }
    return ExcludeFocus(
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: CoursesColors.wine50,
          border: Border(bottom: BorderSide(color: CoursesColors.wine200)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
        child: Builder(builder: (context) {
          final head = <Widget>[
            Icon(icon, size: 18, color: CoursesColors.wine700),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: CoursesColors.wine800,
              ),
            ),
            const SizedBox(width: 10),
          ];
          // En pantallas anchas las herramientas bajan a otra fila en vez
          // de cortarse; en celular se desplazan de lado.
          if (MediaQuery.sizeOf(context).width >= 700) {
            return Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: head),
                ...items,
              ],
            );
          }
          return _ScrollStrip(
            fade: CoursesColors.wine50,
            child: Row(children: [...head, ...items]),
          );
        }),
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(left: 2, right: 10),
        child: Text(t, style: TextStyle(fontSize: 12, color: CoursesColors.muted)),
      );

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        selectedColor: CoursesColors.wine200,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _vsep() => Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: CoursesColors.wine200,
      );

  bool get _hasCell => _cellR >= 0 && _cellC >= 0;

  List<Widget> _tableTools(RichElement e) {
    final m = RichTableMetrics(e);
    final rows = e.cells.length;
    final cols = rows == 0 ? 0 : e.cells.first.length;
    final r = _hasCell ? math.min(_cellR, rows - 1) : rows - 1;
    final c = _hasCell ? math.min(_cellC, cols - 1) : cols - 1;

    void change(VoidCallback f) {
      setState(() {
        f();
        _rev++;
      });
      _persist();
    }

    void cell(void Function(CellStyle s) f) {
      if (!_hasCell) {
        _say('Toca una celda para darle formato.');
        return;
      }
      change(() => f(e.cellStyleFor(_cellR, _cellC)));
    }

    final cs = _hasCell ? e.cellStyle(_cellR, _cellC) : null;

    return [
      PopupMenuButton<String>(
        tooltip: 'Filas y columnas',
        onSelected: (v) => change(() {
          switch (v) {
            case 'ra':
              e.insertRow(r);
              break;
            case 'rb':
              e.insertRow(r + 1);
              break;
            case 'cl':
              e.insertCol(c);
              break;
            case 'cr':
              e.insertCol(c + 1);
              break;
            case 'dr':
              e.removeRow(r);
              _cellR = -1;
              break;
            case 'dc':
              e.removeCol(c);
              _cellC = -1;
              break;
          }
        }),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'ra', child: _MenuRow(Icons.north, 'Insertar fila arriba')),
          PopupMenuItem(value: 'rb', child: _MenuRow(Icons.south, 'Insertar fila abajo')),
          PopupMenuItem(value: 'cl', child: _MenuRow(Icons.west, 'Insertar columna a la izquierda')),
          PopupMenuItem(value: 'cr', child: _MenuRow(Icons.east, 'Insertar columna a la derecha')),
          PopupMenuDivider(),
          PopupMenuItem(value: 'dr', child: _MenuRow(Icons.delete_outline, 'Eliminar fila')),
          PopupMenuItem(value: 'dc', child: _MenuRow(Icons.delete_outline, 'Eliminar columna')),
        ],
        child: _chip(Icons.grid_on_rounded, 'Filas y columnas'),
      ),
      _vsep(),
      _stepper(
        tip: 'Tamano de letra de la tabla',
        value: _fmt(m.font),
        onMinus: () => change(() => e.tableFont = math.max(9, m.font - 1)),
        onPlus: () => change(() => e.tableFont = math.min(40, m.font + 1)),
      ),
      _label('Letra'),
      _stepper(
        tip: 'Espaciado dentro de las celdas',
        value: _fmt(m.pad),
        onMinus: () => change(() => e.cellPad = math.max(2, m.pad - 2)),
        onPlus: () => change(() => e.cellPad = math.min(40, m.pad + 2)),
      ),
      _label('Espaciado'),
      _stepper(
        tip: 'Interlineado de las celdas',
        value: _fmt(m.line),
        onMinus: () => change(() =>
            e.tableLine = double.parse(math.max(1.0, m.line - 0.1).toStringAsFixed(2))),
        onPlus: () => change(() =>
            e.tableLine = double.parse(math.min(3.0, m.line + 0.1).toStringAsFixed(2))),
      ),
      _label('Interlineado'),
      _vsep(),
      _tb(Icons.format_align_left, 'Texto a la izquierda',
          () => change(() => e.tableAlign = 'left'),
          active: e.tableAlign == 'left'),
      _tb(Icons.format_align_center, 'Texto centrado',
          () => change(() => e.tableAlign = 'center'),
          active: e.tableAlign == 'center'),
      _tb(Icons.format_align_right, 'Texto a la derecha',
          () => change(() => e.tableAlign = 'right'),
          active: e.tableAlign == 'right'),
      _tb(Icons.vertical_align_top, 'Arriba',
          () => change(() => e.vAlign = 'top'),
          active: e.vAlign == 'top'),
      _tb(Icons.vertical_align_center, 'En medio',
          () => change(() => e.vAlign = 'middle'),
          active: e.vAlign == 'middle'),
      _tb(Icons.vertical_align_bottom, 'Abajo',
          () => change(() => e.vAlign = 'bottom'),
          active: e.vAlign == 'bottom'),
      _vsep(),
      _choice('Encabezado', e.header, () => change(() => e.header = !e.header)),
      _choice('Filas alternadas', e.striped, () => change(() => e.striped = !e.striped)),
      _choice('1a columna en negrita', e.firstColBold,
          () => change(() => e.firstColBold = !e.firstColBold)),
      _tb(Icons.format_color_fill, 'Color del encabezado', () async {
        final v = await _pickColor('Color del encabezado');
        if (v == null) return;
        change(() => e.headerColor = v == -1 ? null : v);
      }),
      _tb(Icons.view_stream_outlined, 'Color de filas alternadas', () async {
        final v = await _pickColor('Color de filas alternadas');
        if (v == null) return;
        change(() => e.stripeColor = v == -1 ? null : v);
      }),
      PopupMenuButton<double>(
        tooltip: 'Bordes',
        onSelected: (v) async {
          if (v < 0) {
            final col = await _pickColor('Color del borde');
            if (col == null) return;
            change(() => e.borderColor = col == -1 ? null : col);
          } else {
            change(() => e.borderWidth = v);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 0, child: Text('Sin bordes')),
          PopupMenuItem(value: 1, child: Text('Borde delgado')),
          PopupMenuItem(value: 2, child: Text('Borde medio')),
          PopupMenuItem(value: 3, child: Text('Borde grueso')),
          PopupMenuDivider(),
          PopupMenuItem(value: -1, child: Text('Color del borde...')),
        ],
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.border_all_rounded, size: 20),
        ),
      ),
      _vsep(),
      _choice('Ajustar al ancho', e.fit, () => change(() => e.fit = !e.fit)),
      _tb(Icons.view_column_outlined, 'Igualar columnas', () => change(() {
            e.ensureColWidths();
            for (var i = 0; i < e.colWidths.length; i++) {
              e.colWidths[i] = 160;
            }
          })),
      _vsep(),
      Text(
        _hasCell ? 'Celda ${_cellR + 1},${_cellC + 1}:' : 'Celda:',
        style: TextStyle(fontSize: 12, color: CoursesColors.muted),
      ),
      _tb(Icons.format_bold, 'Negrita en la celda',
          () => cell((s) => s.bold = !(s.bold ?? m.cellText(_cellR, _cellC).fontWeight == FontWeight.w800)),
          active: cs?.bold == true),
      _tb(Icons.format_italic, 'Cursiva en la celda',
          () => cell((s) => s.italic = !(s.italic ?? false)),
          active: cs?.italic == true),
      _tb(Icons.text_increase, 'Letra mas grande en la celda',
          () => cell((s) => s.size = math.min(48, (s.size ?? m.font) + 1))),
      _tb(Icons.text_decrease, 'Letra mas chica en la celda',
          () => cell((s) => s.size = math.max(8, (s.size ?? m.font) - 1))),
      PopupMenuButton<String>(
        tooltip: 'Alinear la celda',
        onSelected: (v) => cell((s) => s.align = v == 'auto' ? null : v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'left', child: Text('Izquierda')),
          PopupMenuItem(value: 'center', child: Text('Centro')),
          PopupMenuItem(value: 'right', child: Text('Derecha')),
          PopupMenuItem(value: 'auto', child: Text('Como la tabla')),
        ],
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.format_align_center, size: 20),
        ),
      ),
      _tb(Icons.format_color_fill, 'Color de fondo de la celda', () async {
        if (!_hasCell) {
          _say('Toca una celda para darle formato.');
          return;
        }
        final v = await _pickColor('Fondo de la celda');
        if (v == null) return;
        cell((s) => s.bg = v == -1 ? null : v);
      }),
      _tb(Icons.format_color_text, 'Color de letra de la celda', () async {
        if (!_hasCell) {
          _say('Toca una celda para darle formato.');
          return;
        }
        final v = await _pickColor('Letra de la celda');
        if (v == null) return;
        cell((s) => s.color = v == -1 ? null : v);
      }),
      _tb(Icons.format_clear, 'Quitar formato de la celda', () {
        if (!_hasCell) return;
        change(() => e.cellStyles.remove('$_cellR:$_cellC'));
      }),
    ];
  }

  List<Widget> _imageTools(RichElement e) {
    final frac = (e.mediaWidth ?? 0.42).clamp(0.15, 1.0);
    return [
      OutlinedButton.icon(
        onPressed: () async {
          final src = await _pickImage(e.url);
          if (src == null) return;
          _edit(e, () => e.url = src);
        },
        icon: const Icon(Icons.image_search_outlined, size: 18),
        label: const Text('Cambiar imagen'),
      ),
      _vsep(),
      _choice('Texto a la derecha', e.layout == 'left',
          () => _edit(e, () => e.layout = 'left')),
      _choice('Texto a la izquierda', e.layout == 'right',
          () => _edit(e, () => e.layout = 'right')),
      _choice('Centrada', e.layout == 'center',
          () => _edit(e, () => e.layout = 'center')),
      _choice('Ancho completo', e.layout == 'full', () => _edit(e, () {
            e.layout = 'full';
            e.mediaWidth = 1.0;
          })),
      _vsep(),
      _label('Tamano'),
      SizedBox(
        width: 160,
        child: Slider(
          value: frac.toDouble(),
          min: 0.15,
          max: 1.0,
          divisions: 17,
          onChanged: (v) => _edit(e, () => e.mediaWidth = v),
        ),
      ),
      _vsep(),
      _choice('Circulo', e.frame == 'circle', () => _edit(e, () => e.frame = 'circle')),
      _choice('Redondeada', e.frame == 'rounded', () => _edit(e, () => e.frame = 'rounded')),
      _choice('Con sombra', e.frame == 'shadow', () => _edit(e, () => e.frame = 'shadow')),
      _choice('Sin marco', e.frame == 'none', () => _edit(e, () => e.frame = 'none')),
      _vsep(),
      _stepper(
        tip: 'Tamano del texto',
        value: _fmt(e.size ?? 16.5),
        onMinus: () => _edit(e, () => e.size = math.max(10, (e.size ?? 16.5) - 1)),
        onPlus: () => _edit(e, () => e.size = math.min(32, (e.size ?? 16.5) + 1)),
      ),
      _label('Texto'),
    ];
  }

  List<Widget> _bannerTools(RichElement e) {
    return [
      for (final en in kBannerLabels.entries)
        _choice(en.value, e.bannerStyle == en.key,
            () => _edit(e, () => e.bannerStyle = en.key)),
      _vsep(),
      _tb(Icons.format_align_left, 'Alinear a la izquierda',
          () => _edit(e, () => e.align = 'left'),
          active: e.align != 'center'),
      _tb(Icons.format_align_center, 'Centrar',
          () => _edit(e, () => e.align = 'center'),
          active: e.align == 'center'),
      _vsep(),
      _stepper(
        tip: 'Tamano del titulo',
        value: _fmt(e.size ?? 36),
        onMinus: () => _edit(e, () => e.size = math.max(20, (e.size ?? 36) - 2)),
        onPlus: () => _edit(e, () => e.size = math.min(72, (e.size ?? 36) + 2)),
      ),
      _label('Titulo'),
    ];
  }

  // --------------------------------------------------------------- lienzo

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    void bold() {
      final v = _on((a) => a.bold);
      _inline((a) => a.withBold(!v));
    }

    void italic() {
      final v = _on((a) => a.italic);
      _inline((a) => a.withItalic(!v));
    }

    void underline() {
      final v = _on((a) => a.underline);
      _inline((a) => a.withUnderline(!v));
    }

    return {
      const SingleActivator(LogicalKeyboardKey.keyB, control: true): bold,
      const SingleActivator(LogicalKeyboardKey.keyB, meta: true): bold,
      const SingleActivator(LogicalKeyboardKey.keyI, control: true): italic,
      const SingleActivator(LogicalKeyboardKey.keyI, meta: true): italic,
      const SingleActivator(LogicalKeyboardKey.keyU, control: true): underline,
      const SingleActivator(LogicalKeyboardKey.keyU, meta: true): underline,
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _doUndo,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _doUndo,
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): _doRedo,
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
          _doRedo,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
          _doRedo,
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final bar = _preview ? null : _contextBar();
    return Theme(
      data: coursesTheme(),
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            widget.block.data = _doc.toMap();
            widget.onChanged();
          }
        },
        child: CallbackShortcuts(
          bindings: _shortcuts,
          child: Scaffold(
            backgroundColor: CoursesColors.gray100,
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Editor de contenido',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${_doc.wordCount} palabras  -  se guarda solo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: CoursesColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              actions: [
                if (MediaQuery.sizeOf(context).width < 600)
                  IconButton(
                    tooltip: _preview ? 'Editar' : 'Vista del alumno',
                    onPressed: () => setState(() => _preview = !_preview),
                    icon: Icon(
                      _preview ? Icons.edit_outlined : Icons.visibility_outlined,
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => setState(() => _preview = !_preview),
                    icon: Icon(
                      _preview ? Icons.edit_outlined : Icons.visibility_outlined,
                    ),
                    label: Text(_preview ? 'Editar' : 'Vista del alumno'),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 8, left: 4),
                  child: FilledButton.icon(
                    onPressed: _finish,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Listo'),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                if (!_preview) _toolbar(wide),
                if (bar != null) bar,
                Expanded(child: _preview ? _previewBody() : _canvas()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(Widget child) {
    return Container(
      decoration: BoxDecoration(
        color: _doc.bg != null ? CoursesColors.surfaceFor(_doc.bg!) : CoursesColors.white,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _previewBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: _page(
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 40, 48, 48),
              child: RichDocView(doc: RichDoc(els: _doc.els)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _canvas() {
    final narrow = MediaQuery.sizeOf(context).width < 640;
    final side = narrow ? 4.0 : 28.0;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(narrow ? 6 : 16, 24, narrow ? 6 : 16, 160),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: _page(
              Padding(
                padding: EdgeInsets.fromLTRB(side, 28, side, 28),
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _doc.els.length,
                  onReorder: (oldIndex, newIndex) {
                    if (newIndex > oldIndex) newIndex -= 1;
                    setState(() {
                      final item = _doc.els.removeAt(oldIndex);
                      _doc.els.insert(newIndex, item);
                    });
                    _persist();
                  },
                  itemBuilder: (context, i) {
                    final e = _doc.els[i];
                    return KeyedSubtree(
                      key: ValueKey('${e.id}#$_rev'),
                      child: _row(e, i),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(RichElement e, int i) {
    final active = e.id == _activeId;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => setState(() => _activeId = e.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? CoursesColors.wine300 : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderableDragStartListener(
              index: i,
              child: Tooltip(
                message: 'Arrastra para mover',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
                  child: Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: active ? CoursesColors.wine500 : CoursesColors.line,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _editor(e, i),
              ),
            ),
            SizedBox(
              width: 34,
              child: active
                  ? ExcludeFocus(
                      child: PopupMenuButton<String>(
                        tooltip: 'Opciones del elemento',
                        icon: const Icon(Icons.more_vert, size: 18),
                        onSelected: (v) {
                          switch (v) {
                            case 'up':
                              _move(e, -1);
                              break;
                            case 'down':
                              _move(e, 1);
                              break;
                            case 'dup':
                              _duplicate(e);
                              break;
                            case 'del':
                              _delete(e);
                              break;
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'up', child: _MenuRow(Icons.arrow_upward, 'Subir')),
                          PopupMenuItem(value: 'down', child: _MenuRow(Icons.arrow_downward, 'Bajar')),
                          PopupMenuItem(value: 'dup', child: _MenuRow(Icons.copy_rounded, 'Duplicar')),
                          PopupMenuItem(value: 'del', child: _MenuRow(Icons.delete_outline, 'Eliminar')),
                        ],
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor(RichElement e, int index) {
    switch (e.type) {
      case 'hr':
        return _dividerEditor(e);
      case 'tbl':
        return _tableEditor(e);
      case 'co':
        return _calloutEditor(e);
      case 'img':
        return _imageEditor(e);
      case 'ban':
        return _bannerEditor(e);
      default:
        return _paragraphEditor(e, index);
    }
  }

  int _numberAt(int index) {
    var n = 0;
    for (var i = index; i >= 0; i--) {
      final x = _doc.els[i];
      if (x.type == 'p' && x.list == 'number') {
        n++;
      } else {
        break;
      }
    }
    return n;
  }

  static const InputDecoration _bare = InputDecoration(
    isDense: true,
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: EdgeInsets.zero,
  );

  Widget _paragraphEditor(RichElement e, int index) {
    final base = RichStyle.paragraph(e);
    final hint = e.heading == 0
        ? 'Escribe aqui...'
        : (RichStyle.headingLabels[e.heading] ?? 'Titulo');
    Widget field = TextField(
      key: _fieldKeys.putIfAbsent(e.id, GlobalKey.new),
      controller: _ctrlFor(e),
      focusNode: _focusFor(e.id, e.id),
      maxLines: null,
      textAlign: RichStyle.align(e.align),
      style: base,
      decoration: _bare.copyWith(
        hintText: hint,
        hintStyle: base.copyWith(color: CoursesColors.gray400),
      ),
    );
    if (e.list != 'none') {
      field = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: e.list == 'check'
                ? Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: (base.fontSize ?? 16) + 2,
                      color: CoursesColors.wine600,
                    ),
                  )
                : Text(
                    e.list == 'bullet' ? '•' : '${_numberAt(index)}.',
                    style: base.copyWith(
                      color: CoursesColors.wine600,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          Expanded(child: field),
        ],
      );
    }
    if (e.heading == 7) {
      field = Container(
        padding: const EdgeInsets.fromLTRB(18, 6, 10, 6),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: CoursesColors.wine500, width: 4),
          ),
        ),
        child: field,
      );
    }
    Widget w = Padding(
      padding: EdgeInsets.only(left: e.indent * 28.0),
      child: field,
    );
    if (e.bg != null) {
      w = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: CoursesColors.surfaceFor(e.bg!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: w,
      );
    }
    return Padding(padding: richParagraphSpacing(e), child: w);
  }

  Widget _dividerEditor(RichElement e) {
    const styles = {
      'line': 'Linea',
      'thick': 'Gruesa',
      'dashed': 'Guiones',
      'dots': 'Puntos',
    };
    final active = e.id == _activeId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (active)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              children: [
                for (final en in styles.entries)
                  _choice(en.value, e.hr == en.key,
                      () => _edit(e, () => e.hr = en.key)),
              ],
            ),
          ),
        RichElementView(element: e),
      ],
    );
  }

  Widget _calloutEditor(RichElement e) {
    final look = calloutLook(e.callout);
    final base = RichStyle.plain(size: e.size ?? 15.5, color: CoursesColors.gray700);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: look.bar),
              Expanded(
                child: Container(
                  color: look.bg,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(look.icon, size: 18, color: look.bar),
                          const SizedBox(width: 8),
                          Text(
                            look.label.toUpperCase(),
                            style: TextStyle(
                              color: look.bar,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _ctrlFor(e),
                        focusNode: _focusFor(e.id, e.id),
                        maxLines: null,
                        style: base,
                        decoration: _bare.copyWith(hintText: 'Texto del cuadro...'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageEditor(RichElement e) {
    final base = RichStyle.plain(size: e.size ?? 16.5, color: CoursesColors.gray700);
    final titleStyle = TextStyle(
      fontSize: (e.size ?? 16.5) + 3,
      fontWeight: FontWeight.w800,
      color: CoursesColors.ink,
      height: 1.3,
    );
    final view = RichImageText(
      element: e,
      titleEditor: TextField(
        controller: _plainFor('${e.id}_t', e.title, (v) {
          if (v == e.title) return;
          e.title = v;
          _persist();
        }),
        focusNode: _focusFor('${e.id}_t', e.id),
        maxLines: null,
        style: titleStyle,
        decoration: _bare.copyWith(
          hintText: 'Titulo (opcional)',
          hintStyle: titleStyle.copyWith(color: CoursesColors.gray400),
        ),
      ),
      textEditor: TextField(
        controller: _ctrlFor(e),
        focusNode: _focusFor(e.id, e.id),
        maxLines: null,
        style: base,
        decoration: _bare.copyWith(hintText: 'Texto junto a la imagen...'),
      ),
    );
    return Stack(
      children: [
        view,
        Positioned(
          left: e.layout == 'right' ? null : 6,
          right: e.layout == 'right' ? 6 : null,
          top: 20,
          child: ExcludeFocus(
            child: Material(
              color: Colors.white.withValues(alpha: 0.92),
              shape: const StadiumBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () async {
                  setState(() => _activeId = e.id);
                  final src = await _pickImage(e.url);
                  if (src == null) return;
                  _edit(e, () => e.url = src);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.image_search_outlined,
                          size: 16, color: CoursesColors.brand700),
                      const SizedBox(width: 4),
                      const Text(
                        'Imagen',
                        style: TextStyle(
                          fontSize: 12,
                          color: CoursesColors.brand700,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bannerEditor(RichElement e) {
    final look = bannerLook(e.bannerStyle);
    final center = e.align == 'center';
    final titleSize = e.size ?? 36;
    final titleStyle = TextStyle(
      color: look.title,
      fontSize: titleSize,
      fontWeight: FontWeight.w900,
      height: 1.12,
      letterSpacing: -0.4,
    );
    final textStyle = TextStyle(
      color: look.text,
      fontSize: math.max(14, titleSize * 0.47),
      height: 1.5,
    );
    return RichBanner(
      element: e,
      titleEditor: TextField(
        controller: _plainFor('${e.id}_t', e.title, (v) {
          if (v == e.title) return;
          e.title = v;
          _persist();
        }),
        focusNode: _focusFor('${e.id}_t', e.id),
        maxLines: null,
        textAlign: center ? TextAlign.center : TextAlign.left,
        style: titleStyle,
        cursorColor: look.title,
        decoration: _bare.copyWith(
          hintText: 'Titulo de la portada',
          hintStyle: titleStyle.copyWith(color: look.title.withValues(alpha: 0.5)),
        ),
      ),
      textEditor: TextField(
        controller: _plainFor('${e.id}_s', e.text, (v) {
          if (v == e.text) return;
          e.text = v;
          _persist();
        }),
        focusNode: _focusFor('${e.id}_s', e.id),
        maxLines: null,
        textAlign: center ? TextAlign.center : TextAlign.left,
        style: textStyle,
        cursorColor: look.title,
        decoration: _bare.copyWith(
          hintText: 'Subtitulo o frase de bienvenida',
          hintStyle: textStyle.copyWith(color: look.text.withValues(alpha: 0.6)),
        ),
      ),
    );
  }

  Widget _tableEditor(RichElement e) {
    if (e.cells.isEmpty || e.cells.first.isEmpty) {
      e.cells = [
        ['', ''],
      ];
    }
    e.ensureColWidths();
    final m = RichTableMetrics(e);
    final rows = e.cells.length;
    final cols = e.cells.first.length;

    Widget cell(int r, int c) {
      final selected = e.id == _activeId && _cellR == r && _cellC == c;
      final key = '${e.id}_${_rev}_${r}_$c';
      final style = m.cellText(r, c);
      return Container(
        alignment: m.vertical,
        padding: EdgeInsets.symmetric(horizontal: m.pad + 2, vertical: m.pad),
        decoration: BoxDecoration(
          color: m.cellColor(r, c),
          border: m.cellBorder(r, c, rows, cols),
        ),
        // Siempre hay decoracion (transparente si no esta elegida) para no
        // cambiar el arbol y que el campo conserve el foco.
        foregroundDecoration: BoxDecoration(
          border: Border.all(
            color: selected ? CoursesColors.brand500 : Colors.transparent,
            width: 2,
          ),
        ),
        child: TextField(
          controller: _plainFor(key, e.cells[r][c], (v) {
            if (r >= e.cells.length || c >= e.cells[r].length) return;
            if (e.cells[r][c] == v) return;
            e.cells[r][c] = v;
            _persist();
          }),
          focusNode: _focusFor(key, e.id, onFocus: () {
            _cellR = r;
            _cellC = c;
          }),
          onTap: () {
            if (_cellR != r || _cellC != c || _activeId != e.id) {
              setState(() {
                _activeId = e.id;
                _cellR = r;
                _cellC = c;
              });
            }
          },
          maxLines: null,
          textAlign: m.cellAlign(r, c),
          style: style,
          cursorColor: style.color,
          decoration: _bare.copyWith(
            hintText: m.isHeader(r) ? 'Encabezado' : '',
            hintStyle: style.copyWith(color: style.color?.withValues(alpha: 0.45)),
          ),
        ),
      );
    }

    Widget handle(int c, double available) {
      final last = c == cols - 1;
      if (e.fit && last) return const SizedBox.shrink();
      return Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) {
              setState(() {
                if (e.fit) {
                  final total = e.colWidths.fold<double>(0, (a, b) => a + b);
                  final dw = d.delta.dx * total / math.max(1, available);
                  final a = e.colWidths[c] + dw;
                  final b = e.colWidths[c + 1] - dw;
                  if (a < 40 || b < 40) return;
                  e.colWidths[c] = a;
                  e.colWidths[c + 1] = b;
                } else {
                  e.colWidths[c] = (e.colWidths[c] + d.delta.dx).clamp(50, 900);
                }
              });
            },
            onHorizontalDragEnd: (_) => _persist(),
            child: SizedBox(
              width: 14,
              child: Center(
                child: Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: CoursesColors.brand500,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, box) {
          final available = box.maxWidth;
          final ruler = Row(
            mainAxisSize: e.fit ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (var c = 0; c < cols; c++)
                m.sized(
                  c,
                  SizedBox(
                    height: 22,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            margin: const EdgeInsets.only(right: 7),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              String.fromCharCode(65 + c % 26),
                              style: TextStyle(
                                fontSize: 11,
                                color: CoursesColors.muted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        handle(c, available),
                      ],
                    ),
                  ),
                ),
            ],
          );
          final table = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var r = 0; r < rows; r++)
                IntrinsicHeight(
                  child: Row(
                    mainAxisSize: e.fit ? MainAxisSize.max : MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 0; c < cols; c++) m.sized(c, cell(r, c)),
                    ],
                  ),
                ),
            ],
          );
          Widget body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeFocus(child: ruler),
              const SizedBox(height: 2),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: m.border > 0
                      ? Border.all(color: m.borderColor, width: m.border)
                      : Border.all(color: CoursesColors.line.withValues(alpha: 0.6)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: table,
                ),
              ),
            ],
          );
          if (!e.fit) {
            body = SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: IntrinsicWidth(child: body),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              body,
              if (e.id == _activeId)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Arrastra las marcas guinda de arriba para cambiar el ancho de las columnas. Toca una celda para darle formato.',
                    style: TextStyle(fontSize: 12, color: CoursesColors.muted),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Fila que se desplaza de lado cuando no cabe: acepta la rueda del raton,
/// arrastrar con el raton o el dedo, y muestra flechas en los extremos.
class _ScrollStrip extends StatefulWidget {
  const _ScrollStrip({required this.child, this.fade});

  final Widget child;

  /// Color del fondo de la barra, para difuminar las orillas.
  final Color? fade;

  @override
  State<_ScrollStrip> createState() => _ScrollStripState();
}

class _ScrollStripState extends State<_ScrollStrip> {
  final _ctrl = ScrollController();
  bool _left = false;
  bool _right = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void didUpdateWidget(covariant _ScrollStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  void _update() {
    if (!mounted || !_ctrl.hasClients) return;
    final p = _ctrl.position;
    final l = p.pixels > 1;
    final r = p.pixels < p.maxScrollExtent - 1;
    if (l != _left || r != _right) {
      setState(() {
        _left = l;
        _right = r;
      });
    }
  }

  void _jump(double dir) {
    if (!_ctrl.hasClients) return;
    final p = _ctrl.position;
    _ctrl.animateTo(
      (p.pixels + dir * p.viewportDimension * 0.7)
          .clamp(0.0, p.maxScrollExtent),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _arrow(bool left) {
    final bg = widget.fade ?? CoursesColors.gray100;
    return Positioned(
      left: left ? 0 : null,
      right: left ? null : 0,
      top: 0,
      bottom: 0,
      child: Container(
        width: 44,
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: left ? Alignment.centerLeft : Alignment.centerRight,
            end: left ? Alignment.centerRight : Alignment.centerLeft,
            colors: [bg, bg, bg.withValues(alpha: 0)],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: Material(
          color: CoursesColors.white,
          shape: CircleBorder(side: BorderSide(color: CoursesColors.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _jump(left ? -1 : 1),
            child: Tooltip(
              message: left ? 'Ver herramientas anteriores' : 'Ver mas herramientas',
              child: SizedBox(
                width: 26,
                height: 26,
                child: Icon(
                  left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                  size: 18,
                  color: CoursesColors.gray700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _update();
        return false;
      },
      child: Stack(
        children: [
          Listener(
            // La rueda vertical del raton tambien mueve la barra de lado.
            onPointerSignal: (event) {
              if (event is PointerScrollEvent &&
                  _ctrl.hasClients &&
                  event.scrollDelta.dx == 0 &&
                  event.scrollDelta.dy != 0) {
                final p = _ctrl.position;
                _ctrl.jumpTo((p.pixels + event.scrollDelta.dy)
                    .clamp(0.0, p.maxScrollExtent));
              }
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: SingleChildScrollView(
                controller: _ctrl,
                scrollDirection: Axis.horizontal,
                child: widget.child,
              ),
            ),
          ),
          if (_left) _arrow(true),
          if (_right) _arrow(false),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: CoursesColors.wine700),
        const SizedBox(width: 10),
        Flexible(child: Text(label)),
      ],
    );
  }
}

/// Selector de tamano de tabla como el de Word: se toca la cuadricula.
class _TableSizeDialog extends StatefulWidget {
  const _TableSizeDialog();

  @override
  State<_TableSizeDialog> createState() => _TableSizeDialogState();
}

class _TableSizeDialogState extends State<_TableSizeDialog> {
  int _r = 2;
  int _c = 2;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Insertar tabla'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < 8; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < 8; c++)
                  MouseRegion(
                    onEnter: (_) => setState(() {
                      _r = r;
                      _c = c;
                    }),
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context, (r + 1, c + 1)),
                      child: Container(
                        width: 26,
                        height: 26,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: r <= _r && c <= _c
                              ? CoursesColors.wine200
                              : CoursesColors.white,
                          border: Border.all(
                            color: r <= _r && c <= _c
                                ? CoursesColors.wine500
                                : CoursesColors.line,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            '${_r + 1} filas x ${_c + 1} columnas',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_r + 1, _c + 1)),
          child: const Text('Insertar'),
        ),
      ],
    );
  }
}

/// Elegir una ilustracion, una imagen de la app o un enlace.
class _ImagePickerDialog extends StatefulWidget {
  const _ImagePickerDialog({required this.current});

  final String current;

  @override
  State<_ImagePickerDialog> createState() => _ImagePickerDialogState();
}

class _ImagePickerDialogState extends State<_ImagePickerDialog> {
  late final TextEditingController _url = TextEditingController(
    text: widget.current.startsWith('http') ? widget.current : '',
  );

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assets = richAssetImages();
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 620),
        child: DefaultTabController(
          length: 3,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Elegir imagen',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const TabBar(
                tabs: [
                  Tab(text: 'Ilustraciones'),
                  Tab(text: 'Imagenes'),
                  Tab(text: 'Enlace'),
                ],
              ),
              Flexible(
                child: TabBarView(
                  children: [
                    GridView.count(
                      padding: const EdgeInsets.all(16),
                      crossAxisCount: 6,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      children: [
                        for (final k in kRichIcons.keys)
                          Tooltip(
                            message: k,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => Navigator.pop(context, 'ico:$k'),
                              child: RichMedia(source: 'ico:$k', frame: 'circle'),
                            ),
                          ),
                      ],
                    ),
                    GridView.count(
                      padding: const EdgeInsets.all(16),
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.2,
                      children: [
                        for (final a in assets)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.pop(context, a.key),
                            child: Column(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.asset(
                                      a.key.substring(6),
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(a.value, style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _url,
                            decoration: const InputDecoration(
                              labelText: 'Enlace de la imagen (https://...)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Pega el enlace directo de una imagen publicada en internet (termina en .png, .jpg o .webp).',
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () {
                              final v = _url.text.trim();
                              if (v.isEmpty) return;
                              Navigator.pop(context, v);
                            },
                            child: const Text('Usar enlace'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 12, 10),
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
