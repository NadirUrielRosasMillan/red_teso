import '../models/local_course.dart';
import '../models/rich_doc.dart';

/// Contenido de ejemplo para las lecciones de los cursos de prueba. Muestra
/// lo que el editor permite: portada, titulos, ilustracion con texto al
/// lado, tabla con formato, listas y cuadros destacados.
ContentBlock demoLessonBlock({
  required String id,
  required String courseTitle,
  required String lessonTitle,
  String icon = 'escuela',
}) {
  RichElement p(String text, {int heading = 0, String list = 'none'}) =>
      RichElement(
        id: newElementId(),
        type: 'p',
        text: text,
        heading: heading,
        list: list,
      );

  final table = RichElement.table(rows: 4, cols: 3)
    ..cells = [
      ['Concepto', 'Para que sirve', 'Ejemplo'],
      ['Teoria', 'Entender el por que', 'Lectura guiada'],
      ['Practica', 'Aplicar lo aprendido', 'Laboratorio'],
      ['Evaluacion', 'Medir tu avance', 'Cuestionario'],
    ]
    ..colWidths = [120, 200, 160]
    ..tableAlign = 'left'
    ..vAlign = 'middle'
    ..firstColBold = true;

  final intro = 'Bienvenido a "$lessonTitle". En esta leccion conoceras las '
      'ideas principales del tema con ejemplos cercanos a tu carrera. Lee con '
      'calma, revisa la tabla y al final repasa los puntos clave.';

  final doc = RichDoc(
    els: [
      p('Lo que vas a aprender', heading: 1),
      RichElement.image(url: 'ico:$icon', layout: 'left')
        ..title = 'Una mirada general'
        ..text = intro
        ..mediaWidth = 0.38,
      p('Objetivos', heading: 2),
      p('Reconocer los conceptos basicos del tema', list: 'check'),
      p('Relacionarlos con situaciones reales', list: 'check'),
      p('Aplicarlos en una practica guiada', list: 'check'),
      p('Como se organiza la leccion', heading: 2),
      table,
      RichElement.calloutBox('tip')
        ..text = 'Toma notas en "Mis apuntes" al final de la pagina: '
            'solo tu puedes verlas.',
      p('La practica constante es la mejor forma de aprender.', heading: 7),
      RichElement.banner(
        title: 'Listo para continuar',
        subtitle: 'Sigue con la siguiente leccion de $courseTitle.',
      )..bannerStyle = 'soft',
    ],
  );
  return ContentBlock(id: id, kind: ContentKind.rich, data: doc.toMap());
}
