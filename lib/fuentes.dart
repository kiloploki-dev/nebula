import 'dart:convert';
import 'package:http/http.dart' as http;
import 'modelo.dart';

/// Catálogos gratuitos. Solo YouTube pide una clave (la gratuita de cada persona).
Future<dynamic> _json(Uri u) async {
  final r = await http.get(u).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw Exception('El servicio respondió ${r.statusCode}');
  return jsonDecode(utf8.decode(r.bodyBytes));
}

// Audius: canciones completas que sus autores publican gratis.
Future<List<Pista>> _audius(String ruta, Map<String, String> q) async {
  final d = await _json(Uri.https('api.audius.co', '/v1/tracks/$ruta', {...q, 'app_name': 'nebula'}));
  return [
    for (final t in d['data'] as List)
      if (t['is_streamable'] != false && t['access']?['stream'] != false)
        Pista(
          id: 'au:${t['id']}',
          titulo: t['title'] ?? 'Sin título',
          artista: t['user']?['name'] ?? 'Desconocido',
          caratula: t['artwork']?['480x480'] ?? '',
          url: 'https://api.audius.co/v1/tracks/${t['id']}/stream?app_name=nebula',
        ),
  ];
}

Future<List<Pista>> tendencias([String genero = '']) =>
    _audius('trending', {'time': 'month', 'limit': '60', if (genero.isNotEmpty) 'genre': genero});

Future<List<Pista>> buscarLibres(String q) => _audius('search', {'query': q, 'limit': '60'});

// iTunes: qué canciones existen, con carátula y 30 segundos de muestra.
Future<List<Pista>> buscarCanciones(String q) async {
  final d = await _json(Uri.https('itunes.apple.com', '/search',
      {'media': 'music', 'entity': 'song', 'limit': '60', 'country': 'ES', 'term': q}));
  return [
    for (final t in d['results'] as List)
      Pista(
        id: 'it:${t['trackId']}',
        titulo: t['trackName'] ?? '',
        artista: t['artistName'] ?? '',
        caratula: (t['artworkUrl100'] as String? ?? '').replaceAll('100x100', '600x600'),
        muestra: t['previewUrl'] ?? '',
      ),
  ];
}

Future<List<Pista>> exitos() async {
  final d = await _json(Uri.parse('https://itunes.apple.com/es/rss/topsongs/limit=30/json'));
  return [
    for (final e in (d['feed']['entry'] as List? ?? []))
      Pista(
        id: 'it:${e['id']['attributes']['im:id']}',
        titulo: e['im:name']['label'],
        artista: e['im:artist']['label'],
        caratula: (e['im:image'].last['label'] as String).replaceFirst(RegExp(r'/\d+x\d+bb'), '/600x600bb'),
        muestra: [
          for (final l in e['link'] as List)
            if (l['attributes']?['rel'] == 'enclosure') l['attributes']['href'] as String,
        ].firstOrNull ??
            '',
      ),
  ];
}

// Radio Browser: emisoras en directo de todo el mundo.
Future<List<Pista>> radios({String texto = '', String pais = ''}) async {
  final q = {
    'limit': '80',
    'order': 'clickcount',
    'reverse': 'true',
    'hidebroken': 'true',
    'is_https': 'true',
    if (texto.isNotEmpty) 'name': texto,
    if (pais.isNotEmpty) 'countrycode': pais,
  };
  Object? fallo;
  for (final host in ['de1', 'de2', 'fi1']) {
    try {
      final d = await _json(Uri.https('$host.api.radio-browser.info', '/json/stations/search', q));
      return [
        for (final s in d as List)
          if (s['hls'] != 1 && (s['url_resolved'] as String).startsWith('https:'))
            Pista(
              id: 'ra:${s['stationuuid']}',
              titulo: (s['name'] as String).trim(),
              artista: s['country'] ?? 'Radio',
              caratula: (s['favicon'] as String? ?? '').startsWith('https:') ? s['favicon'] : '',
              url: s['url_resolved'],
              directo: true,
            ),
      ];
    } catch (e) {
      fallo = e;
    }
  }
  throw fallo!;
}

/// Identificador del vídeo oficial de una canción, con el buscador oficial de YouTube.
Future<String?> videoDe(Pista p, String clave) async {
  final d = await _json(Uri.https('www.googleapis.com', '/youtube/v3/search', {
    'part': 'snippet',
    'type': 'video',
    'videoEmbeddable': 'true',
    'maxResults': '1',
    'q': '${p.artista} ${p.titulo}',
    'key': clave,
  }));
  final items = d['items'] as List;
  return items.isEmpty ? null : items.first['id']['videoId'] as String;
}
