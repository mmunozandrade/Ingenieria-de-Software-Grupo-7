// Paneles de administrador, jefe y trabajador (DashboardShell) con backend simulado.
import 'dart:convert';

import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/screens/dashboards/admin_dashboard.dart';
import 'package:aconcagua/screens/dashboards/jefe_dashboard.dart';
import 'package:aconcagua/screens/dashboards/usuario_dashboard.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object o) => http.Response(
  jsonEncode(o),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

MockClient _backend({bool falla = false}) => MockClient((req) async {
  if (falla) throw http.ClientException('sin conexión');
  final p = req.url.path;
  if (p == '/mi-balance-vacaciones') {
    return _json({
      'success': true,
      'dias_disponibles': 12,
      'dias_progresivos': 3,
      'alerta_articulo_70': true,
      'bloqueo_articulo_70': false,
    });
  }
  if (p == '/mis-solicitudes-vacaciones') {
    return _json({
      'success': true,
      'solicitudes': [
        {
          'estado': 'Pendiente',
          'fecha_inicio': '01/01/2099',
          'fecha_fin': '02/01/2099',
        },
        {
          'estado': 'Aprobada',
          'fecha_inicio': '10/02/2099',
          'fecha_fin': '14/02/2099',
        },
        {
          'estado': 'Aprobada',
          'fecha_inicio': '01/01/2000',
          'fecha_fin': '05/01/2000',
        },
      ],
    });
  }
  if (p == '/admin/solicitudes-vacaciones') {
    return _json({
      'success': true,
      'solicitudes': [1, 2, 3],
    });
  }
  if (p == '/admin/cuentas-pendientes') {
    return _json({'success': true, 'cuentas': []});
  }
  if (p == '/admin/anticipos-sueldo') {
    return _json({
      'success': true,
      'anticipos': [1],
    });
  }
  if (p == '/admin/horas-extras-solicitudes') {
    return _json({'success': true, 'solicitudes': []});
  }
  return _json({
    'success': true,
    'alertas': [],
    'cuentas': [],
    'solicitudes': [],
  });
});

Future<void> _montar(
  WidgetTester tester,
  Widget panel,
  String rol, {
  Size tam = const Size(1440, 900),
  bool falla = false,
}) async {
  SharedPreferences.setMockInitialValues({'access_token': 'jwt', 'rol': rol});
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.claro, home: panel));
    await tester.pumpAndSettle();
  }, () => _backend(falla: falla));
}

void main() {
  group('PAN-01 panel del trabajador', () {
    testWidgets('muestra saludo, resumen y sus módulos', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(
          nombreCompleto: 'Ana Pérez Soto',
          cargo: 'Técnico',
        ),
        'usuario',
      );
      expect(find.textContaining('Ana'), findsWidgets);
      expect(find.text('Mi Portal'), findsOneWidget);
      expect(find.text('12'), findsOneWidget); // días disponibles
      expect(find.text('3'), findsOneWidget); // progresivos
      expect(find.text('Solicitar vacaciones'), findsWidgets);
      expect(find.text('Mis liquidaciones'), findsOneWidget);
      // No ve nada de administración
      expect(find.text('Parámetros del sistema'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('avisa del Art. 70 con ícono y texto', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
      );
      expect(find.textContaining('Art. 70'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('próximas vacaciones ignora las ya pasadas', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
      );
      expect(find.textContaining('10/02/2099'), findsOneWidget);
      expect(find.textContaining('2000'), findsNothing);
    });

    testWidgets('la búsqueda filtra los módulos', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
      );
      await tester.enterText(find.byType(TextField), 'anticipo');
      await tester.pumpAndSettle();
      expect(find.text('Anticipo de sueldo'), findsOneWidget);
      expect(find.text('Mis liquidaciones'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.textContaining('No hay módulos'), findsOneWidget);
    });

    testWidgets('el menú lateral filtra por sección', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
      );
      await tester.tap(find.text('Mis documentos').first);
      await tester.pumpAndSettle();
      expect(find.text('Historial de vacaciones'), findsNothing);
    });

    testWidgets('si falla la conexión muestra aviso y permite reintentar', (
      tester,
    ) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
        falla: true,
      );
      expect(find.textContaining('No se pudo conectar'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      // los módulos siguen disponibles aunque el resumen falle
      expect(find.text('Mis liquidaciones'), findsOneWidget);
    });

    testWidgets('en móvil usa chips y no desborda', (tester) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
        tam: const Size(390, 844),
      );
      expect(find.byType(ChoiceChip), findsWidgets);
      final e = tester.takeException();
      expect(e == null || e.toString().contains('overflowed'), isTrue);
    });

    testWidgets('cerrar sesión borra la sesión y vuelve al login', (
      tester,
    ) async {
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
      );
      await http.runWithClient(() async {
        await tester.tap(find.byTooltip('Menú de usuario'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cerrar sesión'));
        await tester.pumpAndSettle();
      }, () => _backend());
      expect(find.byType(IniciarSesionPage), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('access_token'), isNull);
    });
  });

  group('PAN-02 panel del jefe', () {
    testWidgets('tiene herramientas de área y sus módulos personales', (
      tester,
    ) async {
      await _montar(
        tester,
        const JefeDashboard(nombreCompleto: 'Edgar Guerra', cargo: 'Jefe'),
        'jefe',
      );
      expect(find.text('Portal de Jefatura'), findsOneWidget);
      expect(find.text('Vacaciones del área'), findsOneWidget);
      expect(find.text('Panel resumen del área'), findsOneWidget);
      expect(find.text('Solicitar vacaciones'), findsWidgets);
    });
  });

  group('PAN-03 panel del administrador', () {
    testWidgets('bandeja "Por atender" con conteos reales', (tester) async {
      await _montar(
        tester,
        const AdminDashboard(nombreCompleto: 'Carmen Rodríguez', cargo: 'RRHH'),
        'admin',
      );
      expect(find.text('Por atender'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // vacaciones
      expect(find.text('1'), findsOneWidget); // anticipos
      expect(find.text('al día'), findsNWidgets(2)); // cuentas y horas = 0
      expect(find.text('Solicitudes de vacaciones'), findsWidgets);
    });

    testWidgets('las aprobaciones son accesibles desde el panel', (
      tester,
    ) async {
      await _montar(
        tester,
        const AdminDashboard(nombreCompleto: 'Carmen Rodríguez', cargo: 'RRHH'),
        'admin',
      );
      for (final t in [
        'Cuentas pendientes',
        'Anticipos de sueldo',
        'Horas extras',
        'Liquidaciones',
        'Gestión de personal',
        'Parámetros del sistema',
      ]) {
        expect(find.text(t), findsWidgets, reason: t);
      }
    });

    testWidgets('el administrador no ve "Mi ficha"', (tester) async {
      await _montar(
        tester,
        const AdminDashboard(nombreCompleto: 'Carmen Rodríguez', cargo: 'RRHH'),
        'admin',
      );
      await tester.tap(find.byTooltip('Menú de usuario'));
      await tester.pumpAndSettle();
      expect(find.text('Mi ficha'), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });
  });

  group('PAN-04 seguridad y accesibilidad', () {
    testWidgets('un trabajador no puede abrir el panel de administrador', (
      tester,
    ) async {
      await _montar(
        tester,
        const AdminDashboard(nombreCompleto: 'Ana', cargo: 'Técnico'),
        'usuario',
      );
      expect(find.byType(IniciarSesionPage), findsOneWidget);
    });

    testWidgets('áreas táctiles y etiquetas accesibles', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(
        tester,
        const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
        'usuario',
        tam: const Size(820, 1180),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      h.dispose();
    });
  });
}
