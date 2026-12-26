import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'escena.dart';
import 'fuentes.dart' as fuentes;
import 'modelo.dart';
import 'reproductor.dart';

const _titulo = TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -.4);

/// Espera una lista de pistas: cargando, error con reintento o contenido.
class Carga extends StatefulWidget {
  const Carga(this.pedir, {super.key, required this.pintar});
  final Future<List<Pista>> Function() pedir;
  final Widget Function(List<Pista>) pintar;
  @override
  State<Carga> createState() => _CargaState();
}

class _CargaState extends State<Carga> {
  late Future<List<Pista>> _f = widget.pedir();

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
          }
          if (s.hasError) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                const Text('No se pudo cargar. Comprueba la conexión.'),
                TextButton(onPressed: () => setState(() => _f = widget.pedir()), child: const Text('Reintentar')),
              ]),
            );
          }
          if (s.data!.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('Sin resultados.'));
          return widget.pintar(s.data!);
        },
      );
}

/// Elegir una pista: las del catálogo van a YouTube si hay clave.
Future<void> elegir(BuildContext context, List<Pista> lista, Pista p) async {
  if (!p.deCatalogo || biblioteca.claveYouTube.isEmpty) return await reproductor.tocar(lista, p);
  final nav = Navigator.of(context);
  final mensajes = ScaffoldMessenger.of(context);
  try {
    final id = await fuentes.videoDe(p, biblioteca.claveYouTube);
    if (id == null) return await reproductor.tocar(lista, p);
    await reproductor.audio.pause();
    biblioteca.escuchada(p);
    await nav.push(MaterialPageRoute(builder: (_) => PantallaVideo(p, id)));
  } catch (_) {
    mensajes.showSnackBar(const SnackBar(content: Text('YouTube no respondió: revisa tu clave. Suena la muestra.')));
    await reproductor.tocar(lista, p);
  }
}

/// Reproductor oficial de YouTube (solo con la pantalla encendida).
class PantallaVideo extends StatefulWidget {
  const PantallaVideo(this.pista, this.video, {super.key});
  final Pista pista;
  final String video;
  @override
  State<PantallaVideo> createState() => _PantallaVideoState();
}

class _PantallaVideoState extends State<PantallaVideo> {
  late final _yt = YoutubePlayerController.fromVideoId(
    videoId: widget.video,
    autoPlay: true,
    params: const YoutubePlayerParams(showFullscreenButton: true),
  );

  @override
  void dispose() {
    _yt.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.pista.titulo)),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            YoutubePlayer(controller: _yt),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('YouTube solo suena con la pantalla encendida.', style: TextStyle(color: Colors.white60)),
            ),
          ]),
        ),
      );
}

class Fila extends StatelessWidget {
  const Fila(this.lista, this.pista, {super.key});
  final List<Pista> lista;
  final Pista pista;

  @override
  Widget build(BuildContext context) {
    final es = reproductor.actual?.id == pista.id;
    return ListTile(
      leading: Caratula(pista, lado: 52),
      title: Text(pista.titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, color: es ? reproductor.tono : null)),
      subtitle: Text(pista.deCatalogo ? '${pista.artista} · catálogo' : pista.artista,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: IconButton(tooltip: 'Opciones', icon: const Icon(Icons.more_vert), onPressed: () => _opciones(context)),
      onTap: () => elegir(context, lista, pista),
    );
  }

  void _opciones(BuildContext context) => showModalBottomSheet(
        context: context,
        builder: (hoja) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            ListTile(
              leading: Icon(biblioteca.esFavorito(pista) ? Icons.favorite : Icons.favorite_border),
              title: Text(biblioteca.esFavorito(pista) ? 'Quitar de favoritos' : 'Añadir a favoritos'),
              onTap: () {
                biblioteca.alternarFavorito(pista);
                Navigator.pop(hoja);
              },
            ),
            for (final n in biblioteca.listas.keys)
              ListTile(
                leading: const Icon(Icons.playlist_add),
                title: Text('Añadir a «$n»'),
                onTap: () {
                  biblioteca.anadir(n, pista);
                  Navigator.pop(hoja);
                },
              ),
          ]),
        ),
      );
}

SliverList _filas(List<Pista> l) =>
    SliverList.builder(itemCount: l.length, itemBuilder: (_, i) => Fila(l, l[i]));

Widget _encabezado(String t) => Padding(padding: const EdgeInsets.fromLTRB(20, 24, 20, 10), child: Text(t, style: _titulo));

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  static const _generos = ['', 'Electronic', 'Hip-Hop/Rap', 'Pop', 'Latin', 'Rock', 'Lo-Fi'];
  String _genero = '';

  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
          child: Text(h < 6 || h >= 21 ? 'Buenas noches' : h < 14 ? 'Buenos días' : 'Buenas tardes',
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1)),
        ),
      ),
      SliverToBoxAdapter(child: Carga(fuentes.exitos, pintar: (l) => Carrusel(l))),
      if (biblioteca.recientes.isNotEmpty) ...[
        SliverToBoxAdapter(child: _encabezado('Vuelve a escuchar')),
        SliverToBoxAdapter(child: _Tira(biblioteca.recientes)),
      ],
      SliverToBoxAdapter(child: _encabezado('Completas y gratis')),
      SliverToBoxAdapter(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final g in _generos)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                    label: Text(g.isEmpty ? 'Todo' : g),
                    selected: _genero == g,
                    onSelected: (_) => setState(() => _genero = g)),
              ),
          ]),
        ),
      ),
      SliverToBoxAdapter(
        child: Carga(
          key: ValueKey(_genero),
          () => fuentes.tendencias(_genero),
          pintar: (l) => Column(children: [for (final p in l) Fila(l, p)]),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 170)),
    ]);
  }
}

class _Tira extends StatelessWidget {
  const _Tira(this.pistas);
  final List<Pista> pistas;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 160,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: pistas.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, i) => SizedBox(
            width: 112,
            child: InkWell(
              onTap: () => elegir(context, List.of(pistas), pistas[i]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Caratula(pistas[i], lado: 112),
                const SizedBox(height: 6),
                Text(pistas[i].titulo, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
}

class Buscar extends StatefulWidget {
  const Buscar({super.key});
  @override
  State<Buscar> createState() => _BuscarState();
}

class _BuscarState extends State<Buscar> {
  String _q = '';
  bool _libres = false;
  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Column(children: [
              TextField(
                decoration: InputDecoration(
                  hintText: '¿Qué quieres escuchar?',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                ),
                onChanged: (t) {
                  _espera?.cancel();
                  _espera = Timer(const Duration(milliseconds: 500), () => setState(() => _q = t.trim()));
                },
              ),
              const SizedBox(height: 10),
              SegmentedButton(
                segments: const [
                  ButtonSegment(value: false, label: Text('Famosas')),
                  ButtonSegment(value: true, label: Text('Completas gratis')),
                ],
                selected: {_libres},
                onSelectionChanged: (s) => setState(() => _libres = s.first),
              ),
            ]),
          ),
        ),
        if (_q.isNotEmpty)
          SliverToBoxAdapter(
            child: Carga(
              key: ValueKey('$_q$_libres'),
              () => _libres ? fuentes.buscarLibres(_q) : fuentes.buscarCanciones(_q),
              pintar: (l) => Column(children: [for (final p in l) Fila(l, p)]),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 170)),
      ]);
}

class Emisoras extends StatefulWidget {
  const Emisoras({super.key});
  @override
  State<Emisoras> createState() => _RadioState();
}

class _RadioState extends State<Emisoras> {
  static const _paises = {'ES': 'España', 'MX': 'México', 'AR': 'Argentina', 'CO': 'Colombia', 'US': 'EE. UU.', '': 'Mundo'};
  String _pais = 'ES';

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _encabezado('Radio en directo')),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              for (final e in _paises.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                      label: Text(e.value),
                      selected: _pais == e.key,
                      onSelected: (_) => setState(() => _pais = e.key)),
                ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Carga(
            key: ValueKey(_pais),
            () => fuentes.radios(pais: _pais),
            pintar: (l) => Column(children: [for (final p in l) Fila(l, p)]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 170)),
      ]);
}

class MiBiblioteca extends StatelessWidget {
  const MiBiblioteca({super.key});

  Future<String?> _pedir(BuildContext context, String titulo, String inicial) {
    final texto = TextEditingController(text: inicial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo),
        content: TextField(controller: texto, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, texto.text), child: const Text('Guardar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _encabezado('Tu biblioteca')),
        SliverToBoxAdapter(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Crear lista'),
              onTap: () async {
                final n = await _pedir(context, 'Nombre de la lista', '');
                if (n != null && n.trim().isNotEmpty) biblioteca.crearLista(n.trim());
              },
            ),
            ListTile(
              leading: const Icon(Icons.key),
              title: const Text('Clave de YouTube'),
              subtitle: Text(biblioteca.claveYouTube.isEmpty
                  ? 'Sin clave: las famosas suenan 30 segundos'
                  : 'Puesta: las famosas se ven enteras en YouTube'),
              onTap: () async {
                final c = await _pedir(context, 'Pega tu clave de YouTube', biblioteca.claveYouTube);
                if (c != null) biblioteca.ponerClave(c);
              },
            ),
            for (final e in biblioteca.listas.entries)
              ExpansionTile(
                leading: const Icon(Icons.queue_music),
                title: Text(e.key),
                subtitle: Text('${e.value.length} canciones'),
                children: [for (final p in e.value) Fila(e.value, p)],
              ),
          ]),
        ),
        SliverToBoxAdapter(child: _encabezado('Favoritos')),
        if (biblioteca.favoritos.isEmpty)
          const SliverToBoxAdapter(
              child: Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Guarda canciones con ♥ y aparecerán aquí.'))),
        _filas(biblioteca.favoritos),
        const SliverToBoxAdapter(child: SizedBox(height: 170)),
      ]);
}

/// Reproductor a pantalla completa: el escenario.
class Escenario extends StatelessWidget {
  const Escenario({super.key});

  static String _reloj(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: Listenable.merge([reproductor, biblioteca]),
          builder: (context, _) {
            final p = reproductor.actual!;
            final audio = reproductor.audio;
            final lado = (MediaQuery.sizeOf(context).shortestSide * .64).clamp(160.0, 340.0);
            return Stack(children: [
              const Positioned.fill(child: Nebulosa()),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(children: [
                      Row(children: [
                        IconButton(
                            tooltip: 'Cerrar',
                            icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                            onPressed: () => Navigator.pop(context)),
                        const Spacer(),
                        PopupMenuButton<int>(
                          tooltip: 'Temporizador para dormir',
                          icon: Icon(Icons.bedtime, color: reproductor.minutosSueno > 0 ? reproductor.tono : null),
                          onSelected: reproductor.dormirEn,
                          itemBuilder: (_) => [
                            for (final m in [0, 15, 30, 60])
                              PopupMenuItem(value: m, child: Text(m == 0 ? 'Sin temporizador' : 'Parar en $m minutos')),
                          ],
                        ),
                      ]),
                      Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Disco3D(p, lado: lado)))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titulo),
                              Text(p.artista, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70)),
                            ]),
                          ),
                          IconButton(
                            tooltip: 'Favorito',
                            icon: Icon(biblioteca.esFavorito(p) ? Icons.favorite : Icons.favorite_border,
                                color: biblioteca.esFavorito(p) ? reproductor.tono : null),
                            onPressed: () => biblioteca.alternarFavorito(p),
                          ),
                        ]),
                      ),
                      if (reproductor.aviso.isNotEmpty)
                        Text(reproductor.aviso, style: const TextStyle(fontSize: 12, color: Colors.white60)),
                      if (p.directo)
                        const Padding(padding: EdgeInsets.all(14), child: Text('● EN DIRECTO'))
                      else
                        StreamBuilder(
                          stream: audio.positionStream,
                          builder: (context, s) {
                            final total = audio.duration ?? Duration.zero;
                            final va = s.data ?? Duration.zero;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Column(children: [
                                Slider(
                                  activeColor: reproductor.tono,
                                  max: total.inMilliseconds.toDouble().clamp(1, double.infinity),
                                  value: va.inMilliseconds.clamp(0, total.inMilliseconds).toDouble(),
                                  onChanged: (v) => audio.seek(Duration(milliseconds: v.round())),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                    Text(_reloj(va)),
                                    Text(_reloj(total)),
                                  ]),
                                ),
                              ]),
                            );
                          },
                        ),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        IconButton(
                            tooltip: 'Aleatorio',
                            icon: Icon(Icons.shuffle, color: audio.shuffleModeEnabled ? reproductor.tono : null),
                            onPressed: reproductor.alternarAleatorio),
                        IconButton(
                            tooltip: 'Anterior',
                            iconSize: 38,
                            icon: const Icon(Icons.skip_previous),
                            onPressed: reproductor.anterior),
                        IconButton.filled(
                            tooltip: reproductor.sonando ? 'Pausa' : 'Reproducir',
                            iconSize: 44,
                            style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                            icon: Icon(reproductor.sonando ? Icons.pause : Icons.play_arrow),
                            onPressed: reproductor.alternar),
                        IconButton(
                            tooltip: 'Siguiente',
                            iconSize: 38,
                            icon: const Icon(Icons.skip_next),
                            onPressed: reproductor.siguiente),
                        IconButton(
                            tooltip: 'Repetir',
                            icon: Icon(audio.loopMode == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                                color: audio.loopMode == LoopMode.off ? null : reproductor.tono),
                            onPressed: reproductor.alternarRepetir),
                      ]),
                      const SizedBox(height: 28),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}
