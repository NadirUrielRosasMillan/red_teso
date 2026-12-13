import '../models/local_course.dart';
import 'demo_lesson_content.dart';
import 'local_course_store.dart';

/// CURSOS DE PRUEBA de ConectaTEC Aprende.
///
/// Sirven para ver el catalogo lleno con cursos de todas las carreras.
/// Se crean desde el panel del profesor (menu "Cursos de prueba") y se
/// guardan en Firestore como cualquier curso del profesor que los cargo.
/// Todos llevan el prefijo [kDemoPrefix] en su id, asi que "Quitar cursos de
/// prueba" los borra sin tocar los cursos reales.
///
/// Para eliminar esta funcion por completo: borrar este archivo y el menu
/// "Cursos de prueba" en teacher_courses_page.dart.
const String kDemoPrefix = 'demo_';

bool isDemoCourse(LocalCourse c) => c.id.startsWith(kDemoPrefix);

class _Seed {
  const _Seed(
    this.key,
    this.title,
    this.category,
    this.career,
    this.summary,
    this.level,
    this.duration,
    this.price, {
    this.live = false,
    this.modules = const [],
    this.rating = 0,
    this.reviews = 0,
  });

  final String key;
  final String title;
  final String category;
  final String career;
  final String summary;
  final String level;
  final String duration;
  final double price;
  final bool live;
  final List<List<String>> modules;
  final double rating;
  final int reviews;
}

const String _all = 'Todas las carreras';
const String _sis = 'Ingenieria en Sistemas Computacionales';
const String _tic =
    'Ingenieria en Tecnologias de la Informacion y Comunicaciones';
const String _ind = 'Ingenieria Industrial';
const String _adm = 'Ingenieria en Administracion';
const String _con = 'Contador Publico';
const String _gas = 'Licenciatura en Gastronomia';
const String _amb = 'Ingenieria Ambiental';
const String _aut = 'Ingenieria en Sistemas Automotrices';
const String _ene = 'Ingenieria en Energias Renovables';

const List<_Seed> _seeds = [
  _Seed(
      'flutter',
      'Apps moviles con Flutter desde cero',
      'Programacion y Desarrollo de Software',
      _sis,
      'Construye y publica tu primera app para Android e iOS.',
      kLevelBasic,
      '24 horas',
      0,
      rating: 4.8,
      reviews: 52,
      modules: [
        ['Fundamentos de Dart', 'Variables y tipos', 'Funciones y clases'],
        ['Widgets y layouts', 'Row, Column y Stack', 'Listas y grids'],
        ['Publicacion', 'Firmar la app', 'Subir a la tienda'],
      ]),
  _Seed(
      'python-ia',
      'Python e inteligencia artificial aplicada',
      'Ciencia de Datos e Inteligencia Artificial',
      '$_sis|$_tic',
      'Del analisis de datos con pandas a tu primer modelo de IA.',
      'Intermedio',
      '30 horas',
      450,
      rating: 4.7,
      reviews: 38,
      modules: [
        ['Datos con pandas', 'Limpieza de datos', 'Graficas'],
        ['Machine learning', 'Regresion', 'Clasificacion'],
      ]),
  _Seed(
      'redes',
      'Redes Cisco CCNA: primeros pasos',
      'Redes y Telecomunicaciones',
      _tic,
      'Configura switches, routers y VLANs en laboratorios guiados.',
      'Intermedio',
      '40 horas',
      900,
      live: true,
      rating: 4.6,
      reviews: 21,
      modules: [
        ['Modelo OSI', 'Capas y protocolos'],
        ['Switching', 'VLANs', 'Spanning Tree'],
      ]),
  _Seed(
      'ciber',
      'Ciberseguridad para todos',
      'Ciberseguridad',
      _all,
      'Protege tus cuentas, tu equipo y la informacion de tu empresa.',
      kLevelBasic,
      '8 horas',
      0,
      rating: 4.9,
      reviews: 77,
      modules: [
        ['Amenazas comunes', 'Phishing', 'Contrasenas seguras'],
      ]),
  _Seed(
      'cocina-mex',
      'Cocina mexicana contemporanea',
      'Gastronomia y Cocina',
      _gas,
      'Tecnicas de vanguardia sobre recetas tradicionales mexicanas.',
      'Intermedio',
      '20 horas',
      650,
      live: true,
      rating: 4.9,
      reviews: 64,
      modules: [
        ['Moles y salsas', 'Mole poblano', 'Salsas madre'],
        ['Emplatado', 'Composicion del plato', 'Fotografia de platillos'],
      ]),
  _Seed(
      'reposteria',
      'Reposteria y panaderia profesional',
      'Gastronomia y Cocina',
      _gas,
      'Masas, cremas y decoracion para vender tus propios postres.',
      kLevelBasic,
      '16 horas',
      500,
      rating: 4.8,
      reviews: 45,
      modules: [
        ['Masas basicas', 'Masa quebrada', 'Masa hojaldre'],
        ['Decoracion', 'Fondant', 'Manga pastelera'],
      ]),
  _Seed(
      'higiene-alimentos',
      'Manejo higienico de alimentos (Distintivo H)',
      'Gastronomia y Cocina',
      '$_gas|$_amb',
      'Normas y buenas practicas para cocinas profesionales.',
      kLevelBasic,
      '6 horas',
      0,
      rating: 4.5,
      reviews: 30,
      modules: [
        ['NOM-251', 'Contaminacion cruzada', 'Temperaturas seguras'],
      ]),
  _Seed(
      'lean',
      'Lean Manufacturing y mejora continua',
      'Manufactura y Calidad',
      _ind,
      'Elimina desperdicios con 5S, Kaizen y Value Stream Mapping.',
      'Intermedio',
      '18 horas',
      700,
      rating: 4.7,
      reviews: 26,
      modules: [
        ['Pensamiento Lean', 'Los 8 desperdicios', '5S'],
        ['Herramientas', 'Kaizen', 'VSM'],
      ]),
  _Seed(
      'seguridad-ind',
      'Seguridad e higiene industrial (NOM STPS)',
      'Seguridad e Higiene',
      '$_ind|$_aut',
      'Identifica riesgos y arma el programa de seguridad de tu planta.',
      kLevelBasic,
      '12 horas',
      300,
      rating: 4.4,
      reviews: 18,
      modules: [
        ['Normatividad', 'NOM-017', 'NOM-030'],
      ]),
  _Seed(
      'emprende',
      'Emprende tu negocio en 30 dias',
      'Negocios y Emprendimiento',
      '$_adm|$_gas|$_con',
      'Valida tu idea, arma tu modelo Canvas y consigue tus primeros clientes.',
      kLevelBasic,
      '15 horas',
      0,
      live: true,
      rating: 4.6,
      reviews: 58,
      modules: [
        ['Idea', 'Problema y cliente', 'Modelo Canvas'],
        ['Ventas', 'Precio', 'Primeros clientes'],
      ]),
  _Seed(
      'liderazgo',
      'Liderazgo y trabajo en equipo',
      'Habilidades Blandas',
      _all,
      'Comunica, delega y motiva a tu equipo de trabajo.',
      kLevelBasic,
      '10 horas',
      0,
      rating: 4.7,
      reviews: 91,
      modules: [
        ['Comunicacion asertiva', 'Escucha activa', 'Retroalimentacion'],
      ]),
  _Seed(
      'fiscal',
      'Contabilidad fiscal y CFDI 4.0',
      'Contabilidad y Finanzas',
      _con,
      'Factura, declara y cumple con el SAT sin errores.',
      'Avanzado',
      '25 horas',
      850,
      rating: 4.6,
      reviews: 33,
      modules: [
        ['CFDI 4.0', 'Complementos', 'Cancelaciones'],
        ['Declaraciones', 'Personas fisicas', 'Personas morales'],
      ]),
  _Seed(
      'excel-fin',
      'Excel financiero para la toma de decisiones',
      'Contabilidad y Finanzas',
      '$_con|$_adm',
      'Modelos financieros, tablas dinamicas y tableros en Excel.',
      'Intermedio',
      '14 horas',
      350,
      rating: 4.8,
      reviews: 70,
      modules: [
        ['Funciones financieras', 'VPN y TIR', 'Amortizaciones'],
      ]),
  _Seed(
      'agua',
      'Tratamiento de aguas residuales',
      'Medio Ambiente y Sustentabilidad',
      _amb,
      'Procesos fisicos, quimicos y biologicos para tratar el agua.',
      'Avanzado',
      '22 horas',
      600,
      rating: 4.5,
      reviews: 12,
      modules: [
        ['Caracterizacion', 'Parametros de calidad'],
        ['Procesos', 'Lodos activados', 'Humedales'],
      ]),
  _Seed(
      'autos-electricos',
      'Diagnostico de vehiculos hibridos y electricos',
      'Automotriz y Mecanica',
      '$_aut|$_ene',
      'Sistemas de alto voltaje, baterias y diagnostico con escaner.',
      'Avanzado',
      '28 horas',
      1200,
      live: true,
      rating: 4.8,
      reviews: 24,
      modules: [
        ['Seguridad en alto voltaje', 'Equipo de proteccion'],
        ['Baterias', 'Celdas de litio', 'Sistema BMS'],
      ]),
  _Seed(
      'solar',
      'Instalacion de sistemas fotovoltaicos',
      'Ingenieria y Energias Renovables',
      _ene,
      'Dimensiona e instala paneles solares interconectados a la red.',
      'Intermedio',
      '20 horas',
      800,
      rating: 4.7,
      reviews: 29,
      modules: [
        ['Recurso solar', 'Irradiancia', 'Orientacion'],
        ['Instalacion', 'Inversores', 'Interconexion CFE'],
      ]),
  _Seed(
      'ingles',
      'Ingles para entrevistas de trabajo',
      'Idiomas',
      _all,
      'Prepara tu CV y responde con seguridad en entrevistas en ingles.',
      'Intermedio',
      '12 horas',
      0,
      rating: 4.6,
      reviews: 49,
      modules: [
        ['Your CV', 'Action verbs'],
        ['The interview', 'Common questions'],
      ]),
];

/// Crea en la base de datos los cursos de prueba que aun no existen.
/// Devuelve cuantos se agregaron.
int loadDemoCourses(LocalCourseStore store) {
  final existing = store.courses.map((c) => c.id).toSet();
  final now = DateTime.now().millisecondsSinceEpoch;
  var added = 0;
  for (var i = 0; i < _seeds.length; i++) {
    final s = _seeds[i];
    final id = '$kDemoPrefix${s.key}';
    if (existing.contains(id)) continue;
    var n = 0;
    final course = LocalCourse(
      id: id,
      title: s.title,
      category: s.category,
      description: '${s.summary} Curso de prueba de ConectaTEC Aprende.',
      summary: s.summary,
      career: s.career,
      level: s.level,
      modality: s.live ? 'en_linea' : 'modulos',
      duration: s.duration,
      price: s.price,
      rating: s.rating,
      ratingCount: s.reviews,
      createdAt: now - i * 60000,
      objectives: [
        'Aplicar lo aprendido en un proyecto real',
        'Obtener una constancia con validez TESOEM',
      ],
      modules: [
        for (final m in s.modules)
          CourseModule(
            id: '${id}_m${n++}',
            title: m.first,
            lessons: [
              for (final l in m.skip(1))
                CourseLesson(
                  id: '${id}_l${n++}',
                  title: l,
                  blocks: [
                    demoLessonBlock(
                      id: '${id}_b${n++}',
                      courseTitle: s.title,
                      lessonTitle: l,
                    ),
                  ],
                ),
            ],
          ),
      ],
    );
    store.addCourse(course);
    added++;
  }
  return added;
}

/// Borra todos los cursos de prueba (solo los que el usuario puede editar).
int removeDemoCourses(LocalCourseStore store) {
  final demo =
      store.courses.where((c) => isDemoCourse(c) && store.canEdit(c)).toList();
  for (final c in demo) {
    store.removeCourse(c);
  }
  return demo.length;
}
