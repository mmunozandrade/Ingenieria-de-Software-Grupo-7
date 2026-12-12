// ISO/IEC 25010 · Fiabilidad (tolerancia a fallos, recuperabilidad) y
// Adecuación funcional del flujo de inicio de sesión, con backend simulado.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/session_service.dart';

const _msgRed = 'No se pudo conectar al servidor. Verifica tu conexión.';

/// Monta el login con un backend simulado y ejecuta [cuerpo] dentro de la
/// zona donde `http.post/get` usan [cliente].
Future<void> _conBackend(
  WidgetTester tester,
  http.Client Function() cliente,
  Future<void> Function() cuerpo,
) async {
  await http.runWithClient(() async {
    await tester.pumpWidget(const MaterialApp(home: IniciarSesionPage()));
    await cuerpo();
  }, cliente);
}

Future<void> _ingresar(WidgetTester tester, String correo, String clave) async {
  final campos = find.byType(TextField);
  await tester.enterText(campos.at(0), correo);
  await tester.enterText(campos.at(1), clave);
  await tester.ensureVisible(find.text('Ingresar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ingresar'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

MockClient _respuestaLogin(
  int status,
  Object body, {
  List<http.Request>? log,
}) => MockClient((req) async {
  if (req.url.path == '/login') {
    // Solo se registran las llamadas de login: el login también consulta
    // /configuracion-publica al cargar (para mostrar "Solicitar acceso").
    log?.add(req);
    return http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
  return http.Response('[]', 200);
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('FIA-01 validación local de entradas', () {
    testWidgets('FIA-01.1 campos vacíos: mensaje y sin llamada al servidor', (
      tester,
    ) async {
      final log = <http.Request>[];
      await _conBackend(
        tester,
        () => _respuestaLogin(200, {}, log: log),
        () async {
          await _ingresar(tester, '', '');
          expect(
            find.text('Por favor completa todos los campos.'),
            findsOneWidget,
          );
          expect(log, isEmpty);
        },
      );
    });

    testWidgets('FIA-01.2 correo sin @ es rechazado', (tester) async {
      final log = <http.Request>[];
      await _conBackend(
        tester,
        () => _respuestaLogin(200, {}, log: log),
        () async {
          await _ingresar(tester, 'usuario.accaconcagua.cl', 'x');
          expect(find.text('Ingresa un correo válido.'), findsOneWidget);
          expect(log, isEmpty);
        },
      );
    });
  });

  group('FIA-02 respuestas del backend', () {
    testWidgets(
      'FIA-02.1 credenciales incorrectas muestran mensaje del backend',
      (tester) async {
        await _conBackend(
          tester,
          () => _respuestaLogin(401, {
            'success': false,
            'mensaje': 'Contraseña incorrecta',
          }),
          () async {
            await _ingresar(tester, 'a@b.cl', 'mala');
            expect(find.text('Contraseña incorrecta'), findsOneWidget);
            expect(await SessionService.haySesionActiva(), isFalse);
          },
        );
      },
    );

    testWidgets('FIA-02.2 cuenta no verificada ofrece reenviar correo', (
      tester,
    ) async {
      await _conBackend(
        tester,
        () => _respuestaLogin(403, {
          'success': false,
          'mensaje': 'Cuenta no verificada',
          'cuenta_no_verificada': true,
        }),
        () async {
          await _ingresar(tester, 'a@b.cl', 'x');
          expect(find.text('Reenviar correo de verificación'), findsOneWidget);
        },
      );
    });

    testWidgets(
      'FIA-02.3 login exitoso guarda la sesión y envía JSON correcto',
      (tester) async {
        final log = <http.Request>[];
        await _conBackend(
          tester,
          () => _respuestaLogin(200, {
            'success': true,
            'rol': 'usuario',
            'nombre_completo': 'Ana Pérez',
            'cargo': 'Enfermera',
            'access_token': 'jwt.ok',
            'persona_id': 3,
          }, log: log),
          () async {
            await _ingresar(tester, ' ana@accaconcagua.cl ', 'secreta');
            final login = log.firstWhere((r) => r.url.path == '/login');
            expect(jsonDecode(login.body), {
              'correo': 'ana@accaconcagua.cl',
              'contrasena': 'secreta',
            });
            expect(await SessionService.obtenerToken(), 'jwt.ok');
            expect(await SessionService.obtenerRol(), 'usuario');
            // Desmontar para cancelar timers de inactividad del dashboard.
            await tester.pumpWidget(const SizedBox());
          },
        );
      },
    );

    testWidgets('FIA-02.4 servidor caído / sin red', (tester) async {
      await _conBackend(
        tester,
        () => MockClient((_) async => throw http.ClientException('offline')),
        () async {
          await _ingresar(tester, 'a@b.cl', 'x');
          expect(find.text(_msgRed), findsOneWidget);
        },
      );
    });

    testWidgets(
      'FIA-02.5 error 500 con HTML no debe reportarse como "sin conexión"',
      (tester) async {
        await _conBackend(
          tester,
          () => _respuestaLogin(500, '<html>Internal Server Error</html>'),
          () async {
            await _ingresar(tester, 'a@b.cl', 'x');
            expect(
              find.text(_msgRed),
              findsNothing,
              reason:
                  'El servidor sí respondió; el mensaje confunde al usuario',
            );
          },
        );
      },
    );

    testWidgets('FIA-02.6 rol desconocido: no debe quedar sesión guardada sin '
        'navegación ni mensaje', (tester) async {
      await _conBackend(
        tester,
        () => _respuestaLogin(200, {
          'success': true,
          'rol': 'contador',
          'access_token': 'jwt.x',
        }),
        () async {
          await _ingresar(tester, 'a@b.cl', 'x');
          final sesion = await SessionService.haySesionActiva();
          final hayMensaje = find
              .textContaining(RegExp('rol|permiso', caseSensitive: false))
              .evaluate()
              .isNotEmpty;
          expect(
            !sesion || hayMensaje,
            isTrue,
            reason:
                'Usuario queda en el login sin feedback y con token guardado',
          );
        },
      );
    });

    testWidgets('FIA-02.7 servidor que no responde: la petición debe expirar '
        '(timeout ≤ 30 s) e informar al usuario', (tester) async {
      final nunca = Completer<http.Response>();
      await _conBackend(
        tester,
        () => MockClient((_) => nunca.future),
        () async {
          await _ingresar(tester, 'a@b.cl', 'x');
          await tester.pump(const Duration(seconds: 31));
          expect(
            find.byType(CircularProgressIndicator),
            findsNothing,
            reason: 'El botón queda cargando indefinidamente',
          );
        },
      );
    });
  });
}
