import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';

/// Estilos compartidos entre el editor y la vista del alumno.
class RichStyle {
  RichStyle._();

  static const Map<String, String> familyLabels = {
    'default': 'Predeterminada',
    'serif': 'Serif (Merriweather)',
    'mono': 'Codigo (Source Code Pro)',
    'rounded': 'Redondeada (Nunito)',
  };

  static const List<int> sizes = [12, 14, 16, 18, 20, 24, 28, 32, 40, 48];

  static TextStyle family(String? f, TextStyle base) {
    switch (f) {
      case 'serif':
        return GoogleFonts.merriweather(textStyle: base);
      case 'mono':
        return GoogleFonts.sourceCodePro(textStyle: base);
      case 'rounded':
        return GoogleFonts.nunito(textStyle: base);
      default:
        return base;
    }
  }

  /// Estilo base de un parrafo segun su tipo (normal o titulo) y ajustes.
  static TextStyle paragraph(RichElement e) {
    var size = e.size ?? 16;
    FontWeight? weight;
    var color = CoursesColors.gray700;
    switch (e.heading) {
      case 1:
        size = e.size ?? 30;
        weight = FontWeight.w800;
        color = CoursesColors.ink;
        break;
      case 2:
        size = e.size ?? 24;
        weight = FontWeight.w800;
        color = CoursesColors.ink;
        break;
      case 3:
        size = e.size ?? 19;
        weight = FontWeight.w700;
        color = CoursesColors.ink;
        break;
    }
    final s = TextStyle(
      fontSize: size,
      height: 1.5,
      fontWeight: weight,
      color: e.color != null ? Color(e.color!) : color,
    );
    return family(e.family, s);
  }

  static TextStyle span(SpanAttrs a, TextStyle base) {
    var s = base;
    if (a.family != null) s = family(a.family, s);
    return s.copyWith(
      fontWeight: a.bold ? FontWeight.w800 : null,
      fontStyle: a.italic ? FontStyle.italic : null,
      decoration: a.underline ? TextDecoration.underline : null,
      fontSize: a.size,
      color: a.color == null ? null : Color(a.color!),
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
