/// Carreras del TESOEM con su nombre corto, imagen ilustrativa y las
/// categorias de curso que les son mas afines.
///
/// Los nombres completos coinciden con kCourseCareers del editor, que es lo
/// que se guarda en Firestore (campo career, separado por |).
class TesoemCareer {
  const TesoemCareer({
    required this.name,
    required this.short,
    required this.asset,
    required this.categories,
  });

  final String name;
  final String short;
  final String asset;
  final List<String> categories;
}

const String _img = 'assets/images/branding/aprende_carrera_';

const String kAprendeLogoTesoem =
    'assets/images/branding/aprende_logo_tesoem.png';
const String kAprendeLogoTecnm =
    'assets/images/branding/aprende_logo_tecnm.png';

const List<TesoemCareer> kTesoemCareers = [
  TesoemCareer(
    name: 'Ingenieria en Sistemas Computacionales',
    short: 'Sistemas',
    asset: '${_img}sistemas.webp',
    categories: [
      'Programacion y Desarrollo de Software',
      'Ciencia de Datos e Inteligencia Artificial',
      'Ciberseguridad',
    ],
  ),
  TesoemCareer(
    name: 'Ingenieria en Tecnologias de la Informacion y Comunicaciones',
    short: 'TICs',
    asset: '${_img}tics.webp',
    categories: ['Redes y Telecomunicaciones', 'Ciberseguridad'],
  ),
  TesoemCareer(
    name: 'Ingenieria Industrial',
    short: 'Industrial',
    asset: '${_img}industrial.webp',
    categories: ['Manufactura y Calidad', 'Seguridad e Higiene'],
  ),
  TesoemCareer(
    name: 'Ingenieria en Administracion',
    short: 'Administracion',
    asset: '${_img}administracion.webp',
    categories: ['Negocios y Emprendimiento', 'Habilidades Blandas'],
  ),
  TesoemCareer(
    name: 'Contador Publico',
    short: 'Contaduria',
    asset: '${_img}contaduria.webp',
    categories: ['Contabilidad y Finanzas'],
  ),
  TesoemCareer(
    name: 'Licenciatura en Gastronomia',
    short: 'Gastronomia',
    asset: '${_img}gastronomia.webp',
    categories: ['Gastronomia y Cocina'],
  ),
  TesoemCareer(
    name: 'Ingenieria Ambiental',
    short: 'Ambiental',
    asset: '${_img}ambiental.webp',
    categories: ['Medio Ambiente y Sustentabilidad'],
  ),
  TesoemCareer(
    name: 'Ingenieria en Sistemas Automotrices',
    short: 'Automotriz',
    asset: '${_img}automotriz.webp',
    categories: ['Automotriz y Mecanica'],
  ),
  TesoemCareer(
    name: 'Ingenieria en Energias Renovables',
    short: 'Energias',
    asset: '${_img}energias.webp',
    categories: ['Ingenieria y Energias Renovables'],
  ),
];

TesoemCareer? careerByName(String name) {
  for (final c in kTesoemCareers) {
    if (c.name == name) return c;
  }
  return null;
}

TesoemCareer? careerByShort(String short) {
  for (final c in kTesoemCareers) {
    if (c.short == short) return c;
  }
  return null;
}
