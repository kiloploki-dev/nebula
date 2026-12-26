import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'modelo.dart';
import 'reproductor.dart';

/// Carátula de una pista; si no hay o falla, un degradado con su inicial.
class Caratula extends StatelessWidget {
  const Caratula(this.pista, {super.key, this.lado, this.radio = 10});
  final Pista pista;
  final double? lado;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final tinte = HSLColor.fromAHSL(1, (pista.titulo.hashCode % 360).toDouble(), .55, .4).toColor();
    final relleno = Container(
      color: tinte,
      alignment: Alignment.center,
      child: Text(pista.titulo.isEmpty ? '♪' : pista.titulo.characters.first.toUpperCase(),
          style: TextStyle(fontSize: (lado ?? 160) * .4, fontWeight: FontWeight.w900, color: Colors.white70)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: SizedBox(
        width: lado,
        height: lado,
        child: pista.caratula.isEmpty
            ? relleno
            : Image.network(pista.caratula,
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, _, _) => relleno),
      ),
    );
  }
}

/// Cielo de estrellas en profundidad que se acelera cuando suena música.
class Nebulosa extends StatefulWidget {
  const Nebulosa({super.key, this.intensidad = 1});
  final double intensidad;
  @override
  State<Nebulosa> createState() => _NebulosaState();
}

class _NebulosaState extends State<Nebulosa> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  late final Ticker _reloj;
  Duration _antes = Duration.zero;
  static final _estrellas = () {
    final r = Random(7);
    return List.generate(170, (_) => (r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1, r.nextDouble()));
  }();

  @override
  void initState() {
    super.initState();
    _reloj = createTicker((ahora) {
      final paso = (ahora - _antes).inMicroseconds / 1e6;
      _antes = ahora;
      _t.value += paso * (reproductor.sonando ? .11 : .025);
    })
      ..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respeta «reducir movimiento» del móvil.
    _reloj.muted = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _reloj.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _Cielo(_t, widget.intensidad), size: Size.infinite),
      );
}

class _Cielo extends CustomPainter {
  _Cielo(this.t, this.intensidad) : super(repaint: t);
  final ValueNotifier<double> t;
  final double intensidad;

  @override
  void paint(Canvas c, Size s) {
    final tono = reproductor.tono;
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF07060D));
    for (var i = 0; i < 3; i++) {
      final a = t.value * (1.4 + i * .5) + i * 2.1;
      final centro = Offset(s.width * (.5 + .45 * cos(a)), s.height * (.22 + i * .26 + .08 * sin(a * 1.7)));
      final color = HSLColor.fromColor(tono).withHue((HSLColor.fromColor(tono).hue + i * 55) % 360).toColor();
      final r = s.longestSide * .42;
      c.drawCircle(
          centro,
          r,
          Paint()
            ..shader = RadialGradient(colors: [color.withValues(alpha: .26 * intensidad), color.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: centro, radius: r)));
    }
    final punto = Paint();
    for (final (x, y, z0) in _NebulosaState._estrellas) {
      final z = 1 - ((z0 + t.value) % 1); // 1 = lejos, 0 = junto a la cámara
      final p = Offset(s.width / 2 + x * s.width * .28 / (z + .12), s.height / 2 + y * s.height * .2 / (z + .12));
      punto.color = Colors.white.withValues(alpha: (1 - z) * .8 * intensidad);
      c.drawCircle(p, (1 - z) * 2.1, punto);
    }
  }

  @override
  bool shouldRepaint(_Cielo o) => o.intensidad != intensidad;
}

/// Carrusel de carátulas en 3D: se desliza con el dedo y la del centro se toca.
class Carrusel extends StatefulWidget {
  const Carrusel(this.pistas, {super.key});
  final List<Pista> pistas;
  @override
  State<Carrusel> createState() => _CarruselState();
}

class _CarruselState extends State<Carrusel> {
  final _paginas = PageController(viewportFraction: .56, initialPage: 2);

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 330,
      child: LayoutBuilder(builder: (context, caja) {
        return PageView.builder(
          controller: _paginas,
          clipBehavior: Clip.none,
          itemCount: widget.pistas.length,
          itemBuilder: (context, i) {
            final p = widget.pistas[i];
            return AnimatedBuilder(
              animation: _paginas,
              builder: (context, _) {
                final pos = _paginas.position.haveDimensions ? _paginas.page! : _paginas.initialPage.toDouble();
                final d = (i - pos).clamp(-2.0, 2.0);
                final lado = min(230.0, caja.maxWidth * .54);
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .0014)
                    ..rotateY(d * .75)
                    ..scaleByDouble(1 - d.abs() * .14, 1 - d.abs() * .14, 1, 1),
                  child: Opacity(
                    opacity: (1 - d.abs() * .34).clamp(0.0, 1.0),
                    child: Semantics(
                      button: true,
                      label: 'Reproducir ${p.titulo} de ${p.artista}',
                      child: GestureDetector(
                        onTap: () => d.abs() < .5
                            ? reproductor.tocar(widget.pistas, p)
                            : _paginas.animateToPage(i,
                                duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          DecoratedBox(
                            decoration: BoxDecoration(boxShadow: [
                              BoxShadow(color: reproductor.tono.withValues(alpha: .5), blurRadius: 36, offset: const Offset(0, 16)),
                            ]),
                            child: Caratula(p, lado: lado, radio: 18),
                          ),
                          // Reflejo en el suelo.
                          ShaderMask(
                            shaderCallback: (r) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
                            ).createShader(r),
                            blendMode: BlendMode.dstIn,
                            child: SizedBox(
                              height: 34,
                              width: lado,
                              child: ClipRect(
                                child: OverflowBox(
                                  maxHeight: lado,
                                  alignment: Alignment.topCenter,
                                  child: Transform.flip(flipY: true, child: Caratula(p, lado: lado, radio: 18)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(p.titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text(p.artista, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      }),
    );
  }
}

/// Disco del reproductor a pantalla completa: gira y se inclina al arrastrarlo.
class Disco3D extends StatefulWidget {
  const Disco3D(this.pista, {super.key, required this.lado});
  final Pista pista;
  final double lado;
  @override
  State<Disco3D> createState() => _Disco3DState();
}

class _Disco3DState extends State<Disco3D> with SingleTickerProviderStateMixin {
  late final _giro = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  Offset _tirar = Offset.zero;

  @override
  void initState() {
    super.initState();
    reproductor.addListener(_sync);
    _sync();
  }

  void _sync() => reproductor.sonando ? _giro.repeat() : _giro.stop();

  @override
  void dispose() {
    reproductor.removeListener(_sync);
    _giro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lado = widget.lado;
    return GestureDetector(
      onPanUpdate: (d) => setState(() => _tirar = Offset(
          (_tirar.dx + d.delta.dx / 200).clamp(-.6, .6), (_tirar.dy + d.delta.dy / 200).clamp(-.6, .6))),
      onPanEnd: (_) => setState(() => _tirar = Offset.zero),
      child: TweenAnimationBuilder<Offset>(
        tween: Tween(end: _tirar),
        duration: const Duration(milliseconds: 180),
        builder: (context, v, _) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0013)
            ..rotateX(-v.dy - .12)
            ..rotateY(v.dx),
          child: SizedBox(
            width: lado * 1.28,
            height: lado,
            child: Stack(clipBehavior: Clip.none, children: [
              // El vinilo asoma por detrás de la funda.
              Positioned(
                left: lado * .3,
                top: lado * .02,
                child: RotationTransition(
                  turns: _giro,
                  child: Container(
                    width: lado * .96,
                    height: lado * .96,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [
                        Color(0xFF0B0B0F), Color(0xFF34343F), Color(0xFF0B0B0F), Color(0xFF34343F), Color(0xFF0B0B0F),
                      ]),
                    ),
                    alignment: Alignment.center,
                    child: ClipOval(child: Caratula(widget.pista, lado: lado * .34, radio: 0)),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(boxShadow: [
                  BoxShadow(color: reproductor.tono.withValues(alpha: .55), blurRadius: 60, spreadRadius: 4),
                ]),
                child: Caratula(widget.pista, lado: lado, radio: 16),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Cristal esmerilado para barras y paneles.
class Cristal extends StatelessWidget {
  const Cristal({super.key, required this.child, this.radio = 0});
  final Widget child;
  final double radio;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radio),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Material(color: const Color(0xF2100E1C), child: child),
        ),
      );
}
