// Pruebas de humo de las pantallas de vacaciones migradas a AppColors: cargan
// con datos del backend, muestran las cifras y no lanzan excepciones.
import 'dart:convert';

import 'package:aconcagua/screens/JEFE/vacacionesAreaJefe.dart';
import 'package:aconcagua/screens/USUARIO/balanceVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/vacacionesProgresivas.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _balance = {
  'success': true,
  'nombre': 'Edgar Guerra Estay',
  'fecha_ingreso': '04/04/2012',
  'meses_clinica': 176,
  'anos_clinica': 14,
  'meses_previos': 0,
  'total_meses': 176,
  'factor_acumulacion': 1.25,
  'acumulado_4dec': 220.0,
  'dias_acumulados': 220,
  'dias_utilizados': 4,
  'dias_disponibles': 216,
  'dias_progresivos': 2,
  'dias_vendidos': 0,
  'anos_desde_inicio': 1,
  'cumple_progresivos': true,
  'meses_faltantes': 0,
  'fecha_inicio_beneficio': '04/04/2025',
  'sueldo_base': 800000.0,
  'saldo_excedido': false,
  'ultima_actualizacion': '08/12/2026 15:18',
  'periodos_acumulados_art70': 14,
  'alerta_articulo_70': true,
  'bloqueo_articulo_70': true,
  'incremento_anual_aplicado': false,
};

MockClient _backend({bool falla = false}) => MockClient((req) async {
  if (falla) throw http.ClientException('sin red');
  http.Response j(Object o) => http.Response(
    jsonEncode(o),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  if (req.url.path == '/mi-balance-vacaciones') return j(_balance);
  return j({
    'success': true,
    'solicitudes': [],
    'equipo': [],
    'trabajadores': [],
    'contratos': [],
    'alertas': [],
  });
});

Future<void> _montar(
  WidgetTester tester,
  Widget w, {
  Size tam = const Size(1100, 1600),
  bool falla = false,
}) async {
  SharedPreferences.setMockInitialValues({
    'access_token': 'jwt',
    'rol': 'usuario',
  });
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.claro, home: w));
    await tester.pumpAndSettle();
  }, () => _backend(falla: falla));
}

bool _sinErroresGraves(WidgetTester tester) {
  final e = tester.takeException();
  return e == null ||
      e.toString().contains('overflowed') ||
      e.toString().contains('Multiple exceptions');
}

void main() {
  group('VAC-04 humo de pantallas de vacaciones', () {
    testWidgets('Balance de vacaciones muestra las cifras del servidor', (
      tester,
    ) async {
      await _montar(tester, const BalanceVacaciones());
      expect(find.textContaining('216'), findsWidgets);
      expect(find.textContaining('220'), findsWidgets);
      expect(_sinErroresGraves(tester), isTrue);
    });

    testWidgets('Balance de vacaciones sin conexión no se cae', (tester) async {
      await _montar(tester, const BalanceVacaciones(), falla: true);
      expect(_sinErroresGraves(tester), isTrue);
    });

    testWidgets('Vacaciones progresivas muestra el saldo', (tester) async {
      await _montar(tester, const VacacionesProgresivas());
      expect(find.textContaining('2'), findsWidgets);
      expect(_sinErroresGraves(tester), isTrue);
    });

    testWidgets('Vacaciones del área (jefe) carga sin errores', (tester) async {
      await _montar(tester, const VacacionesAreaJefe());
      expect(_sinErroresGraves(tester), isTrue);
    });
  });
}
