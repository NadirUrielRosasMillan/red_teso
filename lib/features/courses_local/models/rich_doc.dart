/// Documento enriquecido de una leccion: parrafos con formato, separadores,
/// tablas y cuadros destacados. Se guarda como mapa dentro de ContentBlock.data.

int _i(Object? v, [int d = 0]) =>
    v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? d);

String _s(Object? v, [String d = '']) => v == null ? d : v.toString();

bool _b(Object? v, [bool d = false]) => v is bool ? v : d;

int _idCounter = 0;

/// Id unico para un elemento del documento.
String newElementId() {
  _idCounter += 1;
  return '${DateTime.now().microsecondsSinceEpoch}$_idCounter';
}

/// Formato de un fragmento de texto.
class SpanAttrs {
  const SpanAttrs({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.size,
    this.color,
    this.bg,
    this.family,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final double? size;
  final int? color;
  final int? bg;
  final String? family;

  bool get isPlain =>
      !bold &&
      !italic &&
      !underline &&
      size == null &&
      color == null &&
      bg == null &&
      family == null;

  SpanAttrs withBold(bool v) => SpanAttrs(
      bold: v, italic: italic, underline: underline, size: size, color: color, bg: bg, family: family);

  SpanAttrs withItalic(bool v) => SpanAttrs(
      bold: bold, italic: v, underline: underline, size: size, color: color, bg: bg, family: family);

  SpanAttrs withUnderline(bool v) => SpanAttrs(
      bold: bold, italic: italic, underline: v, size: size, color: color, bg: bg, family: family);

  SpanAttrs withSize(double? v) => SpanAttrs(
      bold: bold, italic: italic, underline: underline, size: v, color: color, bg: bg, family: family);

  SpanAttrs withColor(int? v) => SpanAttrs(
      bold: bold, italic: italic, underline: underline, size: size, color: v, bg: bg, family: family);

  SpanAttrs withBg(int? v) => SpanAttrs(
      bold: bold, italic: italic, underline: underline, size: size, color: color, bg: v, family: family);

  SpanAttrs withFamily(String? v) => SpanAttrs(
      bold: bold, italic: italic, underline: underline, size: size, color: color, bg: bg, family: v);

  @override
  bool operator ==(Object other) =>
      other is SpanAttrs &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.size == size &&
      other.color == color &&
      other.bg == bg &&
      other.family == family;

  @override
  int get hashCode =>
      Object.hash(bold, italic, underline, size, color, bg, family);
}

/// Tramo de texto [start, end) con un formato.
class SpanRun {
  const SpanRun(this.start, this.end, this.attrs);

  final int start;
  final int end;
  final SpanAttrs attrs;

  Map<String, dynamic> toMap() => {
        's': start,
        'e': end,
        if (attrs.bold) 'b': true,
        if (attrs.italic) 'i': true,
        if (attrs.underline) 'u': true,
        if (attrs.size != null) 'sz': attrs.size,
        if (attrs.color != null) 'c': attrs.color,
        if (attrs.bg != null) 'bg': attrs.bg,
        if (attrs.family != null) 'f': attrs.family,
      };

  factory SpanRun.fromMap(Map<String, dynamic> m) => SpanRun(
        _i(m['s']),
        _i(m['e']),
        SpanAttrs(
          bold: _b(m['b']),
          italic: _b(m['i']),
          underline: _b(m['u']),
          size: m['sz'] is num ? (m['sz'] as num).toDouble() : null,
          color: m['c'] is num ? (m['c'] as num).toInt() : null,
          bg: m['bg'] is num ? (m['bg'] as num).toInt() : null,
          family: m['f'] == null ? null : _s(m['f']),
        ),
      );
}

/// Elemento del documento. type: p (parrafo), hr (separador), tbl (tabla),
/// co (cuadro destacado).
class RichElement {
  RichElement({
    required this.id,
    required this.type,
    this.text = '',
    List<SpanRun>? spans,
    this.align = 'left',
    this.indent = 0,
    this.list = 'none',
    this.heading = 0,
    this.size,
    this.family = 'default',
    this.color,
    this.bg,
    List<List<String>>? cells,
    this.header = true,
    this.striped = true,
    this.headerColor,
    this.callout = 'info',
    this.hr = 'line',
  })  : spans = spans ?? [],
        cells = cells ?? [];

  final String id;
  String type;

  // Parrafo y cuadro
  String text;
  List<SpanRun> spans;
  String align; // left, center, right, justify
  int indent; // 0 a 4
  String list; // none, bullet, number
  int heading; // 0 normal, 1 a 3 titulos
  double? size;
  String family; // default, serif, mono, rounded
  int? color;
  int? bg; // sombreado del parrafo

  // Tabla
  List<List<String>> cells;
  bool header;
  bool striped;
  int? headerColor;

  // Cuadro destacado y separador
  String callout; // info, important, example, tip, warning
  String hr; // line, thick, dashed, dots

  factory RichElement.paragraph() =>
      RichElement(id: newElementId(), type: 'p');

  factory RichElement.divider([String style = 'line']) =>
      RichElement(id: newElementId(), type: 'hr', hr: style);

  factory RichElement.table({int rows = 3, int cols = 3}) => RichElement(
        id: newElementId(),
        type: 'tbl',
        cells: [
          for (var r = 0; r < rows; r++)
            [for (var c = 0; c < cols; c++) ''],
        ],
      );

  factory RichElement.calloutBox([String kind = 'info']) =>
      RichElement(id: newElementId(), type: 'co', callout: kind);

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{'id': id, 't': type};
    switch (type) {
      case 'p':
        m['text'] = text;
        m['spans'] = [for (final r in spans) r.toMap()];
        m['al'] = align;
        m['ind'] = indent;
        m['ls'] = list;
        m['h'] = heading;
        m['f'] = family;
        if (size != null) m['sz'] = size;
        if (color != null) m['c'] = color;
        if (bg != null) m['bg'] = bg;
        break;
      case 'hr':
        m['hs'] = hr;
        break;
      case 'tbl':
        // Firestore no admite listas dentro de listas: cada fila es un mapa.
        m['rows'] = [
          for (final r in cells) {'c': List<String>.of(r)},
        ];
        m['hdr'] = header;
        m['str'] = striped;
        if (headerColor != null) m['hc'] = headerColor;
        break;
      case 'co':
        m['ck'] = callout;
        m['text'] = text;
        break;
    }
    return m;
  }

  factory RichElement.fromMap(Map<String, dynamic> m) {
    final type = _s(m['t'], 'p');
    final rows = <List<String>>[];
    final rawRows = m['rows'];
    if (rawRows is List) {
      for (final r in rawRows) {
        if (r is Map && r['c'] is List) {
          rows.add([for (final c in r['c'] as List) c.toString()]);
        }
      }
    }
    final spans = <SpanRun>[];
    final rawSpans = m['spans'];
    if (rawSpans is List) {
      for (final r in rawSpans) {
        if (r is Map) spans.add(SpanRun.fromMap(Map<String, dynamic>.from(r)));
      }
    }
    return RichElement(
      id: _s(m['id'], newElementId()),
      type: type,
      text: _s(m['text']),
      spans: spans,
      align: _s(m['al'], 'left'),
      indent: _i(m['ind']),
      list: _s(m['ls'], 'none'),
      heading: _i(m['h']),
      size: m['sz'] is num ? (m['sz'] as num).toDouble() : null,
      family: _s(m['f'], 'default'),
      color: m['c'] is num ? (m['c'] as num).toInt() : null,
      bg: m['bg'] is num ? (m['bg'] as num).toInt() : null,
      cells: rows,
      header: _b(m['hdr'], true),
      striped: _b(m['str'], true),
      headerColor: m['hc'] is num ? (m['hc'] as num).toInt() : null,
      callout: _s(m['ck'], 'info'),
      hr: _s(m['hs'], 'line'),
    );
  }
}

/// Documento completo.
class RichDoc {
  RichDoc({List<RichElement>? els, this.bg}) : els = els ?? [];

  final List<RichElement> els;

  /// Color de fondo de todo el documento.
  int? bg;

  Map<String, dynamic> toMap() => {
        'v': 1,
        if (bg != null) 'bg': bg,
        'els': [for (final e in els) e.toMap()],
      };

  factory RichDoc.fromMap(Object? raw) {
    if (raw is! Map) return RichDoc();
    final els = <RichElement>[];
    final list = raw['els'];
    if (list is List) {
      for (final e in list) {
        if (e is Map) els.add(RichElement.fromMap(Map<String, dynamic>.from(e)));
      }
    }
    return RichDoc(
      els: els,
      bg: raw['bg'] is num ? (raw['bg'] as num).toInt() : null,
    );
  }

  /// true si hay texto escrito (los separadores solos no cuentan).
  bool get hasContent => els.any((e) {
        switch (e.type) {
          case 'p':
          case 'co':
            return e.text.trim().isNotEmpty;
          case 'tbl':
            return e.cells.any((r) => r.any((c) => c.trim().isNotEmpty));
          default:
            return false;
        }
      });

  int get wordCount {
    var n = 0;
    for (final e in els) {
      final parts = <String>[
        if (e.type == 'p' || e.type == 'co') e.text,
        if (e.type == 'tbl') ...e.cells.expand((r) => r),
      ];
      for (final p in parts) {
        final t = p.trim();
        if (t.isNotEmpty) n += t.split(RegExp(r'\s+')).length;
      }
    }
    return n;
  }
}
