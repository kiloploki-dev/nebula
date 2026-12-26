import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'escena.dart';
import 'modelo.dart';
import 'pantallas.dart';
import 'reproductor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Notificación y mandos en la pantalla de bloqueo.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'io.github.nebula.audio',
    androidNotificationChannelName: 'Música',
    androidNotificationOngoing: true,
  );
  // iPhone: categoría «música», para que no se corte al bloquear.
  await (await AudioSession.instance).configure(const AudioSessionConfiguration.music());
  await biblioteca.cargar();
  reproductor = Reproductor();
  runApp(const Nebula());
}

class Nebula extends StatelessWidget {
  const Nebula({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: reproductor,
        builder: (context, inicio) => MaterialApp(
          title: 'Nébula',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: reproductor.tono, brightness: Brightness.dark),
            scaffoldBackgroundColor: const Color(0xFF07060D),
          ),
          home: inicio,
        ),
        child: const Marco(),
      );
}

/// Las cuatro secciones, la barra de abajo y el mini reproductor.
class Marco extends StatefulWidget {
  const Marco({super.key});
  @override
  State<Marco> createState() => _MarcoState();
}

class _MarcoState extends State<Marco> {
  int _i = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: Stack(children: [
          const Positioned.fill(child: Nebulosa(intensidad: .7)),
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListenableBuilder(
                  listenable: Listenable.merge([reproductor, biblioteca]),
                  // Sin `const`: así cada pantalla se repinte al cambiar la canción o la biblioteca.
                  // ignore: prefer_const_constructors, prefer_const_literals_to_create_immutables
                  builder: (context, _) => IndexedStack(index: _i, children: [Inicio(), Buscar(), Emisoras(), MiBiblioteca()]),
                ),
              ),
            ),
          ),
        ]),
        bottomNavigationBar: Cristal(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const _Mini(),
            NavigationBar(
              backgroundColor: Colors.transparent,
              selectedIndex: _i,
              onDestinationSelected: (i) => setState(() => _i = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
                NavigationDestination(icon: Icon(Icons.search), label: 'Buscar'),
                NavigationDestination(icon: Icon(Icons.radio), label: 'Radio'),
                NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Biblioteca'),
              ],
            ),
          ]),
        ),
      );
}

class _Mini extends StatelessWidget {
  const _Mini();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: reproductor,
        builder: (context, _) {
          final p = reproductor.actual;
          if (p == null) return const SizedBox.shrink();
          return ListTile(
            leading: Caratula(p, lado: 46),
            title: Text(p.titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(reproductor.aviso.isEmpty ? p.artista : reproductor.aviso,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: reproductor.sonando ? 'Pausa' : 'Reproducir',
              iconSize: 34,
              icon: Icon(reproductor.sonando ? Icons.pause_circle_filled : Icons.play_circle_filled),
              onPressed: reproductor.alternar,
            ),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Escenario())),
          );
        },
      );
}
