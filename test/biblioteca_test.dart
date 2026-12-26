import 'package:flutter_test/flutter_test.dart';
import 'package:nebula/modelo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('favoritos y listas siguen ahí al volver a abrir', () async {
    SharedPreferences.setMockInitialValues({});
    final a = Biblioteca();
    await a.cargar();
    final p = Pista(id: '1', titulo: 'Uno', artista: 'Yo', url: 'https://x/1.mp3');
    a.alternarFavorito(p);
    a.crearLista('Viaje');
    a.anadir('Viaje', p);
    a.anadir('Viaje', p);
    final b = Biblioteca();
    await b.cargar();
    expect(b.favoritos.single.titulo, 'Uno');
    expect(b.listas['Viaje'], hasLength(1));
    b.alternarFavorito(p);
    expect(b.favoritos, isEmpty);
  });
}
