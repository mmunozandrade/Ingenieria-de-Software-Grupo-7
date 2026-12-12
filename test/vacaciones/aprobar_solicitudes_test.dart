// Pantalla del administrador para aprobar/rechazar vacaciones.
import 'dart:convert';

import 'package:aconcagua/screens/ADMIN/aprobarSolicitudesV.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _s(
  int id,
  String nombre, {
  int dias = 3,
  int saldo = 10,
  String estado = 'Pendiente',
  String tipo = 'normal',
}) => {
  'id_solicitud': id,
  'nombre': nombre,
  'rut': '11.111.111-1',
  'cargo': 'Técnico',
  'estado': estado,
  'fecha_inicio': '10/03/2099',
  'fecha_fin': '12/03/2099',
  'dias_habiles': dias,
  'observacion': '',
  'fecha_solicitud': '01/03/2099',
  'tipo_dias': tipo,
  'saldo_actual': saldo,
  'saldo_despues': (saldo - dias).clamp(0, 999),
  'nombre_admin': '',
};

class _Fake {
  List<Map<String, dynamic>> lista;
  final puts = <Map<String, dynamic>>[];
  final gets = <Uri>[];
  Map<String, dynamic> respuestaPut = {
    'success': true,
    'pdf_disponible': false,
  };
  _Fake(this.lista);
  MockClient get cliente => MockClient((req) async {
    http.Response j(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    if (req.method == 'GET' &&
        req.url.path == '/admin/solicitudes-vacaciones') {
      gets.add(req.url);
      final e = req.url.queryParameters['estado'];
      return j({
        'success': true,
        'solicitudes': lista
            .where((s) => e == 'Todas' || s['estado'] == e)
            .toList(),
      });
    }
    if (req.method == 'PUT') {
      puts.add({
        'path': req.url.path,
        ...jsonDecode(req.body) as Map<String, dynamic>,
      });
      return j(respuestaPut);
    }
    return j({'success': true});
  });
}

Future<void> _montar(
  WidgetTester tester,
  _Fake f, {
  Size tam = const Size(1000, 1500),
}) async {
  SharedPreferences.setMockInitialValues({
    'access_token': 'jwt',
    'rol': 'admin',
  });
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.claro, home: const AprobarSolicitudesV()),
    );
    await tester.pumpAndSettle();
  }, () => f.cliente);
}

void main() {
  group('VAC-03 aprobar solicitudes (admin)', () {
    testWidgets('lista pendientes con saldo actual y saldo si se aprueba', (
      tester,
    ) async {
      await _montar(
        tester,
        _Fake([_s(1, 'Ana Pérez'), _s(2, 'Luis Soto', estado: 'Aprobada')]),
      );
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('Luis Soto'), findsNothing); // solo pendientes
      expect(find.textContaining('Saldo actual: 10'), findsOneWidget);
      expect(find.textContaining('si se aprueba: 7'), findsOneWidget);
    });

    testWidgets('avisa cuando la solicitud supera el saldo', (tester) async {
      await _montar(tester, _Fake([_s(1, 'Ana Pérez', dias: 5, saldo: 2)]));
      expect(find.textContaining('lo supera'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('rechazar exige un motivo de al menos 10 caracteres', (
      tester,
    ) async {
      final f = _Fake([_s(1, 'Ana Pérez')]);
      await _montar(tester, f);
      await tester.tap(find.text('Rechazar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('mínimo 10 caracteres'), findsWidgets);
      expect(f.puts, isEmpty);
      await tester.enterText(find.byType(TextField).last, 'corto');
      await tester.tap(find.text('Rechazar'));
      await tester.pumpAndSettle();
      expect(f.puts, isEmpty);
    });

    testWidgets('rechazar con motivo envía la decisión', (tester) async {
      final f = _Fake([_s(1, 'Ana Pérez')]);
      await _montar(tester, f);
      await http.runWithClient(() async {
        await tester.enterText(
          find.byType(TextField).last,
          'Alta demanda en el servicio esa semana',
        );
        await tester.tap(find.text('Rechazar'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.puts, hasLength(1));
      expect(f.puts.first['estado'], 'Rechazada');
      expect(f.puts.first['path'], '/admin/solicitudes-vacaciones/1');
      expect(f.puts.first['observacion'], contains('Alta demanda'));
    });

    testWidgets('aprobar pide confirmación y no envía si se vuelve', (
      tester,
    ) async {
      final f = _Fake([_s(1, 'Ana Pérez')]);
      await _montar(tester, f);
      await tester.tap(find.text('Aprobar').first);
      await tester.pumpAndSettle();
      expect(find.text('Aprobar solicitud'), findsOneWidget);
      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();
      expect(f.puts, isEmpty);
    });

    testWidgets('aprobar confirmado envía la decisión', (tester) async {
      final f = _Fake([_s(1, 'Ana Pérez')]);
      await _montar(tester, f);
      await http.runWithClient(() async {
        await tester.tap(find.text('Aprobar').first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Aprobar').last);
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.puts.single['estado'], 'Aprobada');
    });

    testWidgets(
      'el servidor puede rechazar la decisión y se muestra su mensaje',
      (tester) async {
        final f = _Fake([_s(1, 'Ana Pérez')])
          ..respuestaPut = {
            'success': false,
            'mensaje': 'Esta solicitud ya fue resuelta anteriormente',
          };
        await _montar(tester, f);
        await http.runWithClient(() async {
          await tester.enterText(
            find.byType(TextField).last,
            'Motivo suficientemente largo',
          );
          await tester.tap(find.text('Rechazar'));
          await tester.pumpAndSettle();
        }, () => f.cliente);
        expect(find.textContaining('ya fue resuelta'), findsOneWidget);
      },
    );

    testWidgets('cambiar de estado vuelve a consultar al servidor', (
      tester,
    ) async {
      final f = _Fake([
        _s(1, 'Ana Pérez'),
        _s(2, 'Luis Soto', estado: 'Aprobada'),
      ]);
      await _montar(tester, f);
      await http.runWithClient(() async {
        await tester.tap(find.text('Aprobadas'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.gets.last.queryParameters['estado'], 'Aprobada');
      expect(find.text('Luis Soto'), findsOneWidget);
      expect(find.text('Descargar recibo'), findsOneWidget);
    });

    testWidgets('la búsqueda filtra por nombre', (tester) async {
      await _montar(tester, _Fake([_s(1, 'Ana Pérez'), _s(2, 'Luis Soto')]));
      await tester.enterText(find.byType(TextField).first, 'luis');
      await tester.pumpAndSettle();
      expect(find.text('Luis Soto'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsNothing);
    });

    testWidgets('sin pendientes muestra mensaje positivo', (tester) async {
      await _montar(tester, _Fake([]));
      expect(find.textContaining('Estás al día'), findsOneWidget);
    });

    testWidgets('accesible y sin desbordes en móvil', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(
        tester,
        _Fake([_s(1, 'Ana Pérez')]),
        tam: const Size(390, 1200),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      final e = tester.takeException();
      expect(e == null || e.toString().contains('overflowed'), isTrue);
      h.dispose();
    });
  });
}
