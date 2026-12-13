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
    this.strike = false,
    this.size,
    this.color,
    this.bg,
    this.family,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;
  final double? size;
  final int? color;
  final int? bg;
  final String? family;

  bool get isPlain =>
      !bold &&
      !italic &&
      !underline &&
      !strike &&
      size == null &&
      color == null &&
      bg == null &&
      family == null;

  SpanAttrs withBold(bool v) =>
      SpanAttrs(bold: v, italic: italic, underline: underline, strike: strike, size: size, color: color, bg: bg, family: family);

  SpanAttrs withItalic(bool v) =>
      SpanAttrs(bold: bold, italic: v, underline: underline, strike: strike, size: size, color: color, bg: bg, family: family);

  SpanAttrs withUnderline(bool v) =>
      SpanAttrs(bold: bold, italic: italic, underline: v, strike: strike, size: size, color: color, bg: bg, family: family);

  SpanAttrs withStrike(bool v) =>
      SpanAttrs(bold: bold, italic: italic, underline: underline, strike: v, size: size, color: color, bg: bg, family: family);

  SpanAttrs withSize(double? v) =>
      SpanAttrs(bold: bold, italic: italic, underline: underline, strike: strike, size: v, color: color, bg: bg, family: family);

  SpanAttrs withColor(int? v) =>
      SpanAttrs(bold: bold, italic: italic, underline: underline, strike: strike, size: size, color: v, bg: bg, family: family);

  SpanAttrs withBg(int? v) =>
      SpanAttrs(bold: bold, italic: italic, underline: underline, strike: strike, size: size, color: color, bg: v, family: family);

  SpanAttrs withFamily(String? v) =>
      SpanAttrs(bold: bold, italic: italic, underline: underline, strike: strike, size: size, color: color, bg: bg, family: v);

  @override
  bool operator ==(Object other) =>
      other is SpanAttrs &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strike == strike &&
      other.size == size &&
      other.color == color &&
      other.bg == bg &&
      other.family == family;

  @override
  int get hashCode =>
      Object.hash(bold, italic, underline, strike, size, color, bg, family);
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
        if (attrs.strike) 'st': true,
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
          strike: _b(m['st']),
          size: m['sz'] is num ? (m['sz'] as num).toDouble() : null,
          color: m['c'] is num ? (m['c'] as num).toInt() : null,
          bg: m['bg'] is num ? (m['bg'] as num).toInt() : null,
          family: m['f'] == null ? null : _s(m['f']),
        ),
      );
}

double? _d(Object? v) => v is num ? v.toDouble() : null;

int? _ni(Object? v) => v is num ? v.toInt() : null;

/// Formato propio de una celda de tabla (todo opcional).
class CellStyle {
  CellStyle({this.bg, this.color, this.bold, this.italic, this.align, this.size});

  int? bg;
  int? color;
  bool? bold;
  bool? italic;
  String? align; // left, center, right
  double? size;

  bool get isEmpty =>
      bg == null &&
      color == null &&
      bold == null &&
      italic == null &&
      align == null &&
      size == null;

  Map<String, dynamic> toMap() => {
        if (bg != null) 'bg': bg,
        if (color != null) 'c': color,
        if (bold != null) 'b': bold,
        if (italic != null) 'i': italic,
        if (align != null) 'al': align,
        if (size != null) 'sz': size,
      };

  factory CellStyle.fromMap(Map<String, dynamic> m) => CellStyle(
        bg: _ni(m['bg']),
        color: _ni(m['c']),
        bold: m['b'] is bool ? m['b'] as bool : null,
        italic: m['i'] is bool ? m['i'] as bool : null,
        align: m['al'] == null ? null : _s(m['al']),
        size: _d(m['sz']),
      );
}

/// Elemento del documento. type: p (parrafo), hr (separador), tbl (tabla),
/// co (cuadro destacado), img (imagen con texto al lado), ban (portada o
/// encabezado tipo diapositiva).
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
    this.lineHeight,
    this.spaceBefore,
    this.spaceAfter,
    this.letterSpacing,
    List<List<String>>? cells,
    this.header = true,
    this.striped = true,
    this.headerColor,
    List<double>? colWidths,
    this.fit = true,
    this.tableFont,
    this.cellPad,
    this.tableLine,
    this.tableAlign = 'left',
    this.vAlign = 'top',
    this.borderColor,
    this.borderWidth,
    this.stripeColor,
    this.firstColBold = false,
    Map<String, CellStyle>? cellStyles,
    this.callout = 'info',
    this.hr = 'line',
    this.url = '',
    this.title = '',
    this.caption = '',
    this.layout = 'left',
    this.mediaWidth,
    this.frame = 'rounded',
    this.bannerStyle = 'wine',
  })  : spans = spans ?? [],
        cells = cells ?? [],
        colWidths = colWidths ?? [],
        cellStyles = cellStyles ?? {};

  final String id;
  String type;

  // Parrafo, cuadro, imagen y portada
  String text;
  List<SpanRun> spans;
  String align; // left, center, right, justify
  int indent; // 0 a 4
  String list; // none, bullet, number, check
  /// 0 normal, 1 a 4 titulos, 5 titulo grande, 6 subtitulo, 7 cita.
  int heading;
  double? size;
  String family;
  int? color;
  int? bg; // sombreado del parrafo
  double? lineHeight; // interlineado (1.0 a 3.0)
  double? spaceBefore; // espacio antes del parrafo (px)
  double? spaceAfter; // espacio despues del parrafo (px)
  double? letterSpacing; // espaciado entre letras

  // Tabla
  List<List<String>> cells;
  bool header;
  bool striped;
  int? headerColor;
  List<double> colWidths; // ancho de cada columna (px o proporcion)
  bool fit; // true: la tabla ocupa todo el ancho (anchos proporcionales)
  double? tableFont; // tamano de letra de la tabla
  double? cellPad; // espaciado interno de las celdas
  double? tableLine; // interlineado de las celdas
  String tableAlign; // alineacion del texto de las celdas
  String vAlign; // top, middle, bottom
  int? borderColor;
  double? borderWidth;
  int? stripeColor;
  bool firstColBold;
  Map<String, CellStyle> cellStyles; // clave "fila:columna"

  // Cuadro destacado y separador
  String callout; // info, important, example, tip, warning
  String hr; // line, thick, dashed, dots

  // Imagen y portada
  String url; // http..., asset:..., ico:<nombre>
  String title;
  String caption;
  String layout; // left, right (texto al lado), full, center
  double? mediaWidth; // fraccion del ancho (0.2 a 1.0)
  String frame; // none, rounded, circle, shadow
  String bannerStyle; // wine, dark, light, soft

  static const List<double> lineHeights = [1.0, 1.15, 1.5, 2.0, 2.5, 3.0];

  CellStyle? cellStyle(int r, int c) => cellStyles['$r:$c'];

  CellStyle cellStyleFor(int r, int c) =>
      cellStyles.putIfAbsent('$r:$c', () => CellStyle());

  /// Ancho de la columna [c]; 160 si no se ha ajustado.
  double colWidth(int c) =>
      c < colWidths.length && colWidths[c] > 0 ? colWidths[c] : 160;

  void ensureColWidths() {
    final cols = cells.isEmpty ? 0 : cells.first.length;
    while (colWidths.length < cols) {
      colWidths.add(160);
    }
    if (colWidths.length > cols) colWidths.removeRange(cols, colWidths.length);
  }

  /// Inserta una fila en [at] y mueve los formatos de celda.
  void insertRow(int at) {
    final cols = cells.isEmpty ? 1 : cells.first.length;
    cells.insert(at, [for (var c = 0; c < cols; c++) '']);
    _shiftStyles(rowFrom: at, rowDelta: 1);
  }

  void removeRow(int at) {
    if (cells.length <= 1) return;
    cells.removeAt(at);
    cellStyles.removeWhere((k, _) => k.startsWith('$at:'));
    _shiftStyles(rowFrom: at + 1, rowDelta: -1);
  }

  void insertCol(int at) {
    for (final r in cells) {
      r.insert(at, '');
    }
    ensureColWidths();
    colWidths.insert(at, 160);
    colWidths.removeLast();
    _shiftStyles(colFrom: at, colDelta: 1);
  }

  void removeCol(int at) {
    if (cells.isEmpty || cells.first.length <= 1) return;
    for (final r in cells) {
      r.removeAt(at);
    }
    if (at < colWidths.length) colWidths.removeAt(at);
    cellStyles.removeWhere((k, _) => k.endsWith(':$at'));
    _shiftStyles(colFrom: at + 1, colDelta: -1);
  }

  void _shiftStyles({
    int rowFrom = 1 << 30,
    int rowDelta = 0,
    int colFrom = 1 << 30,
    int colDelta = 0,
  }) {
    final next = <String, CellStyle>{};
    cellStyles.forEach((k, v) {
      final parts = k.split(':');
      var r = int.tryParse(parts.first) ?? 0;
      var c = int.tryParse(parts.last) ?? 0;
      if (r >= rowFrom) r += rowDelta;
      if (c >= colFrom) c += colDelta;
      if (r >= 0 && c >= 0) next['$r:$c'] = v;
    });
    cellStyles
      ..clear()
      ..addAll(next);
  }

  factory RichElement.paragraph({int heading = 0, String text = ''}) =>
      RichElement(id: newElementId(), type: 'p', heading: heading, text: text);

  factory RichElement.divider([String style = 'line']) =>
      RichElement(id: newElementId(), type: 'hr', hr: style);

  factory RichElement.table({int rows = 3, int cols = 3}) => RichElement(
        id: newElementId(),
        type: 'tbl',
        cells: [
          for (var r = 0; r < rows; r++)
            [for (var c = 0; c < cols; c++) ''],
        ],
        colWidths: [for (var c = 0; c < cols; c++) 160],
      );

  factory RichElement.calloutBox([String kind = 'info']) =>
      RichElement(id: newElementId(), type: 'co', callout: kind);

  factory RichElement.image({String url = '', String layout = 'left'}) =>
      RichElement(
        id: newElementId(),
        type: 'img',
        url: url,
        layout: layout,
        mediaWidth: layout == 'full' ? 1.0 : 0.42,
        frame: 'circle',
      );

  factory RichElement.banner({String title = '', String subtitle = ''}) =>
      RichElement(
        id: newElementId(),
        type: 'ban',
        title: title,
        text: subtitle,
      );

  void _textToMap(Map<String, dynamic> m) {
    m['text'] = text;
    if (spans.isNotEmpty) m['spans'] = [for (final r in spans) r.toMap()];
  }

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{'id': id, 't': type};
    switch (type) {
      case 'p':
        _textToMap(m);
        m['al'] = align;
        m['ind'] = indent;
        m['ls'] = list;
        m['h'] = heading;
        m['f'] = family;
        if (size != null) m['sz'] = size;
        if (color != null) m['c'] = color;
        if (bg != null) m['bg'] = bg;
        if (lineHeight != null) m['lh'] = lineHeight;
        if (spaceBefore != null) m['sb'] = spaceBefore;
        if (spaceAfter != null) m['sa'] = spaceAfter;
        if (letterSpacing != null) m['lsp'] = letterSpacing;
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
        if (colWidths.isNotEmpty) m['cw'] = List<double>.of(colWidths);
        m['fit'] = fit;
        if (tableFont != null) m['tfs'] = tableFont;
        if (cellPad != null) m['pad'] = cellPad;
        if (tableLine != null) m['tlh'] = tableLine;
        m['tal'] = tableAlign;
        m['tva'] = vAlign;
        if (borderColor != null) m['bc'] = borderColor;
        if (borderWidth != null) m['bw'] = borderWidth;
        if (stripeColor != null) m['sc'] = stripeColor;
        if (firstColBold) m['fcb'] = true;
        final styles = <String, dynamic>{};
        cellStyles.forEach((k, v) {
          if (!v.isEmpty) styles[k] = v.toMap();
        });
        if (styles.isNotEmpty) m['cs'] = styles;
        break;
      case 'co':
        m['ck'] = callout;
        _textToMap(m);
        if (size != null) m['sz'] = size;
        break;
      case 'img':
        _textToMap(m);
        m['url'] = url;
        m['ttl'] = title;
        m['cap'] = caption;
        m['lay'] = layout;
        m['al'] = align;
        if (mediaWidth != null) m['mw'] = mediaWidth;
        m['fr'] = frame;
        if (bg != null) m['bg'] = bg;
        if (size != null) m['sz'] = size;
        break;
      case 'ban':
        _textToMap(m);
        m['ttl'] = title;
        m['bs'] = bannerStyle;
        m['al'] = align;
        if (size != null) m['sz'] = size;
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
    final widths = <double>[];
    final rawW = m['cw'];
    if (rawW is List) {
      for (final w in rawW) {
        widths.add(w is num ? w.toDouble() : 160);
      }
    }
    final styles = <String, CellStyle>{};
    final rawCs = m['cs'];
    if (rawCs is Map) {
      rawCs.forEach((k, v) {
        if (v is Map) {
          styles[k.toString()] = CellStyle.fromMap(Map<String, dynamic>.from(v));
        }
      });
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
      size: _d(m['sz']),
      family: _s(m['f'], 'default'),
      color: _ni(m['c']),
      bg: _ni(m['bg']),
      lineHeight: _d(m['lh']),
      spaceBefore: _d(m['sb']),
      spaceAfter: _d(m['sa']),
      letterSpacing: _d(m['lsp']),
      cells: rows,
      header: _b(m['hdr'], true),
      striped: _b(m['str'], true),
      headerColor: _ni(m['hc']),
      colWidths: widths,
      fit: _b(m['fit'], true),
      tableFont: _d(m['tfs']),
      cellPad: _d(m['pad']),
      tableLine: _d(m['tlh']),
      tableAlign: _s(m['tal'], 'left'),
      vAlign: _s(m['tva'], 'top'),
      borderColor: _ni(m['bc']),
      borderWidth: _d(m['bw']),
      stripeColor: _ni(m['sc']),
      firstColBold: _b(m['fcb']),
      cellStyles: styles,
      callout: _s(m['ck'], 'info'),
      hr: _s(m['hs'], 'line'),
      url: _s(m['url']),
      title: _s(m['ttl']),
      caption: _s(m['cap']),
      layout: _s(m['lay'], 'left'),
      mediaWidth: _d(m['mw']),
      frame: _s(m['fr'], 'rounded'),
      bannerStyle: _s(m['bs'], 'wine'),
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
          case 'img':
            return e.url.trim().isNotEmpty || e.text.trim().isNotEmpty;
          case 'ban':
            return e.title.trim().isNotEmpty || e.text.trim().isNotEmpty;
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
        if (e.type == 'p' ||
            e.type == 'co' ||
            e.type == 'img' ||
            e.type == 'ban')
          e.text,
        if (e.type == 'img' || e.type == 'ban') e.title,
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
