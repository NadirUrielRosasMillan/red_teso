import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/rich_doc.dart';
import '../theme/courses_theme.dart';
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
      return const CalloutLook(
        Icons.priority_high_rounded,
        'Importante',
        CoursesColors.green800,
        CoursesColors.green100,
      );
    case 'example':
      return const CalloutLook(
        Icons.lightbulb_outline_rounded,
        'Ejemplo',
        CoursesColors.gray700,
        CoursesColors.gray100,
      );
    case 'tip':
      return const CalloutLook(
        Icons.tips_and_updates_outlined,
        'Consejo',
        CoursesColors.green600,
        CoursesColors.green50,
      );
    case 'warning':
      return const CalloutLook(
        Icons.warning_amber_rounded,
        'Cuidado',
        CoursesColors.ink,
        CoursesColors.gray100,
      );
    default:
      return const CalloutLook(
        Icons.info_outline_rounded,
        'Informacion',
        CoursesColors.green600,
        CoursesColors.green50,
      );
  }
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
      children.add(_element(e, counter));
    }
    final content = Container(
      width: double.infinity,
      padding: EdgeInsets.all(doc.bg != null ? 18 : 0),
      decoration: doc.bg == null
          ? null
          : BoxDecoration(
              color: Color(doc.bg!),
              borderRadius: BorderRadius.circular(16),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
    return selectable ? SelectionArea(child: content) : content;
  }

  Widget _element(RichElement e, int number) {
    switch (e.type) {
      case 'hr':
        return _divider(e);
      case 'tbl':
        return _table(e);
      case 'co':
        return _callout(e);
      default:
        return _paragraph(e, number);
    }
  }

  Widget _paragraph(RichElement e, int number) {
    final base = RichStyle.paragraph(e);
    Widget text = e.text.isEmpty
        ? SizedBox(height: (base.fontSize ?? 16) * 1.5)
        : Text.rich(
            TextSpan(style: base, children: RichStyle.spans(e.text, e.spans, base)),
            textAlign: RichStyle.align(e.align),
          );
    if (e.list != 'none') {
      text = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(e.list == 'bullet' ? '\u2022' : '$number.', style: base),
          ),
          Expanded(child: text),
        ],
      );
    }
    Widget w = Padding(
      padding: EdgeInsets.only(left: e.indent * 28.0),
      child: text,
    );
    if (e.bg != null) {
      w = Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Color(e.bg!),
          borderRadius: BorderRadius.circular(10),
        ),
        child: w,
      );
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: w);
  }

  Widget _divider(RichElement e) {
    Widget line;
    switch (e.hr) {
      case 'thick':
        line = Container(
          height: 4,
          decoration: BoxDecoration(
            color: CoursesColors.green600,
            borderRadius: BorderRadius.circular(2),
          ),
        );
        break;
      case 'dots':
        line = const Center(
          child: Text(
            '\u2022   \u2022   \u2022',
            style: TextStyle(
              color: CoursesColors.green500,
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
        line = const Divider(height: 1, thickness: 1, color: CoursesColors.line);
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: line);
  }

  Widget _table(RichElement e) {
    if (e.cells.isEmpty || e.cells.first.isEmpty) return const SizedBox.shrink();
    final cols = e.cells.first.length;
    final headColor = Color(e.headerColor ?? 0xFF1B6B45);
    final headText =
        headColor.computeLuminance() > 0.6 ? CoursesColors.ink : Colors.white;
    return LayoutBuilder(
      builder: (context, box) {
        final colW = math.max(120.0, box.maxWidth / cols);
        final rows = <TableRow>[];
        for (var r = 0; r < e.cells.length; r++) {
          final isHeader = e.header && r == 0;
          final body = r - (e.header ? 1 : 0);
          final Color bg = isHeader
              ? headColor
              : (e.striped && body.isOdd
                  ? CoursesColors.green50
                  : CoursesColors.white);
          rows.add(
            TableRow(
              decoration: BoxDecoration(color: bg),
              children: [
                for (var c = 0; c < cols; c++)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      c < e.cells[r].length ? e.cells[r][c] : '',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: isHeader ? FontWeight.w800 : FontWeight.w400,
                        color: isHeader ? headText : CoursesColors.gray700,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                columnWidths: {
                  for (var c = 0; c < cols; c++) c: FixedColumnWidth(colW),
                },
                border: TableBorder.all(color: CoursesColors.line),
                children: rows,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _callout(RichElement e) {
    final look = calloutLook(e.callout);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: look.bar),
              Expanded(
                child: Container(
                  color: look.bg,
                  padding: const EdgeInsets.all(14),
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
                        Text(
                          e.text,
                          style: const TextStyle(
                            color: CoursesColors.gray700,
                            fontSize: 15,
                            height: 1.5,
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
