// ISO/IEC 25010 · Seguridad (confidencialidad, autenticidad, responsabilidad)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/session_service.dart';

Widget _protegida({String? rol}) => MaterialApp(
  home: AuthGuard(
    rolRequerido: rol,
    child: const Scaffold(body: Text('CONTENIDO PROTEGIDO')),
  ),
);

void main() {
  group('SEG-01 SessionService', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('SEG-01.1 sin sesión guardada no hay sesión activa', () async {
      expect(await SessionService.haySesionActiva(), isFalse);
      expect(await SessionService.obtenerToken(), isNull);
    });

    test('SEG-01.2 guardarSesion persiste token, rol y nombre', () async {
      await SessionService.guardarSesion(
        token: 'jwt.abc',
        rol: 'admin',
        nombreCompleto: 'Ana Pérez',
        cargo: 'RRHH',
        personaId: 7,
      );
      expect(await SessionService.haySesionActiva(), isTrue);
      expect(await SessionService.obtenerToken(), 'jwt.abc');
      expect(await SessionService.obtenerRol(), 'admin');
      expect(await SessionService.obtenerNombre(), 'Ana Pérez');
    });

    test('SEG-01.3 token vacío no cuenta como sesión activa', () async {
      SharedPreferences.setMockInitialValues({'access_token': ''});
      expect(await SessionService.haySesionActiva(), isFalse);
    });

    test('SEG-01.4 cerrarSesion elimina todos los datos', () async {
      await SessionService.guardarSesion(
        token: 't',
        rol: 'usuario',
        nombreCompleto: 'x',
        cargo: 'y',
        personaId: 1,
      );
      await SessionService.cerrarSesion();
      expect(await SessionService.haySesionActiva(), isFalse);
      expect(await SessionService.obtenerRol(), isNull);
    });
  });

  group('SEG-02 AuthGuard (control de acceso por rol)', () {
    testWidgets('SEG-02.1 sin token redirige al login', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(_protegida(rol: 'admin'));
      await tester.pumpAndSettle();
      expect(find.byType(IniciarSesionPage), findsOneWidget);
      expect(find.text('CONTENIDO PROTEGIDO'), findsNothing);
    });

    testWidgets('SEG-02.2 rol distinto al requerido redirige al login', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'access_token': 't',
        'rol': 'usuario',
      });
      await tester.pumpWidget(_protegida(rol: 'admin'));
      await tester.pumpAndSettle();
      expect(find.byType(IniciarSesionPage), findsOneWidget);
    });

    testWidgets('SEG-02.3 rol correcto mantiene acceso', (tester) async {
      SharedPreferences.setMockInitialValues({
        'access_token': 't',
        'rol': 'admin',
      });
      await tester.pumpWidget(_protegida(rol: 'admin'));
      await tester.pumpAndSettle();
      expect(find.text('CONTENIDO PROTEGIDO'), findsOneWidget);
      expect(find.byType(IniciarSesionPage), findsNothing);
    });

    testWidgets('SEG-02.4 sin rol requerido basta con tener token', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'access_token': 't',
        'rol': 'jefe',
      });
      await tester.pumpWidget(_protegida());
      await tester.pumpAndSettle();
      expect(find.text('CONTENIDO PROTEGIDO'), findsOneWidget);
    });

    testWidgets('SEG-02.5 el contenido protegido NO debe construirse antes de '
        'verificar la sesión', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(_protegida(rol: 'admin'));
      // Primer frame, antes de que termine la verificación asíncrona.
      expect(find.text('CONTENIDO PROTEGIDO'), findsNothing);
      await tester.pumpAndSettle();
    });
  });
}
