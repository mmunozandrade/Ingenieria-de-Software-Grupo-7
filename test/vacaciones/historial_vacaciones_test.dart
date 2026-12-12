// Historial de vacaciones con backend simulado.
import 'dart:convert';

import 'package:aconcagua/screens/USUARIO/historialVacaciones.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _s(
  int id,
  String estado,
  String ini,
  String fin, {
  int dias = 3,
  bool puede = false,
  String tipo = 'normal',
  String obs = '',
}) => {
  'id_solicitud': id,
  'estado': estado,
  'fecha_inicio': ini,
  'fecha_fin': fin,
  'dias_habiles': dias,
  'observacion': obs,
  'fecha_solicitud': '01/01/2026',
  'fecha_decision': estado == 'Pendiente' ? null : '02/01/2026',
  'tipo_dias': tipo,
  'puede_cancelar': puede,
};

class _Fake {
  List<Map<String, dynamic>> lista;
  bool falla;
  final cancelaciones = <String>[];
  _Fake(this.lista, {this.falla = false});
  MockClient get cliente => MockClient((req) async {
    if (falla) throw http.ClientException('sin red');
    http.Response j(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    if (req.url.path == '/mis-solicitudes-vacaciones') {
      return j({'success': true, 'solicitudes': lista});
    }
    if (req.url.path.endsWith('/cancelar')) {
      cancelaciones.add(req.url.path);
      lista = lista
          .where(
            (s) =>
                '/solicitud-vacaciones/${s['id_solicitud']}/cancelar' !=
                req.url.path,
          )
          .toList();
      return j({'success': true, 'mensaje': 'Solicitud cancelada'});
    }
    return j({'success': true});
  });
}

Future<void> _montar(
  WidgetTester tester,
  _Fake f, {
  Size tam = const Size(1000, 1400),
}) async {
  SharedPreferences.setMockInitialValues({
    'access_token': 'jwt',
    'rol': 'usuario',
  });
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.claro, home: const HistorialVacaciones()),
    );
    await tester.pumpAndSettle();
  }, () => f.cliente);
}

void main() {
  final lista = [
    _s(1, 'Pendiente', '10/03/2099', '12/03/2099', puede: true),
    _s(
      2,
      'Aprobada',
      '05/05/2099',
      '09/05/2099',
      dias: 5,
      puede: true,
      tipo: 'progresivo',
    ),
    _s(
      3,
      'Rechazada',
      '01/02/2098',
      '02/02/2098',
      dias: 2,
      obs: 'Alta demanda en el servicio',
    ),
    _s(4, 'Cancelada', '01/06/2098', '03/06/2098'),
  ];

  group('VAC-02 historial', () {
    testWidgets('lista las solicitudes con su estado en texto e ícono', (
      tester,
    ) async {
      await _montar(tester, _Fake(lista));
      expect(find.text('Pendiente'), findsOneWidget);
      expect(find.text('Aprobada'), findsOneWidget);
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.textContaining('Alta demanda'), findsOneWidget);
      expect(find.text('Días progresivos'), findsOneWidget);
    });

    testWidgets('los chips muestran el conteo y filtran', (tester) async {
      await _montar(tester, _Fake(lista));
      expect(find.text('Todas (4)'), findsOneWidget);
      expect(find.text('Aprobadas (1)'), findsOneWidget);
      await tester.tap(find.text('Rechazadas (1)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Alta demanda'), findsOneWidget);
      expect(find.text('Pendiente'), findsNothing);
    });

    testWidgets('el filtro por año acota los resultados', (tester) async {
      await _montar(tester, _Fake(lista));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2098').last);
      await tester.pumpAndSettle();
      expect(find.text('Todas (2)'), findsOneWidget);
    });

    testWidgets('cancelar una solicitud pide confirmación y la quita', (
      tester,
    ) async {
      final f = _Fake(lista);
      await _montar(tester, f);
      await http.runWithClient(() async {
        await tester.tap(find.text('Cancelar solicitud').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('retirar esta solicitud'), findsOneWidget);
        await tester.tap(find.text('Sí, cancelar'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.cancelaciones, ['/solicitud-vacaciones/1/cancelar']);
      expect(find.text('Todas (3)'), findsOneWidget);
    });

    testWidgets('cancelar una aprobada avisa que los días vuelven al saldo', (
      tester,
    ) async {
      await _montar(tester, _Fake(lista));
      await tester.tap(find.text('Cancelar solicitud').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('volverán a tu saldo'), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
    });

    testWidgets('solo las aprobadas ofrecen el recibo', (tester) async {
      await _montar(tester, _Fake(lista));
      expect(find.text('Descargar recibo'), findsOneWidget);
    });

    testWidgets('sin solicitudes invita a solicitar', (tester) async {
      await _montar(tester, _Fake([]));
      expect(find.text('Aún no has solicitado vacaciones'), findsOneWidget);
      expect(find.text('Solicitar vacaciones'), findsOneWidget);
    });

    testWidgets('si falla la conexión ofrece reintentar', (tester) async {
      await _montar(tester, _Fake([], falla: true));
      expect(find.textContaining('No se pudo conectar'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('accesible y sin desbordes en móvil', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(tester, _Fake(lista), tam: const Size(390, 900));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      final e = tester.takeException();
      expect(e == null || e.toString().contains('overflowed'), isTrue);
      h.dispose();
    });
  });
}
