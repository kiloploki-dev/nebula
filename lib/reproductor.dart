import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'modelo.dart';

/// Un único reproductor para toda la app. El audio sigue con el móvil bloqueado.
class Reproductor extends ChangeNotifier {
  final audio = AudioPlayer();
  List<Pista> cola = [];
  Pista? actual;
  String aviso = '';

  /// Color sacado de la carátula: tiñe toda la app.
  Color tono = const Color(0xFF7C5CFF);

  Reproductor() {
    audio.currentIndexStream.listen((i) {
      if (i == null || i >= cola.length || cola[i].id == actual?.id) return;
      _marcar(cola[i]);
    });
    audio.playerStateStream.listen((_) => notifyListeners());
    audio.errorStream.listen((_) {
      aviso = 'No se pudo reproducir esta canción';
      notifyListeners();
    });
  }

  bool get sonando => audio.playing && audio.processingState != ProcessingState.completed;

  Future<void> _marcar(Pista p) async {
    actual = p;
    biblioteca.escuchada(p);
    notifyListeners();
    if (p.caratula.isEmpty) return;
    try {
      final c = await ColorScheme.fromImageProvider(
          provider: NetworkImage(p.caratula), brightness: Brightness.dark);
      if (actual?.id != p.id) return;
      tono = c.primary;
      notifyListeners();
    } catch (_) {
      // Sin color de carátula se queda el anterior.
    }
  }

  String _url(Pista p) => p.url.isNotEmpty ? p.url : p.muestra;

  /// Pone [lista] como cola y empieza en [p].
  Future<void> tocar(List<Pista> lista, Pista p) async {
    final sonables = [for (final x in lista) if (_url(x).isNotEmpty) x];
    final i = sonables.indexWhere((x) => x.id == p.id);
    if (i < 0) {
      aviso = 'Esta canción no tiene audio disponible';
      notifyListeners();
      return;
    }
    cola = sonables;
    aviso = p.deCatalogo ? 'Muestra de 30 s · la canción entera, en YouTube' : '';
    actual = null;
    unawaited(_marcar(p));
    try {
      await audio.setAudioSources(
        [
          for (final x in cola)
            AudioSource.uri(
              Uri.parse(_url(x)),
              tag: MediaItem(
                id: x.id,
                title: x.titulo,
                artist: x.artista,
                artUri: x.caratula.isEmpty ? null : Uri.parse(x.caratula),
              ),
            ),
        ],
        initialIndex: i,
      );
      unawaited(audio.play());
    } catch (_) {
      aviso = 'No se pudo reproducir esta canción';
      notifyListeners();
    }
  }

  void alternar() => sonando ? audio.pause() : audio.play();
  void siguiente() => audio.hasNext ? audio.seekToNext() : null;
  void anterior() => audio.hasPrevious && audio.position.inSeconds < 4 ? audio.seekToPrevious() : audio.seek(Duration.zero);

  Future<void> alternarAleatorio() async {
    await audio.setShuffleModeEnabled(!audio.shuffleModeEnabled);
    notifyListeners();
  }

  Future<void> alternarRepetir() async {
    await audio.setLoopMode(LoopMode.values[(audio.loopMode.index + 1) % 3]);
    notifyListeners();
  }

  /// Apaga la música pasado un rato (para dormir).
  Timer? _sueno;
  int minutosSueno = 0;
  void dormirEn(int minutos) {
    _sueno?.cancel();
    minutosSueno = minutos;
    if (minutos > 0) {
      _sueno = Timer(Duration(minutes: minutos), () {
        audio.pause();
        minutosSueno = 0;
        notifyListeners();
      });
    }
    notifyListeners();
  }
}

late final Reproductor reproductor;
