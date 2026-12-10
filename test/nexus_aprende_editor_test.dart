import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:red_teso/features/courses_local/data/demo_lesson_content.dart';
import 'package:red_teso/features/courses_local/data/local_course_store.dart';
import 'package:red_teso/features/courses_local/models/local_course.dart';
import 'package:red_teso/features/courses_local/models/rich_doc.dart';
import 'package:red_teso/features/courses_local/presentation/local_courses_pages.dart';
import 'package:red_teso/features/courses_local/presentation/pages/rich_doc_editor_page.dart';

/// Pruebas del guardado de cursos, del editor tipo Word y de la vista del
/// alumno de Nexus Aprende.
LocalCourse _course() => LocalCourse(
      id: 'demo_t',
      title: 'Hacker etico',
      category: 'Seguridad',
      description: 'Curso de prueba',
      modules: [
        CourseModule(id: 'm0', title: 'Introduccion', lessons: [
          CourseLesson(id: 'l0', title: 'Primera leccion', blocks: [
            demoLessonBlock(
              id: 'b0',
              courseTitle: 'Hacker etico',
              lessonTitle: 'Primera leccion',
            ),
          ]),
          CourseLesson(id: 'l1', title: 'Segunda leccion'),
        ]),
      ],
    );

void main() {
  group('guardado', () {
    test('el eco de Firestore con otro orden de claves no es un cambio', () {
      final a = {'v': 1, 'els': [{'id': 'x', 't': 'p', 'sz': 16.0}]};
      final b = {'els': [{'sz': 16, 't': 'p', 'id': 'x'}], 'v': 1};
      expect(
        LocalCourseStore.canonicalJson(a),
        LocalCourseStore.canonicalJson(b),
      );
    });

    test('updateFrom conserva los mismos modulos, lecciones y bloques', () {
      final local = _course();
      final module = local.modules.first;
      final lesson = module.lessons.first;
      final block = lesson.blocks.first;

      final remote = LocalCourse.fromMap(local.toMap(), local.id);
      remote.modules.first.title = 'Cambio remoto';
      local.updateFrom(remote);

      expect(identical(local.modules.first, module), isTrue);
      expect(identical(local.modules.first.lessons.first, lesson), isTrue);
      expect(identical(lesson.blocks.first, block), isTrue);
      expect(module.title, 'Cambio remoto');

      // Lo que escribe un editor abierto sigue llegando al curso.
      block.data = {'v': 1, 'els': []};
      expect(local.modules.first.lessons.first.blocks.first.data['els'], isEmpty);
    });
  });

  test('el documento guarda y recupera tablas, imagenes y portadas', () {
    final t = RichElement.table(rows: 2, cols: 3)
      ..colWidths = [100, 220, 80]
      ..tableFont = 18
      ..cellPad = 20
      ..fit = false;
    t.cellStyleFor(1, 2)
      ..bg = 0xFFFFCDD2
      ..bold = true;
    t.insertRow(0);
    final doc = RichDoc(els: [
      RichElement.paragraph(heading: 5, text: 'Titulo')..lineHeight = 2.0,
      t,
      RichElement.image(url: 'ico:red')..title = 'Redes',
      RichElement.banner(title: 'Portada')..bannerStyle = 'dark',
    ]);
    final back = RichDoc.fromMap(doc.toMap());
    expect(back.els[0].heading, 5);
    expect(back.els[0].lineHeight, 2.0);
    expect(back.els[1].cells.length, 3);
    expect(back.els[1].colWidths, [100, 220, 80]);
    expect(back.els[1].tableFont, 18);
    expect(back.els[1].fit, isFalse);
    // La fila insertada arriba mueve el formato de la celda.
    expect(back.els[1].cellStyle(2, 2)?.bold, isTrue);
    expect(back.els[2].url, 'ico:red');
    expect(back.els[3].bannerStyle, 'dark');
    expect(back.hasContent, isTrue);
  });

  const sizes = {
    'telefono': Size(360, 780),
    'tableta': Size(820, 1180),
    'escritorio': Size(1440, 900),
  };

  for (final entry in sizes.entries) {
    testWidgets('editor de contenido en ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final block = _course().modules.first.lessons.first.blocks.first;
      var changes = 0;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RichDocEditorPage(
                      block: block,
                      onChanged: () => changes++,
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Editor de contenido'), findsOneWidget);

      // Escribe en el primer titulo y cierra con Listo: se guarda a la primera.
      await tester.enterText(find.byType(TextField).first, 'Nuevo titulo');
      await tester.pump();
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(changes, greaterThan(0));
      final saved = RichDoc.fromMap(block.data);
      expect(saved.els.first.text, 'Nuevo titulo');
      expect(tester.takeException(), isNull);
    });

    testWidgets('aula del alumno en ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final course = _course();
      LocalCourseStore.instance.courses
        ..clear()
        ..add(course);
      await tester.pumpWidget(
        MaterialApp(home: CourseClassroomPage(course: course)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Primera leccion').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Lo que vas a aprender'), findsOneWidget);
    });
  }
}
