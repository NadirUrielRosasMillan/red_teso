import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';
import 'rich_media.dart';
import 'rich_text_support.dart';

/// Apariencia de cada tipo de cuadro destacado.
class CalloutLook {
  const CalloutLook(this.icon, this.label, this.bar, this.bg);

  final IconData icon;
  final String label;
  final Color bar;
  final Color bg;
}

const Map<String, String> kCalloutLabels = {
  'info': 'Informacion',
  'important': 'Importante',
  'example': 'Ejemplo',
  'tip': 'Consejo',
  'warning': 'Cuidado',
};

CalloutLook calloutLook(String kind) {
  switch (kind) {
    case 'important':
      return CalloutLook(
        Icons.priority_high_rounded,
        'Importante',
        CoursesColors.wine800,
        CoursesColors.wine100,
      );
    case 'example':
      return CalloutLook(
        Icons.lightbulb_outline_rounded,
        'Ejemplo',
        CoursesColors.gray700,
        CoursesColors.gray100,
      );
    case 'tip':
      return CalloutLook(
        Icons.tips_and_updates_outlined,
        'Consejo',
        CoursesColors.wine600,
        CoursesColors.wine50,
      );
    case 'warning':
      return CalloutLook(
        Icons.warning_amber_rounded,
        'Cuidado',
        CoursesColors.ink,
        CoursesColors.gray100,
      );
    default:
      return CalloutLook(
        Icons.info_outline_rounded,
        'Informacion',
        CoursesColors.wine600,
        CoursesColors.wine50,
      );
  }
}

/// Espacio vertical por defecto antes y despues de cada estilo de parrafo.
EdgeInsets richParagraphSpacing(RichElement e) {
  double before;
  double after;
  switch (e.heading) {
    case 5:
      before = 8;
      after = 6;
      break;
    case 1:
    case 2:
      before = 18;
      after = 6;
      break;
    case 3:
    case 4:
      before = 12;
      after = 4;
      break;
    case 6:
      before = 0;
      after = 10;
      break;
    default:
      before = 4;
      after = 4;
  }
  return EdgeInsets.only(
    top: e.spaceBefore ?? before,
    bottom: e.spaceAfter ?? after,
  );
}

/// Muestra un documento enriquecido tal como lo ve el alumno.
class RichDocView extends StatelessWidget {
  const RichDocView({super.key, required this.doc, this.selectable = true});

  final RichDoc doc;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var counter = 0;
    for (final e in doc.els) {
      if (e.type == 'p' && e.list == 'number') {
        counter++;
      } else {
        counter = 0;
      }
      children.add(RichElementView(element: e, number: counter));
    }
    final content = Container(
      width: double.infinity,
      padding: EdgeInsets.all(doc.bg != null ? 22 : 0),
      decoration: doc.bg == null
          ? null
          : BoxDecoration(
              color: CoursesColors.surfaceFor(doc.bg!),
              borderRadius: BorderRadius.circular(18),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
    return selectable ? SelectionArea(child: content) : content;
  }
}

/// Un elemento del documento tal como lo ve el alumno.
class RichElementView extends StatelessWidget {
  const RichElementView({super.key, required this.element, this.number = 0});

  final RichElement element;
  final int number;

  @override
  Widget build(BuildContext context) {
    final e = element;
    switch (e.type) {
      case 'hr':
        return _divider(e);
      case 'tbl':
        return RichTableView(element: e);
      case 'co':
        return _callout(e);
      case 'img':
        return RichImageText(element: e);
      case 'ban':
        return RichBanner(element: e);
      default:
        return _paragraph(e, number);
    }
  }

  Widget _paragraph(RichElement e, int number) {
    final base = RichStyle.paragraph(e);
    Widget text = e.text.isEmpty
        ? SizedBox(height: (base.fontSize ?? 16) * 1.2)
        : Text.rich(
            TextSpan(style: base, children: RichStyle.spans(e.text, e.spans, base)),
            textAlign: RichStyle.align(e.align),
          );
    if (e.list != 'none') {
      text = Row(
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
                    e.list == 'bullet' ? '•' : '$number.',
                    style: base.copyWith(
                      color: CoursesColors.wine600,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          Expanded(child: text),
        ],
      );
    }
    if (e.heading == 7) {
      text = Container(
        padding: const EdgeInsets.fromLTRB(18, 6, 10, 6),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: CoursesColors.wine500, width: 4),
          ),
        ),
        child: text,
      );
    }
    Widget w = Padding(
      padding: EdgeInsets.only(left: e.indent * 28.0),
      child: text,
    );
    if (e.bg != null) {
      w = Container(
        width: double.infinity,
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

  Widget _divider(RichElement e) {
    Widget line;
    switch (e.hr) {
      case 'thick':
        line = Container(
          height: 4,
          decoration: BoxDecoration(
            color: CoursesColors.wine600,
            borderRadius: BorderRadius.circular(2),
          ),
        );
        break;
      case 'dots':
        line = Center(
          child: Text(
            '•   •   •',
            style: TextStyle(
              color: CoursesColors.wine500,
              fontSize: 18,
              letterSpacing: 4,
            ),
          ),
        );
        break;
      case 'dashed':
        line = LayoutBuilder(
          builder: (context, box) {
            final count = math.max(1, (box.maxWidth / 16).floor());
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < count; i++)
                  Container(width: 9, height: 2, color: CoursesColors.gray400),
              ],
            );
          },
        );
        break;
      default:
        line = Divider(height: 1, thickness: 1, color: CoursesColors.line);
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: line);
  }

  Widget _callout(RichElement e) {
    final look = calloutLook(e.callout);
    final base = RichStyle.plain(
      size: e.size ?? 15.5,
      color: CoursesColors.gray700,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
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
                      if (e.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text.rich(
                          TextSpan(
                            style: base,
                            children: RichStyle.spans(e.text, e.spans, base),
                          ),
                        ),
                      ],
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
}

/// Medidas efectivas de una tabla.
class RichTableMetrics {
  RichTableMetrics(this.e)
      : font = e.tableFont ?? 15,
        pad = e.cellPad ?? 12,
        line = e.tableLine ?? 1.45,
        border = e.borderWidth ?? 1,
        borderColor =
            e.borderColor != null ? Color(e.borderColor!) : CoursesColors.line,
        head = Color(e.headerColor ?? 0xFF6D1A36),
        stripe =
            e.stripeColor != null ? Color(e.stripeColor!) : CoursesColors.wine50;

  final RichElement e;
  final double font;
  final double pad;
  final double line;
  final double border;
  final Color borderColor;
  final Color head;
  final Color stripe;

  Color get headText =>
      head.computeLuminance() > 0.6 ? CoursesColors.inkFixed : Colors.white;

  bool isHeader(int r) => e.header && r == 0;

  Color rowColor(int r) {
    if (isHeader(r)) return head;
    final body = r - (e.header ? 1 : 0);
    return e.striped && body.isOdd ? stripe : CoursesColors.white;
  }

  Color cellColor(int r, int c) {
    final cs = e.cellStyle(r, c);
    return cs?.bg != null ? Color(cs!.bg!) : rowColor(r);
  }

  TextStyle cellText(int r, int c) {
    final cs = e.cellStyle(r, c);
    final header = isHeader(r);
    final bold = cs?.bold ?? (header || (e.firstColBold && c == 0));
    Color color = header ? headText : CoursesColors.gray700;
    if (cs?.bg != null && cs?.color == null) {
      color = Color(cs!.bg!).computeLuminance() > 0.5
          ? CoursesColors.inkFixed
          : Colors.white;
    }
    return TextStyle(
      fontSize: cs?.size ?? font,
      height: line,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
      fontStyle: (cs?.italic ?? false) ? FontStyle.italic : null,
      color: cs?.color != null ? Color(cs!.color!) : color,
    );
  }

  TextAlign cellAlign(int r, int c) =>
      RichStyle.align(e.cellStyle(r, c)?.align ?? e.tableAlign);

  Alignment get vertical {
    switch (e.vAlign) {
      case 'middle':
        return Alignment.centerLeft;
      case 'bottom':
        return Alignment.bottomLeft;
      default:
        return Alignment.topLeft;
    }
  }

  /// Envuelve cada fila con el ancho de columna que corresponde.
  Widget sized(int c, Widget child) {
    final w = e.colWidth(c);
    return e.fit
        ? Expanded(flex: math.max(1, (w * 10).round()), child: child)
        : SizedBox(width: w, child: child);
  }

  BoxBorder cellBorder(int r, int c, int rows, int cols) => Border(
        right: c < cols - 1 && border > 0
            ? BorderSide(color: borderColor, width: border)
            : BorderSide.none,
        bottom: r < rows - 1 && border > 0
            ? BorderSide(color: borderColor, width: border)
            : BorderSide.none,
      );

  Widget frame(Widget table) {
    Widget w = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: border > 0
            ? Border.all(color: borderColor, width: border)
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(border > 0 ? 11 : 12),
        child: table,
      ),
    );
    if (!e.fit) {
      w = SingleChildScrollView(scrollDirection: Axis.horizontal, child: w);
    }
    return w;
  }
}

/// Tabla con anchos de columna, letra, espaciado y colores configurables.
class RichTableView extends StatelessWidget {
  const RichTableView({super.key, required this.element});

  final RichElement element;

  @override
  Widget build(BuildContext context) {
    final e = element;
    if (e.cells.isEmpty || e.cells.first.isEmpty) return const SizedBox.shrink();
    final m = RichTableMetrics(e);
    final rows = e.cells.length;
    final cols = e.cells.first.length;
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
                for (var c = 0; c < cols; c++)
                  m.sized(
                    c,
                    Container(
                      alignment: m.vertical,
                      padding: EdgeInsets.symmetric(
                        horizontal: m.pad + 2,
                        vertical: m.pad,
                      ),
                      decoration: BoxDecoration(
                        color: m.cellColor(r, c),
                        border: m.cellBorder(r, c, rows, cols),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(
                          c < e.cells[r].length ? e.cells[r][c] : '',
                          textAlign: m.cellAlign(r, c),
                          style: m.cellText(r, c),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: m.frame(
        e.fit ? table : IntrinsicWidth(child: table),
      ),
    );
  }
}

/// Imagen o ilustracion con un titulo y texto al lado (como las lecciones
/// de NetAcad) o sola a todo lo ancho.
class RichImageText extends StatelessWidget {
  const RichImageText({
    super.key,
    required this.element,
    this.textEditor,
    this.titleEditor,
  });

  final RichElement element;

  /// En el editor, reemplazan el texto por campos editables.
  final Widget? textEditor;
  final Widget? titleEditor;

  @override
  Widget build(BuildContext context) {
    final e = element;
    final base = RichStyle.plain(size: e.size ?? 16.5, color: CoursesColors.gray700);
    final hasTitle = e.title.trim().isNotEmpty || titleEditor != null;
    final hasText = e.text.trim().isNotEmpty || textEditor != null;

    final textCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasTitle)
          titleEditor ??
              Text(
                e.title,
                style: TextStyle(
                  fontSize: (e.size ?? 16.5) + 3,
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.ink,
                  height: 1.3,
                ),
              ),
        if (hasTitle && hasText) const SizedBox(height: 12),
        if (hasText)
          textEditor ??
              Text.rich(
                TextSpan(
                  style: base,
                  children: RichStyle.spans(e.text, e.spans, base),
                ),
                textAlign: RichStyle.align(e.align),
              ),
      ],
    );

    Widget media(double width) => SizedBox(
          width: width,
          child: Column(
            children: [
              RichMedia(source: e.url, frame: e.frame),
              if (e.caption.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  e.caption,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: CoursesColors.muted,
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: LayoutBuilder(
        builder: (context, box) {
          final full = box.maxWidth;
          final frac = (e.mediaWidth ?? (e.layout == 'full' ? 1.0 : 0.42))
              .clamp(0.15, 1.0);
          final side = e.layout == 'left' || e.layout == 'right';
          if (!side || full < 560) {
            final w = side ? math.min(full * 0.62, 300.0) : full * frac;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(child: media(w)),
                if (hasTitle || hasText) ...[
                  const SizedBox(height: 18),
                  SizedBox(width: double.infinity, child: textCol),
                ],
              ],
            );
          }
          final mw = full * frac.clamp(0.2, 0.65);
          final gap = math.max(24.0, full * 0.05);
          final children = <Widget>[
            media(mw),
            SizedBox(width: gap),
            Expanded(child: textCol),
          ];
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children:
                e.layout == 'right' ? children.reversed.toList() : children,
          );
        },
      ),
    );
  }
}

/// Portada o encabezado tipo diapositiva.
class RichBanner extends StatelessWidget {
  const RichBanner({
    super.key,
    required this.element,
    this.titleEditor,
    this.textEditor,
  });

  final RichElement element;
  final Widget? titleEditor;
  final Widget? textEditor;

  @override
  Widget build(BuildContext context) {
    final e = element;
    final look = bannerLook(e.bannerStyle);
    final center = e.align == 'center';
    final titleSize = e.size ?? 36;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: look.gradient,
          ),
          border: e.bannerStyle == 'light'
              ? Border.all(color: const Color(0xFFE6E3E4))
              : null,
        ),
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: look.kicker.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              right: 70,
              bottom: -90,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: look.kicker.withValues(alpha: 0.10),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 34, 32, 34),
              child: Column(
                crossAxisAlignment:
                    center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: look.kicker,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 16),
                  titleEditor ??
                      Text(
                        e.title.isEmpty ? 'Titulo' : e.title,
                        textAlign: center ? TextAlign.center : TextAlign.left,
                        style: TextStyle(
                          color: look.title,
                          fontSize: titleSize,
                          fontWeight: FontWeight.w900,
                          height: 1.12,
                          letterSpacing: -0.4,
                        ),
                      ),
                  if (e.text.trim().isNotEmpty || textEditor != null) ...[
                    const SizedBox(height: 12),
                    textEditor ??
                        Text(
                          e.text,
                          textAlign: center ? TextAlign.center : TextAlign.left,
                          style: TextStyle(
                            color: look.text,
                            fontSize: math.max(14, titleSize * 0.47),
                            height: 1.5,
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
