import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:red_teso/features/courses_local/data/local_course_store.dart';
import 'package:red_teso/features/courses_local/models/local_course.dart';
import 'package:red_teso/features/courses_local/presentation/local_courses_pages.dart';
import 'package:red_teso/features/courses_local/presentation/widgets/nexus_motion.dart';
import 'package:red_teso/features/courses_local/presentation/widgets/nexus_splash.dart';

/// Pruebas de interfaz del rediseno de Nexus Aprende: el splash, el
/// catalogo y el detalle deben dibujarse sin errores ni desbordes en
/// telefono, tableta y escritorio, y la navegacion debe seguir funcionando.
void main() {
  final store = LocalCourseStore.instance;

  setUp(() {
    store.courses
      ..clear()
      ..addAll([
        for (var i = 0; i < 5; i++)
          LocalCourse(
            id: 'c$i',
            title: 'Curso de prueba numero $i con un titulo largo',
            category: i.isEven ? 'Programacion' : 'Negocios',
            description: 'Descripcion del curso $i',
            summary: 'Resumen breve del curso $i',
            instructor: 'Docente $i',
            price: i * 150.0,
            rating: 4.5,
            ratingCount: 12,
          ),
      ]);
  });

  const sizes = {
    'telefono': Size(360, 780),
    'tableta': Size(820, 1180),
    'escritorio': Size(1440, 900),
  };

  for (final entry in sizes.entries) {
    testWidgets('catalogo con splash en ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(
        home: NexusIntroSplash(
          greeting: 'Hola, Alex',
          child: StudentCoursesPage(),
        ),
      ));
      // Recorre el splash completo y las entradas escalonadas.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Explora por carrera'), findsOneWidget);
      // Baja hasta la rejilla de cursos.
      final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      for (var i = 0; i < 12 && find.text('Ver curso').evaluate().isEmpty; i++) {
        await tester.drag(vertical.last, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CourseCatalogCard), findsWidgets);

      // Abre el detalle con la transicion y el Hero de la portada.
      await tester.ensureVisible(find.text('Ver curso').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Ver curso').first);
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(CoursePreviewPage), findsOneWidget);
    });
  }

  testWidgets('panel del profesor sin cursos muestra estado vacio',
      (tester) async {
    store.courses.clear();
    await tester.pumpWidget(const MaterialApp(home: TeacherCoursesPage()));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(NexusEmptyState), findsOneWidget);
  });

  testWidgets('el splash respeta reducir movimiento', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: NexusIntroSplash(child: Text('contenido')),
      ),
    ));
    await tester.pump();
    expect(find.text('contenido'), findsOneWidget);
    expect(find.text('APRENDE'), findsNothing);
  });
}
