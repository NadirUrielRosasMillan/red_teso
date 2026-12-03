import 'package:flutter/material.dart';

import '../../models/local_course.dart';
import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';
import '../widgets/rich_doc_view.dart';
import '../widgets/rich_text_support.dart';

const List<int> _kSwatches = [
  0xFF1F2933,
  0xFF616E7C,
  0xFF9AA5B1,
  0xFFFFFFFF,
  0xFF0F3D2A,
  0xFF1B6B45,
  0xFF2E8B57,
  0xFF3FA56B,
  0xFFC9E8D6,
  0xFFE3F4EA,
  0xFFC62828,
  0xFFE65100,
  0xFFF9A825,
  0xFFFFF59D,
  0xFF1565C0,
  0xFFBBDEFB,
  0xFF6A1B9A,
  0xFFE1BEE7,
];

/// Editor de contenido enriquecido de una leccion. Cada parrafo, separador,
/// tabla o cuadro es un elemento que se puede mover arrastrando. Los cambios
/// se guardan solos en el bloque.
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
  final Map<String, FocusNode> _focus = {};
  String? _activeId;
  bool _preview = false;
  int _rev = 0;

  @override
  void initState() {
    super.initState();
    _doc = RichDoc.fromMap(widget.block.data);
    if (_doc.els.isEmpty) _doc.els.add(RichElement.paragraph());
    _activeId = _doc.els.first.id;
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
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
  }

  void _say(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  RichSpanController _ctrlFor(RichElement e) {
    return _ctrls.putIfAbsent(e.id, () {
      final c = RichSpanController(text: e.text, runs: e.spans);
      var seen = c.version;
      c.addListener(() {
        if (c.version != seen || c.text != e.text) {
          seen = c.version;
          e.text = c.text;
          e.spans = c.toRuns();
          _persist();
        }
        if (mounted && _activeId == e.id) setState(() {});
      });
      return c;
    });
  }

  FocusNode _focusFor(RichElement e) {
    return _focus.putIfAbsent(e.id, () {
      final f = FocusNode();
      f.addListener(() {
        if (f.hasFocus && mounted && _activeId != e.id) {
          setState(() => _activeId = e.id);
        }
      });
      return f;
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

  // ----------------------------------------------------------- acciones

  void _inline(SpanAttrs Function(SpanAttrs a) f) {
    final c = _ctrl;
    if (c == null || _el?.type != 'p') {
      _say('Toca un parrafo para darle formato al texto.');
      return;
    }
    c.applyFormat(f);
  }

  bool _on(bool Function(SpanAttrs a) test) =>
      (_el?.type == 'p') && (_ctrl?.selectionHas(test) ?? false);

  void _para(void Function(RichElement e) change) {
    final e = _el;
    if (e == null || e.type != 'p') {
      _say('Toca un parrafo para cambiar su formato.');
      return;
    }
    setState(() => change(e));
    _persist();
  }

  Future<int?> _pickColor(String title) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 320,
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
    });
    _persist();
  }

  void _delete(RichElement e) {
    setState(() {
      _doc.els.remove(e);
      if (_activeId == e.id) _activeId = null;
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
      case 'objetivos':
        return [
          p('Objetivos de la leccion', heading: 2),
          p('Describe lo que el alumno lograra', list: 'bullet'),
          p('Segundo objetivo', list: 'bullet'),
          p('Tercer objetivo', list: 'bullet'),
          RichElement.divider(),
        ];
      case 'concepto':
        return [
          box('important', 'Escribe aqui la idea clave que el alumno no debe olvidar.'),
          p('Ejemplo', heading: 3),
          box('example', 'Muestra un caso practico que ilustre el concepto.'),
        ];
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

  // ------------------------------------------------------------- toolbar

  Widget _tb(
    IconData icon,
    String tip,
    VoidCallback? onTap, {
    bool active = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: tip,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: active ? CoursesColors.green100 : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 20,
              color: onTap == null
                  ? CoursesColors.gray400
                  : (active ? CoursesColors.green800 : CoursesColors.gray700),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border.all(color: CoursesColors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: CoursesColors.gray700),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13)),
          const Icon(Icons.arrow_drop_down, size: 18),
        ],
      ),
    );
  }

  Widget _sep() => Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: CoursesColors.line,
      );

  Widget _toolbar() {
    final e = _el;
    final isP = e != null && e.type == 'p';
    VoidCallback? paraOnly(VoidCallback f) => isP ? f : null;

    return ExcludeFocus(
      child: Container(
        decoration: const BoxDecoration(
          color: CoursesColors.white,
          border: Border(bottom: BorderSide(color: CoursesColors.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'Tipo de letra',
                onSelected: (f) =>
                    _inline((a) => a.withFamily(f == 'default' ? null : f)),
                itemBuilder: (_) => [
                  for (final en in RichStyle.familyLabels.entries)
                    PopupMenuItem(value: en.key, child: Text(en.value)),
                ],
                child: _chip(Icons.font_download_outlined, 'Fuente'),
              ),
              PopupMenuButton<int>(
                tooltip: 'Tamano de letra',
                onSelected: (v) => _inline((a) => a.withSize(v.toDouble())),
                itemBuilder: (_) => [
                  for (final s in RichStyle.sizes)
                    PopupMenuItem(value: s, child: Text('$s')),
                ],
                child: _chip(Icons.format_size, 'Tamano'),
              ),
              _sep(),
              _tb(Icons.format_bold, 'Negrita', () {
                final v = _on((a) => a.bold);
                _inline((a) => a.withBold(!v));
              }, active: _on((a) => a.bold)),
              _tb(Icons.format_italic, 'Cursiva', () {
                final v = _on((a) => a.italic);
                _inline((a) => a.withItalic(!v));
              }, active: _on((a) => a.italic)),
              _tb(Icons.format_underlined, 'Subrayado', () {
                final v = _on((a) => a.underline);
                _inline((a) => a.withUnderline(!v));
              }, active: _on((a) => a.underline)),
              _tb(Icons.format_color_text, 'Color de letra', () async {
                final c = await _pickColor('Color de letra');
                if (c == null) return;
                _inline((a) => a.withColor(c == -1 ? null : c));
              }),
              _tb(Icons.border_color_outlined, 'Sombreado del texto', () async {
                final c = await _pickColor('Sombreado del texto');
                if (c == null) return;
                _inline((a) => a.withBg(c == -1 ? null : c));
              }),
              _tb(Icons.format_clear, 'Quitar formato', () {
                _ctrl?.clearFormat();
              }),
              _sep(),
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
              _tb(Icons.format_indent_decrease, 'Reducir sangria',
                  paraOnly(() => _para((p) {
                        if (p.indent > 0) p.indent -= 1;
                      }))),
              _tb(Icons.format_indent_increase, 'Aumentar sangria',
                  paraOnly(() => _para((p) {
                        if (p.indent < 4) p.indent += 1;
                      }))),
              _tb(Icons.format_list_bulleted, 'Lista con vinetas',
                  paraOnly(() => _para(
                      (p) => p.list = p.list == 'bullet' ? 'none' : 'bullet')),
                  active: isP && e.list == 'bullet'),
              _tb(Icons.format_list_numbered, 'Lista numerada',
                  paraOnly(() => _para(
                      (p) => p.list = p.list == 'number' ? 'none' : 'number')),
                  active: isP && e.list == 'number'),
              PopupMenuButton<int>(
                tooltip: 'Estilo del parrafo',
                enabled: isP,
                onSelected: (v) => _para((p) => p.heading = v),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0, child: Text('Texto normal')),
                  PopupMenuItem(value: 1, child: Text('Titulo 1')),
                  PopupMenuItem(value: 2, child: Text('Titulo 2')),
                  PopupMenuItem(value: 3, child: Text('Titulo 3')),
                ],
                child: _chip(Icons.title, 'Estilo'),
              ),
              _tb(Icons.format_color_fill, 'Sombreado del parrafo',
                  paraOnly(() async {
                final c = await _pickColor('Sombreado del parrafo');
                if (c == null) return;
                _para((p) => p.bg = c == -1 ? null : c);
              })),
              _tb(Icons.palette_outlined, 'Color de fondo del documento',
                  () async {
                final c = await _pickColor('Fondo del documento');
                if (c == null) return;
                setState(() => _doc.bg = c == -1 ? null : c);
                _persist();
              }),
              _sep(),
              PopupMenuButton<String>(
                tooltip: 'Insertar',
                onSelected: (v) {
                  switch (v) {
                    case 'p':
                      _insert([RichElement.paragraph()]);
                      break;
                    case 'hr':
                      _insert([RichElement.divider()]);
                      break;
                    case 'tbl':
                      _insert([RichElement.table()]);
                      break;
                    case 'co':
                      _insert([RichElement.calloutBox()]);
                      break;
                    default:
                      _insert(_template(v));
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'p', child: Text('Parrafo')),
                  PopupMenuItem(value: 'hr', child: Text('Separador')),
                  PopupMenuItem(value: 'tbl', child: Text('Tabla')),
                  PopupMenuItem(value: 'co', child: Text('Cuadro destacado')),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'objetivos',
                    child: Text('Plantilla: objetivos'),
                  ),
                  PopupMenuItem(
                    value: 'concepto',
                    child: Text('Plantilla: concepto clave'),
                  ),
                  PopupMenuItem(
                    value: 'resumen',
                    child: Text('Plantilla: resumen'),
                  ),
                ],
                child: _chip(Icons.add_circle_outline, 'Insertar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- lienzo

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: coursesTheme(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Editor de contenido'),
          actions: [
            TextButton.icon(
              onPressed: () => setState(() => _preview = !_preview),
              icon: Icon(
                _preview ? Icons.edit_outlined : Icons.visibility_outlined,
              ),
              label: Text(_preview ? 'Editar' : 'Vista previa'),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8, left: 4),
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Listo'),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            if (!_preview) _toolbar(),
            Expanded(child: _preview ? _previewBody() : _canvas()),
          ],
        ),
      ),
    );
  }

  Widget _previewBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: RichDocView(doc: _doc),
        ),
      ),
    );
  }

  Widget _canvas() {
    return Container(
      color: _doc.bg != null ? Color(_doc.bg!) : CoursesColors.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 140),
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
              return Container(
                key: ValueKey(e.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: _row(e, i),
              );
            },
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
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        decoration: BoxDecoration(
          color: CoursesColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? CoursesColors.green600 : CoursesColors.line,
            width: active ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.drag_indicator, color: CoursesColors.gray400),
              ),
            ),
            Expanded(child: _editor(e, i)),
            IconButton(
              tooltip: 'Eliminar elemento',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () => _delete(e),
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

  Widget _paragraphEditor(RichElement e, int index) {
    final base = RichStyle.paragraph(e);
    Widget field = TextField(
      controller: _ctrlFor(e),
      focusNode: _focusFor(e),
      maxLines: null,
      textAlign: RichStyle.align(e.align),
      style: base,
      decoration: const InputDecoration(
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        hintText: 'Escribe aqui...',
      ),
    );
    if (e.list != 'none') {
      field = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              e.list == 'bullet' ? '\u2022' : '${_numberAt(index)}.',
              style: base,
            ),
          ),
          Expanded(child: field),
        ],
      );
    }
    Widget w = Padding(
      padding: EdgeInsets.only(left: e.indent * 28.0),
      child: field,
    );
    if (e.bg != null) {
      w = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Color(e.bg!),
          borderRadius: BorderRadius.circular(10),
        ),
        child: w,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: w,
    );
  }

  Widget _dividerEditor(RichElement e) {
    const styles = {
      'line': 'Linea',
      'thick': 'Gruesa',
      'dashed': 'Guiones',
      'dots': 'Puntos',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final en in styles.entries)
              ChoiceChip(
                label: Text(en.value),
                selected: e.hr == en.key,
                showCheckmark: false,
                selectedColor: CoursesColors.green200,
                onSelected: (_) {
                  setState(() => e.hr = en.key);
                  _persist();
                },
              ),
          ],
        ),
        RichDocView(
          doc: RichDoc(els: [e]),
          selectable: false,
        ),
      ],
    );
  }

  Widget _calloutEditor(RichElement e) {
    final look = calloutLook(e.callout);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final en in kCalloutLabels.entries)
              ChoiceChip(
                label: Text(en.value),
                selected: e.callout == en.key,
                showCheckmark: false,
                selectedColor: CoursesColors.green200,
                onSelected: (_) {
                  setState(() => e.callout = en.key);
                  _persist();
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: look.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: look.bar, width: 5)),
          ),
          child: TextFormField(
            key: ValueKey('co_${e.id}'),
            initialValue: e.text,
            maxLines: null,
            style: const TextStyle(
              color: CoursesColors.gray700,
              fontSize: 15,
              height: 1.5,
            ),
            decoration: const InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: 'Texto del cuadro...',
            ),
            onChanged: (v) {
              e.text = v;
              _persist();
            },
          ),
        ),
      ],
    );
  }

  Widget _tableEditor(RichElement e) {
    final rows = e.cells.length;
    final cols = rows == 0 ? 0 : e.cells.first.length;

    void change(VoidCallback f) {
      setState(() {
        f();
        _rev++;
      });
      _persist();
    }

    Widget small(String label, VoidCallback onTap) => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(40, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(label, style: const TextStyle(fontSize: 12)),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            small('+ Fila', () => change(() {
                  e.cells.add([for (var c = 0; c < cols; c++) '']);
                })),
            small('- Fila', () {
              if (rows > 1) change(() => e.cells.removeLast());
            }),
            small('+ Columna', () => change(() {
                  for (final r in e.cells) {
                    r.add('');
                  }
                })),
            small('- Columna', () {
              if (cols > 1) {
                change(() {
                  for (final r in e.cells) {
                    r.removeLast();
                  }
                });
              }
            }),
            FilterChip(
              label: const Text('Encabezado'),
              selected: e.header,
              showCheckmark: false,
              selectedColor: CoursesColors.green200,
              onSelected: (v) => change(() => e.header = v),
            ),
            FilterChip(
              label: const Text('Filas alternadas'),
              selected: e.striped,
              showCheckmark: false,
              selectedColor: CoursesColors.green200,
              onSelected: (v) => change(() => e.striped = v),
            ),
            small('Color del encabezado', () async {
              final c = await _pickColor('Color del encabezado');
              if (c == null) return;
              change(() => e.headerColor = c == -1 ? null : c);
            }),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              for (var r = 0; r < rows; r++)
                Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      Container(
                        width: 150,
                        decoration: BoxDecoration(
                          color: (e.header && r == 0)
                              ? CoursesColors.green100
                              : CoursesColors.white,
                          border: Border.all(color: CoursesColors.line),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: TextFormField(
                          key: ValueKey('${e.id}_${_rev}_${r}_$c'),
                          initialValue: e.cells[r][c],
                          maxLines: null,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: (e.header && r == 0)
                                ? FontWeight.w800
                                : FontWeight.w400,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 10),
                          ),
                          onChanged: (v) {
                            e.cells[r][c] = v;
                            _persist();
                          },
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
