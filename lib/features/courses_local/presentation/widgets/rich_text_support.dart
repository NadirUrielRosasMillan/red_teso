import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';

/// Estilos compartidos entre el editor y la vista del alumno.
class RichStyle {
  RichStyle._();

  static const Map<String, String> familyLabels = {
    'default': 'Predeterminada',
    'poppins': 'Poppins',
    'montserrat': 'Montserrat',
    'roboto': 'Roboto',
    'opensans': 'Open Sans',
    'raleway': 'Raleway',
    'oswald': 'Oswald',
    'rounded': 'Nunito',
    'serif': 'Merriweather',
    'playfair': 'Playfair Display',
    'lora': 'Lora',
    'slab': 'Roboto Slab',
    'mono': 'Source Code Pro',
  };

  static const List<int> sizes = [
    8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40, 48, 56, 64, 72,
  ];

  /// Estilos de parrafo, como en Word.
  static const Map<int, String> headingLabels = {
    0: 'Texto normal',
    5: 'Titulo principal',
    6: 'Subtitulo',
    1: 'Titulo 1',
    2: 'Titulo 2',
    3: 'Titulo 3',
    4: 'Titulo 4',
    7: 'Cita',
  };

  static TextStyle family(String? f, TextStyle base) {
    switch (f) {
      case 'serif':
        return GoogleFonts.merriweather(textStyle: base);
      case 'mono':
        return GoogleFonts.sourceCodePro(textStyle: base);
      case 'rounded':
        return GoogleFonts.nunito(textStyle: base);
      case 'poppins':
        return GoogleFonts.poppins(textStyle: base);
      case 'montserrat':
        return GoogleFonts.montserrat(textStyle: base);
      case 'roboto':
        return GoogleFonts.roboto(textStyle: base);
      case 'opensans':
        return GoogleFonts.openSans(textStyle: base);
      case 'raleway':
        return GoogleFonts.raleway(textStyle: base);
      case 'oswald':
        return GoogleFonts.oswald(textStyle: base);
      case 'playfair':
        return GoogleFonts.playfairDisplay(textStyle: base);
      case 'lora':
        return GoogleFonts.lora(textStyle: base);
      case 'slab':
        return GoogleFonts.robotoSlab(textStyle: base);
      default:
        return base;
    }
  }

  /// Tamano por defecto de cada estilo de parrafo.
  static double defaultSize(int heading) {
    switch (heading) {
      case 1:
        return 32;
      case 2:
        return 26;
      case 3:
        return 21;
      case 4:
        return 18;
      case 5:
        return 44;
      case 6:
        return 20;
      case 7:
        return 18;
      default:
        return 16;
    }
  }

  /// Estilo base de un parrafo segun su tipo (normal o titulo) y ajustes.
  static TextStyle paragraph(RichElement e) {
    final size = e.size ?? defaultSize(e.heading);
    FontWeight? weight;
    FontStyle? fontStyle;
    var color = CoursesColors.gray700;
    var height = 1.6;
    double? spacing;
    switch (e.heading) {
      case 1:
      case 2:
        weight = FontWeight.w800;
        color = CoursesColors.ink;
        height = 1.25;
        break;
      case 3:
      case 4:
        weight = FontWeight.w700;
        color = CoursesColors.ink;
        height = 1.3;
        break;
      case 5:
        weight = FontWeight.w900;
        color = CoursesColors.ink;
        height = 1.1;
        spacing = -0.5;
        break;
      case 6:
        weight = FontWeight.w500;
        color = CoursesColors.wine700;
        height = 1.4;
        break;
      case 7:
        fontStyle = FontStyle.italic;
        color = CoursesColors.wine800;
        height = 1.55;
        break;
    }
    final s = TextStyle(
      fontSize: size,
      height: e.lineHeight ?? height,
      fontWeight: weight,
      fontStyle: fontStyle,
      letterSpacing: e.letterSpacing ?? spacing,
      color: e.color != null ? CoursesColors.textFor(e.color!) : color,
    );
    return family(e.family, s);
  }

  /// Texto de una celda, cuadro o portada con la fuente indicada.
  static TextStyle plain({
    double size = 16,
    double height = 1.6,
    FontWeight? weight,
    Color? color,
    String? fontFamily,
  }) =>
      family(
        fontFamily,
        TextStyle(
          fontSize: size,
          height: height,
          fontWeight: weight,
          color: color ?? CoursesColors.gray700,
        ),
      );

  static TextStyle span(SpanAttrs a, TextStyle base) {
    var s = base;
    if (a.family != null) s = family(a.family, s);
    return s.copyWith(
      fontWeight: a.bold ? FontWeight.w800 : null,
      fontStyle: a.italic ? FontStyle.italic : null,
      decoration: (a.underline || a.strike)
          ? TextDecoration.combine([
              if (a.underline) TextDecoration.underline,
              if (a.strike) TextDecoration.lineThrough,
            ])
          : null,
      fontSize: a.size,
      color: a.color != null
          ? (a.bg != null ? Color(a.color!) : CoursesColors.textFor(a.color!))
          // Resaltado claro en modo oscuro: letra oscura para que se lea.
          : (a.bg != null &&
                  CoursesColors.dark &&
                  Color(a.bg!).computeLuminance() > 0.45
              ? CoursesColors.inkFixed
              : null),
      backgroundColor: a.bg == null ? null : Color(a.bg!),
    );
  }

  static TextAlign align(String a) {
    switch (a) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      case 'justify':
        return TextAlign.justify;
      default:
        return TextAlign.left;
    }
  }

  static List<SpanAttrs> expand(String text, List<SpanRun> runs) {
    final chars = List<SpanAttrs>.filled(text.length, const SpanAttrs());
    for (final r in runs) {
      for (var i = r.start; i < r.end && i < text.length; i++) {
        if (i >= 0) chars[i] = r.attrs;
      }
    }
    return chars;
  }

  static List<InlineSpan> spans(
    String text,
    List<SpanRun> runs,
    TextStyle base,
  ) {
    if (text.isEmpty) return const [];
    final chars = expand(text, runs);
    final out = <InlineSpan>[];
    var i = 0;
    while (i < text.length) {
      var j = i + 1;
      while (j < text.length && chars[j] == chars[i]) {
        j++;
      }
      out.add(TextSpan(text: text.substring(i, j), style: span(chars[i], base)));
      i = j;
    }
    return out;
  }
}

/// Controlador de texto que recuerda el formato de cada caracter, para poder
/// dar negritas, color o tamano solo a lo que el profesor selecciona.
class RichSpanController extends TextEditingController {
  RichSpanController({String text = '', List<SpanRun> runs = const []})
      : _chars = RichStyle.expand(text, runs),
        _last = text,
        super(text: text);

  List<SpanAttrs> _chars;
  String _last;

  /// Formato que se aplicara al proximo texto escrito (cursor sin seleccion).
  SpanAttrs? pending;

  /// Aumenta con cada cambio de texto o de formato.
  int version = 0;

  @override
  set value(TextEditingValue newValue) {
    final newText = newValue.text;
    if (newText != _last) {
      _reshape(_last, newText);
      _last = newText;
    }
    super.value = newValue;
  }

  void _reshape(String old, String neu) {
    var p = 0;
    while (p < old.length && p < neu.length && old[p] == neu[p]) {
      p++;
    }
    var sOld = old.length;
    var sNew = neu.length;
    while (sOld > p && sNew > p && old[sOld - 1] == neu[sNew - 1]) {
      sOld--;
      sNew--;
    }
    final inserted = sNew - p;
    SpanAttrs fill = const SpanAttrs();
    if (_chars.isNotEmpty) {
      fill = p > 0 ? _chars[p - 1] : _chars[0];
    }
    if (pending != null && inserted > 0) {
      fill = pending!;
      pending = null;
    }
    final next = <SpanAttrs>[
      ..._chars.sublist(0, _bound(p, _chars.length)),
      for (var i = 0; i < inserted; i++) fill,
      ..._chars.sublist(_bound(sOld, _chars.length)),
    ];
    _chars = next.length == neu.length
        ? next
        : List<SpanAttrs>.filled(neu.length, const SpanAttrs());
    version++;
  }

  static int _bound(int v, int max) => v < 0 ? 0 : (v > max ? max : v);

  SpanAttrs attrsAt(int cursor) {
    if (_chars.isEmpty) return pending ?? const SpanAttrs();
    final i = _bound(cursor - 1, _chars.length - 1);
    return pending ?? _chars[i];
  }

  /// true si todo el texto seleccionado (o el del cursor) cumple [test].
  bool selectionHas(bool Function(SpanAttrs a) test) {
    final sel = selection;
    if (_chars.isEmpty) return test(pending ?? const SpanAttrs());
    if (!sel.isValid || sel.isCollapsed) {
      return test(attrsAt(sel.isValid ? sel.start : 0));
    }
    for (var i = sel.start; i < sel.end && i < _chars.length; i++) {
      if (!test(_chars[i])) return false;
    }
    return true;
  }

  /// Aplica [f] a la seleccion; sin seleccion, a todo el parrafo; si esta
  /// vacio, al texto que se escriba despues.
  void applyFormat(SpanAttrs Function(SpanAttrs a) f) {
    final sel = selection;
    final hasSel = sel.isValid && !sel.isCollapsed;
    if (hasSel) {
      for (var i = sel.start; i < sel.end && i < _chars.length; i++) {
        _chars[i] = f(_chars[i]);
      }
    } else if (_chars.isNotEmpty) {
      for (var i = 0; i < _chars.length; i++) {
        _chars[i] = f(_chars[i]);
      }
    } else {
      pending = f(pending ?? const SpanAttrs());
    }
    version++;
    notifyListeners();
  }

  /// Quita todo el formato de la seleccion (o del parrafo).
  void clearFormat() => applyFormat((_) => const SpanAttrs());

  List<SpanRun> toRuns() {
    final runs = <SpanRun>[];
    var i = 0;
    while (i < _chars.length) {
      var j = i + 1;
      while (j < _chars.length && _chars[j] == _chars[i]) {
        j++;
      }
      if (!_chars[i].isPlain) runs.add(SpanRun(i, j, _chars[i]));
      i = j;
    }
    return runs;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    if (text.isEmpty || _chars.length != text.length) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final children = <InlineSpan>[];
    var i = 0;
    while (i < text.length) {
      var j = i + 1;
      while (j < text.length && _chars[j] == _chars[i]) {
        j++;
      }
      children.add(
        TextSpan(
          text: text.substring(i, j),
          style: RichStyle.span(_chars[i], base),
        ),
      );
      i = j;
    }
    return TextSpan(style: base, children: children);
  }
}
