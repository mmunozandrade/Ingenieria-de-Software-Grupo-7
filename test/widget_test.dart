// Prueba de humo: la aplicación arranca y muestra el inicio de sesión.
// (Reemplaza la prueba plantilla del contador, que no aplicaba a esta app.)
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/main.dart';

void main() {
  testWidgets('HUMO-01 la app inicia en la pantalla de login', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.byType(IniciarSesionPage), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
  });
}
