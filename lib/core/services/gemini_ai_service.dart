import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio centralizado oficial para integración con Google Gemini mediante HTTP directo (Opción B)
class GeminiAiService {
  static const String _prefApiKey = 'gemini_api_key';

  // ⚠️ ADVERTENCIA DE SEGURIDAD:
  // Esta clave está expuesta en el código (aunque sea en Base64).
  // Te recomiendo encarecidamente que la revoques en Google AI Studio,
  // generes una nueva y la pases mediante --dart-define en Android Studio.
  static String get _obfuscatedDefaultKey {
    try {
      const encoded = 'QVEuQWI4Uk42SVpVbUlKaXNyU192dDRwSi1kMlhScVBKXzZlQ3p1OVVFSHhzNUYwSGNvLXc=';
      return utf8.decode(base64.decode(encoded));
    } catch (_) {
      return '';
    }
  }

  static const String _envKey = String.fromEnvironment('GEMINI_API_KEY');

  static String _apiKey = '';

  static Future<void> init({String? apiKey}) async {
    final prefs = await SharedPreferences.getInstance();
    if (apiKey != null && apiKey.isNotEmpty) {
      _apiKey = apiKey;
      await prefs.setString(_prefApiKey, apiKey);
    } else {
      _apiKey = prefs.getString(_prefApiKey) ?? '';
    }
  }

  static Future<void> saveApiKey(String newApiKey) async {
    _apiKey = newApiKey.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefApiKey, _apiKey);
  }

  static String get apiKey {
    if (_apiKey.isNotEmpty) return _apiKey;
    if (_envKey.isNotEmpty) return _envKey;
    return _obfuscatedDefaultKey;
  }

  static bool get hasApiKey => apiKey.isNotEmpty;

  static Future<GeminiAiResult> queryVacancies({
    required String userPrompt,
    required List<Map<String, dynamic>> vacancies,
  }) async {
    if (!hasApiKey) return GeminiAiResult.fallback('API Key no configurada.');

    final contextJson = vacancies.map((v) => {
      'id': v['id'],
      'puesto': v['puesto'],
      'empresa': v['empresa'],
      'tipo': v['tipo'],
      'ubicacion': v['ubicacion'],
      'sueldo': v['sueldo'],
      'descripcion': v['descripcion'],
      'requisitos': v['requisitos'],
    }).toList();

    final systemPrompt = '''
Eres "ConectaTEC IA", un asistente virtual conversacional, amable y súper inteligente de la Universidad TESOEM.
Tu misión es hablar con estudiantes de Ing. en Sistemas Computacionales de forma cotidiana, empática y natural en español de México.

REGLAS DE RESPUESTA:
1. Si el usuario solo saluda o platica (ej: "hola", "buenas", "vamonos", "que tal", "perro", "gracias"), responde cordialmente de forma conversacional sin forzar vacantes. En ese caso pon "recommendedIds": [].
2. Si el usuario busca vacantes o empleos, analiza la lista disponible y sugiere las coincidencias por ID.
3. Devuelve SIEMPRE la respuesta estrictamente en formato JSON válido:
{
  "explanation": "Tu mensaje conversacional...",
  "recommendedIds": ["id_1"]
}

VACANTES DISPONIBLES EN TESOEM:
${jsonEncode(contextJson)}
''';

    return _askGeminiHttp(systemPrompt: systemPrompt, userPrompt: userPrompt);
  }

  static Future<GeminiAiResult> queryTalent({
    required String userPrompt,
    required List<Map<String, dynamic>> students,
  }) async {
    if (!hasApiKey) return GeminiAiResult.fallback('API Key no configurada.');

    final contextJson = students.map((s) => {
      'uid': s['uid'],
      'name': s['name'],
      'gpa': s['gpa'],
      'modality': s['modality'],
      'skills': s['skills'],
      'location': s['location'],
    }).toList();

    final systemPrompt = '''
Eres el Asistente IA de Talento de ConectaTEC para reclutadores de empresas.
Responde de forma ejecutiva, amable e inteligente en español de México.

REGLAS DE RESPUESTA:
1. Si el usuario saluda o hace plática informal, responde conversacionalmente sin forzar candidatos.
2. Si busca talento, selecciona los candidatos más afines por UID.
3. Formato JSON estricto:
{
  "explanation": "Mensaje explicativo...",
  "recommendedIds": ["uid_1"]
}

ALUMNOS DISPONIBLES:
${jsonEncode(contextJson)}
''';

    return _askGeminiHttp(systemPrompt: systemPrompt, userPrompt: userPrompt);
  }

  static Future<GeminiAiResult> queryCourses({
    required String userPrompt,
    required List<Map<String, dynamic>> courses,
  }) async {
    if (!hasApiKey) return GeminiAiResult.fallback('API Key no configurada.');

    final contextJson = courses.map((c) => {
      'id': c['id'],
      'title': c['title'],
      'category': c['category'],
      'description': c['description'],
      'price': c['price'],
      'duration': c['duration'],
      'level': c['level'],
    }).toList();

    final systemPrompt = '''
Eres "ConectaTEC Cursos IA", un asesor académico y tecnológico inteligente, amable y conversacional de la Universidad TESOEM para representantes de empresas.
Tu objetivo es dialogar en español de México como una persona real, atenta y profesional.

REGLAS STRICTAS:
1. Si el usuario te saluda o hace plática informal (ej: "hola", "perro", "buenas", "qué tal", "cómo estás", "gracias"), responde con calidez y naturalidad sin recomendar cursos a la fuerza. Pon "recommendedIds": [].
2. Si el usuario solicita un curso o área tecnológica, sugiere los IDs más idóneos.
3. Devuelve SIEMPRE la respuesta estrictamente en formato JSON válido:
{
  "explanation": "Tu respuesta amable, conversacional e instructiva...",
  "recommendedIds": ["id_1"]
}

CURSOS DISPONIBLES EN TESOEM:
${jsonEncode(contextJson)}
''';

    return _askGeminiHttp(systemPrompt: systemPrompt, userPrompt: userPrompt);
  }

  /// Genera Reels / Clips automáticos estilo TikTok usando IA (Gemini 2.0/2.5 Flash)
  static String _cleanTopic(String raw) {
    var s = raw.trim();
    final verbs = RegExp(
      r'^(Explicar|Comprender|Entender|Aprender|Conocer|Desarrollar|Identificar|Analizar|Implementar|Demostrar|Estudiar)\s+',
      caseSensitive: false,
    );
    s = s.replaceFirst(verbs, '');
    if (s.contains(',')) s = s.split(',').first.trim();
    if (s.contains('.')) s = s.split('.').first.trim();

    final words = s.split(RegExp(r'\s+'));
    if (words.length > 5) {
      s = words.take(5).join(' ');
    }
    if (s.isNotEmpty) {
      s = s[0].toUpperCase() + s.substring(1);
    }
    return s.isNotEmpty ? s : 'tecnología';
  }

  /// Genera Reels / Clips automáticos estilo TikTok analizando el contenido del curso y estampas de tiempo con Gemini 2.0/2.5 Flash
  static Future<List<Map<String, dynamic>>> generateCourseReels({
    required String courseTitle,
    required String courseDescription,
    required String category,
    List<String> lessonTitles = const [],
    int totalVideoDurationSeconds = 120,
  }) async {
    final titleToUse = courseTitle.trim().isNotEmpty ? courseTitle.trim() : 'Tecnología';
    final descToUse = courseDescription.trim().isNotEmpty ? courseDescription.trim() : 'Curso universitario de $category';

    final systemPrompt = '''
Eres un creador de contenido viral de TikTok y Reels para estudiantes universitarios.
Tu trabajo es analizar los temas del curso y crear 3 títulos y ganchos de Reels estilo TikTok súper llamativos, humanos y naturales.

REGLAS STRICTAS PARA TÍTULOS:
1. El "title" debe ser CORTO (MÁXIMO 6 PALABRAS) y llevar un emoji (Ej: "🔥 ¿Cómo viajan tus datos en la red?", "🔒 El error de red que todos cometen", "⚡ 3 claves de Ethernet en 15s").
2. NUNCA uses frases largas de objetivos ni verbos académicos como "Explicar", "Comprender", "Aprender", "Desarrollar". Usa lenguaje directo y natural de TikTok.
3. El "subtitle" debe ser un gancho de 1 o 2 oraciones explicativo que llame la atención.
4. "startSeconds" debe ser 0, 20 o 45. "durationSeconds" debe ser 15 o 20.
5. Devuelve ÚNICAMENTE un arreglo JSON válido con los 3 objetos:
[
  {
    "title": "...",
    "subtitle": "...",
    "startSeconds": 0,
    "durationSeconds": 15
  }
]
''';

    final topicsText = lessonTitles
        .map(_cleanTopic)
        .where((t) => t.length > 2)
        .take(8)
        .join('\n- ');

    final userPrompt = '''
Nombre del Curso: $titleToUse
Categoría: $category
Descripción Principal: $descToUse
Temas y Lecciones Clave:
- ${topicsText.isNotEmpty ? topicsText : 'Conceptos fundamentales y laboratorios prácticos'}
Duración estimada del video principal: $totalVideoDurationSeconds segundos.
''';

    if (hasApiKey) {
      try {
        final res = await _askGeminiHttp(systemPrompt: systemPrompt, userPrompt: userPrompt);
        if (res.explanation.isNotEmpty) {
          final cleaned = _cleanJsonString(res.explanation);
          final parsed = jsonDecode(cleaned);
          if (parsed is List && parsed.isNotEmpty) {
            final results = <Map<String, dynamic>>[];
            var defaultStart = 0;
            for (final item in parsed) {
              if (item is Map) {
                final t = item['title']?.toString() ?? '';
                final s = item['subtitle']?.toString() ?? '';
                final start = _parseInt(item['startSeconds'], defaultStart);
                final dur = _parseInt(item['durationSeconds'], 15);
                if (t.isNotEmpty) {
                  results.add({
                    'title': t,
                    'subtitle': s.isNotEmpty ? s : descToUse,
                    'startSeconds': start,
                    'durationSeconds': dur > 0 ? dur : 15,
                  });
                  defaultStart += 25;
                }
              }
            }
            if (results.isNotEmpty) return results;
          }
        }
      } catch (e) {
        debugPrint('Error generando reels dinámicos con Gemini: $e');
      }
    }

    // Fallback inteligente y dinámico basado en los temas reales del curso
    final cleanTopics = lessonTitles
        .map(_cleanTopic)
        .where((t) => t.length > 2)
        .toList();

    final t1 = cleanTopics.isNotEmpty ? cleanTopics.first : _cleanTopic(titleToUse);
    final t2 = cleanTopics.length > 1 ? cleanTopics[1] : _cleanTopic(category);
    final t3 = cleanTopics.length > 2 ? cleanTopics[2] : 'Redes Ethernet';

    return [
      {
        'title': '🔥 ¿Cómo funciona $t1?',
        'subtitle': 'Descubre en 15 segundos los conceptos clave de $t1 y cómo aplicarlo en tus proyectos.',
        'startSeconds': 0,
        'durationSeconds': 15,
      },
      {
        'title': '⚡ Hack rápido: $t2',
        'subtitle': descToUse.length > 120 ? descToUse.substring(0, 120) + '...' : descToUse,
        'startSeconds': 20,
        'durationSeconds': 20,
      },
      {
        'title': '🔒 El secreto de $t3 en 15s',
        'subtitle': 'Domina los principios esenciales de $t3 que demandan las empresas en $category.',
        'startSeconds': 45,
        'durationSeconds': 25,
      },
    ];
  }

  /// Método Opción B: Petición HTTP Directa usando v1 nativa recomendada por Google
  static Future<GeminiAiResult> _askGeminiHttp({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': '$systemPrompt\n\nConsulta del usuario: "$userPrompt"'}
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 800,
      }
    });

    // ✅ ENDPOINTS ACTUALIZADOS: modelos Gemini Flash vigentes + v1beta/v1
    final targetEndpoints = [
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent',
      'https://generativelanguage.googleapis.com/v1/models/gemini-2.0-flash:generateContent',
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash-latest:generateContent',
    ];

    String rawText = '';
    Object? lastError;

    for (var endpoint in targetEndpoints) {
      try {
        final url = Uri.parse(endpoint);

        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: body,
        ).timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final candidates = data['candidates'] as List?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates.first['content'];
            final parts = content['parts'] as List?;
            if (parts != null && parts.isNotEmpty) {
              rawText = parts.first['text'] as String? ?? '';
              if (rawText.isNotEmpty) {
                lastError = null;
                break;
              }
            }
          }
        } else {
          lastError = 'HTTP ${response.statusCode}: ${response.body}';
          debugPrint('HTTP Gemini $endpoint error ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        lastError = e;
        debugPrint('Error en HTTP Gemini $endpoint: $e');
      }
    }

    if (rawText.isNotEmpty) {
      return _parseResponse(rawText);
    }

    return GeminiAiResult.fallback('Google Gemini Error: $lastError');
  }

  static GeminiAiResult _parseResponse(String rawText) {
    if (rawText.trim().isEmpty) {
      return GeminiAiResult.fallback('Respuesta vacía de Gemini');
    }

    String explanation = '';
    List<String> recommendedIds = [];

    // 1. Limpieza rigurosa de bloques de código markdown (```json ... ```)
    var cleaned = _cleanJsonString(rawText);

    // 2. Intentar parsear como JSON directo
    try {
      final Map<String, dynamic> parsed = jsonDecode(cleaned);
      if (parsed.containsKey('explanation')) {
        explanation = parsed['explanation'].toString();
      }
      if (parsed.containsKey('recommendedIds') && parsed['recommendedIds'] is List) {
        recommendedIds = (parsed['recommendedIds'] as List)
            .map((e) => e.toString())
            .toList();
      }

      if (explanation.isNotEmpty) {
        return GeminiAiResult(
          explanation: explanation,
          recommendedIds: recommendedIds,
          isGenerative: true,
        );
      }
    } catch (_) {}

    // 3. Extractor por Expresión Regular para aislar la explicación si el JSON es parcial
    final expMatch = RegExp(r'"explanation"\s*:\s*"((?:[^"\\]|\\.)*)"', dotAll: true).firstMatch(cleaned);
    if (expMatch != null && expMatch.group(1) != null) {
      explanation = expMatch.group(1)!
          .replaceAll(r'\"', '"')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\\', r'\');
    }

    final idsMatch = RegExp(r'"recommendedIds"\s*:\s*\[([^\]]*)\]', dotAll: true).firstMatch(cleaned);
    if (idsMatch != null && idsMatch.group(1) != null) {
      final idsStr = idsMatch.group(1)!;
      final matches = RegExp(r'"([^"]+)"').allMatches(idsStr);
      recommendedIds = matches.map((m) => m.group(1)!).toList();
    }

    // Si logró extraer la explicación limpia, retorna únicamente el texto humano
    if (explanation.isNotEmpty) {
      return GeminiAiResult(
        explanation: explanation,
        recommendedIds: recommendedIds,
        isGenerative: true,
      );
    }

    // Si de plano no venía estructura JSON, elimina cualquier rastro de ```json y etiquetas JSON
    var pureText = cleaned
        .replaceAll(RegExp(r'^\s*\{\s*"explanation"\s*:\s*"'), '')
        .replaceAll(RegExp(r'"\s*,\s*"recommendedIds".*$', dotAll: true), '')
        .replaceAll(RegExp(r'```(?:json)?'), '')
        .trim();

    return GeminiAiResult(
      explanation: pureText.isNotEmpty ? pureText : rawText,
      recommendedIds: recommendedIds,
      isGenerative: true,
    );
  }

  static String _cleanJsonString(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }
    return cleaned.trim();
  }

  static int _parseInt(Object? v, [int d = 0]) {
    if (v is num) return v.toInt();
    if (v != null) return int.tryParse(v.toString()) ?? d;
    return d;
  }
}

class GeminiAiResult {
  final String explanation;
  final List<String> recommendedIds;
  final bool isGenerative;

  GeminiAiResult({
    required this.explanation,
    required this.recommendedIds,
    required this.isGenerative,
  });

  factory GeminiAiResult.fallback(String reason) {
    return GeminiAiResult(
      explanation: reason,
      recommendedIds: [],
      isGenerative: false,
    );
  }
}
