// Pantalla "Personas" del administrador y preferencia "Texto grande".
// Backend simulado: los datos son ficticios.
import 'dart:convert';

import 'package:aconcagua/screens/ADMIN/fichaEmpleadoAdmin.dart';
import 'package:aconcagua/screens/ADMIN/personas.dart';
import 'package:aconcagua/screens/dashboards/usuario_dashboard.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:aconcagua/theme/preferencias.dart';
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

Map<String, dynamic> _empleado(
  int id,
  String nombre,
  String apellido,
  String rut,
  String cargo,
  String rol,
) => {
  'id_empleado': id,
  'rol': rol,
  'rut': rut,
  'nombres': nombre,
  'apellidos': apellido,
  'primer_nombre': nombre,
  'apellido_paterno': apellido.split(' ').first,
  'cargo': cargo,
  'fecha_ingreso': '01/03/2020',
};

final List<String> _llamadas = [];

MockClient _backend() => MockClient((req) async {
  _llamadas.add('${req.method} ${req.url.path}');
  final p = req.url.path;
  if (p == '/buscar-empleados') {
    expect(req.url.queryParameters['todos'], 'true');
    return _json({
      'success': true,
      'empleados': [
        _empleado(
          1,
          'Ana',
          'Pérez Soto',
          '11.111.111-1',
          'Enfermera',
          'usuario',
        ),
        _empleado(
          2,
          'Bruno',
          'Díaz Rojas',
          '22.222.222-2',
          'Jefe de área',
          'jefe',
        ),
        _empleado(
          3,
          'Carla',
          'Muñoz Vera',
          '12.345.678-5',
          'Analista RR. HH.',
          'admin',
        ),
        _empleado(
          4,
          'Diego',
          'Toro Lagos',
          '9.876.543-3',
          'Técnico',
          'usuario',
        ),
      ],
    });
  }
  if (p == '/admin/personas-estado') {
    return _json({
      'success': true,
      'personas': [
        {
          'persona_id': 1,
          'estado_cuenta': 'activa',
          'bloqueada': true,
          'clave_temporal': false,
          'departamento': 'Pabellón',
          'ultimo_acceso': '10/12/2026 09:15',
        },
        {
          'persona_id': 2,
          'estado_cuenta': 'activa',
          'bloqueada': false,
          'clave_temporal': true,
          'departamento': 'Imagenología',
          'ultimo_acceso': null,
        },
        {
          'persona_id': 3,
          'estado_cuenta': 'activa',
          'bloqueada': false,
          'clave_temporal': false,
          'departamento': 'Administración',
          'ultimo_acceso': '15/12/2026 08:00',
        },
        {
          'persona_id': 4,
          'estado_cuenta': 'pendiente',
          'bloqueada': false,
          'clave_temporal': false,
          'departamento': 'Pabellón',
          'ultimo_acceso': null,
        },
      ],
    });
  }
  if (p == '/admin/restablecer-contrasena') {
    return _json({
      'success': true,
      'correo': 'ana@ejemplo.cl',
      'contrasena_temporal': 'Temporal-1234',
    });
  }
  return _json({'success': true, 'solicitudes': [], 'alertas': []});
});

Future<void> _montar(
  WidgetTester tester,
  Widget w, {
  String rol = 'admin',
  Size tam = const Size(1440, 1000),
}) async {
  SharedPreferences.setMockInitialValues({'access_token': 'jwt', 'rol': rol});
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.claro, home: w));
  await tester.pumpAndSettle();
}

void main() {
  setUp(_llamadas.clear);

  group('PER-01 directorio del personal', () {
    testWidgets('lista a todo el personal con el estado de su cuenta', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
      }, _backend);
      expect(find.text('Personal de la clínica'), findsOneWidget);
      expect(find.text('Ana Pérez Soto'), findsOneWidget);
      expect(find.text('Diego Toro Lagos'), findsOneWidget);
      expect(find.text('4 personas'), findsOneWidget);
      // Insignias de estado
      expect(find.text('Bloqueada'), findsWidgets);
      expect(find.text('Clave temporal'), findsWidgets);
      expect(find.text('Por habilitar'), findsWidgets);
      expect(find.text('Jefatura'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('busca por nombre sin tildes y por RUT sin puntos', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
        await tester.enterText(find.byType(TextField), 'munoz');
        await tester.pumpAndSettle();
      }, _backend);
      expect(find.text('1 persona'), findsOneWidget);
      expect(find.text('Carla Muñoz Vera'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '98765433');
      await tester.pumpAndSettle();
      expect(find.text('Diego Toro Lagos'), findsOneWidget);
      expect(find.text('1 persona'), findsOneWidget);
    });

    testWidgets('los indicadores filtran y se pueden quitar', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
      }, _backend);
      await tester.tap(find.bySemanticsLabel(RegExp('^Bloqueadas: 1')));
      await tester.pumpAndSettle();
      expect(find.text('1 persona'), findsOneWidget);
      expect(find.text('Ana Pérez Soto'), findsOneWidget);
      // Tocar otra vez vuelve a mostrar a todos
      await tester.tap(find.bySemanticsLabel(RegExp('^Bloqueadas: 1')));
      await tester.pumpAndSettle();
      expect(find.text('4 personas'), findsOneWidget);
    });

    testWidgets('filtra por rol', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
      }, _backend);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Trabajadores'));
      await tester.pumpAndSettle();
      expect(find.text('2 personas'), findsOneWidget);
      expect(find.text('Bruno Díaz Rojas'), findsNothing);
    });

    testWidgets('sin resultados ofrece quitar los filtros', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
      }, _backend);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(
        find.text('Nadie coincide con la búsqueda y los filtros elegidos.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Quitar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('4 personas'), findsOneWidget);
    });

    testWidgets(
      'restablecer contraseña pide confirmación y muestra la clave una vez',
      (tester) async {
        await http.runWithClient(() async {
          await _montar(tester, const PersonasScreen());
          await tester.tap(find.byTooltip('Más acciones para Ana Pérez Soto'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Restablecer contraseña'));
          await tester.pumpAndSettle();
          expect(find.text('Cancelar'), findsOneWidget);
          await tester.tap(
            find.widgetWithText(FilledButton, 'Restablecer contraseña'),
          );
          await tester.pumpAndSettle();
        }, _backend);
        expect(find.text('Contraseña temporal generada'), findsOneWidget);
        expect(find.text('Temporal-1234'), findsOneWidget);
        expect(_llamadas, contains('POST /admin/restablecer-contrasena'));
      },
    );

    testWidgets('"Ver ficha" abre la ficha del trabajador', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen());
        await tester.tap(
          find.widgetWithText(OutlinedButton, 'Ver ficha').first,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }, _backend);
      expect(find.byType(FichaEmpleadoAdmin), findsOneWidget);
    });

    testWidgets(
      'en pantalla ancha, elegir una persona abre su detalle al lado',
      (tester) async {
        await http.runWithClient(() async {
          await _montar(tester, const PersonasScreen());
        }, _backend);
        expect(
          find.text('Selecciona a una persona para ver su detalle'),
          findsOneWidget,
        );
        await tester.tap(find.text('Ana Pérez Soto'));
        await tester.pumpAndSettle();
        expect(find.text('Abrir ficha completa'), findsOneWidget);
        expect(
          find.textContaining('bloqueada por intentos fallidos'),
          findsOneWidget,
        );
        expect(find.text('Pabellón'), findsOneWidget); // área en el panel
        await tester.tap(find.byTooltip('Cerrar detalle'));
        await tester.pumpAndSettle();
        expect(find.text('Abrir ficha completa'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('en el celular, tocar a una persona abre su ficha', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await _montar(
          tester,
          const PersonasScreen(),
          tam: const Size(390, 900),
        );
        await tester.ensureVisible(find.text('Diego Toro Lagos'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Diego Toro Lagos'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }, _backend);
      expect(find.byType(FichaEmpleadoAdmin), findsOneWidget);
    });

    testWidgets('en el celular no se desborda', (tester) async {
      await http.runWithClient(() async {
        await _montar(
          tester,
          const PersonasScreen(),
          tam: const Size(390, 844),
        );
      }, _backend);
      expect(find.text('Ana Pérez Soto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un trabajador no puede abrir el directorio', (tester) async {
      await http.runWithClient(() async {
        await _montar(tester, const PersonasScreen(), rol: 'usuario');
      }, _backend);
      expect(find.text('Personal de la clínica'), findsNothing);
    });
  });

  group('PER-02 texto grande', () {
    testWidgets('se activa desde el menú de usuario y se recuerda', (
      tester,
    ) async {
      PreferenciasLectura.textoGrande.value = false;
      addTearDown(() => PreferenciasLectura.textoGrande.value = false);
      await http.runWithClient(() async {
        await _montar(
          tester,
          const UsuarioDashboard(nombreCompleto: 'Ana Pérez', cargo: 'Técnico'),
          rol: 'usuario',
        );
        await tester.tap(find.byTooltip('Menú de usuario'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Texto grande'));
        await tester.pumpAndSettle();
      }, _backend);
      expect(PreferenciasLectura.textoGrande.value, isTrue);
      expect(PreferenciasLectura.escala.scale(16), closeTo(18.4, 0.01));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('pref_texto_grande'), isTrue);

      // Al cerrar sesión la preferencia se mantiene (solo se borra la sesión)
      await PreferenciasLectura.cargar();
      expect(PreferenciasLectura.textoGrande.value, isTrue);
    });
  });
}
