import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Una canción o emisora. [url] vacío = hay que verla en YouTube.
class Pista {
  Pista({
    required this.id,
    required this.titulo,
    required this.artista,
    this.caratula = '',
    this.url = '',
    this.muestra = '',
    this.directo = false,
  });

  final String id, titulo, artista, caratula, url, muestra;
  final bool directo;

  /// Las del catálogo comercial no traen audio completo.
  bool get deCatalogo => url.isEmpty;

  Map<String, dynamic> aJson() => {
        'id': id,
        'titulo': titulo,
        'artista': artista,
        'caratula': caratula,
        'url': url,
        'muestra': muestra,
        'directo': directo,
      };

  factory Pista.deJson(Map<String, dynamic> j) => Pista(
        id: j['id'],
        titulo: j['titulo'],
        artista: j['artista'],
        caratula: j['caratula'] ?? '',
        url: j['url'] ?? '',
        muestra: j['muestra'] ?? '',
        directo: j['directo'] ?? false,
      );
}

/// Favoritos, listas, recientes y clave de YouTube. Todo se queda en el móvil.
class Biblioteca extends ChangeNotifier {
  late SharedPreferences _disco;
  final favoritos = <Pista>[];
  final recientes = <Pista>[];
  final listas = <String, List<Pista>>{};
  String claveYouTube = '';

  Future<void> cargar() async {
    _disco = await SharedPreferences.getInstance();
    claveYouTube = _disco.getString('clave') ?? '';
    final crudo = _disco.getString('biblioteca');
    if (crudo == null) return;
    final j = jsonDecode(crudo) as Map<String, dynamic>;
    List<Pista> leer(dynamic l) => [for (final p in l as List) Pista.deJson(p)];
    favoritos.addAll(leer(j['favoritos']));
    recientes.addAll(leer(j['recientes']));
    (j['listas'] as Map<String, dynamic>).forEach((n, l) => listas[n] = leer(l));
  }

  void _guardar() {
    List<Map<String, dynamic>> l(List<Pista> p) => [for (final x in p) x.aJson()];
    _disco.setString(
      'biblioteca',
      jsonEncode({
        'favoritos': l(favoritos),
        'recientes': l(recientes),
        'listas': {for (final e in listas.entries) e.key: l(e.value)},
      }),
    );
    notifyListeners();
  }

  bool esFavorito(Pista p) => favoritos.any((x) => x.id == p.id);

  void alternarFavorito(Pista p) {
    esFavorito(p) ? favoritos.removeWhere((x) => x.id == p.id) : favoritos.insert(0, p);
    _guardar();
  }

  void escuchada(Pista p) {
    recientes.removeWhere((x) => x.id == p.id);
    recientes.insert(0, p);
    if (recientes.length > 40) recientes.removeLast();
    _guardar();
  }

  void crearLista(String nombre) {
    listas.putIfAbsent(nombre, () => []);
    _guardar();
  }

  void anadir(String lista, Pista p) {
    final l = listas[lista]!;
    if (!l.any((x) => x.id == p.id)) l.add(p);
    _guardar();
  }

  void ponerClave(String clave) {
    claveYouTube = clave.trim();
    _disco.setString('clave', claveYouTube);
    notifyListeners();
  }
}

final biblioteca = Biblioteca();
