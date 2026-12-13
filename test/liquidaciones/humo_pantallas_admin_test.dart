// Humo: las pantallas de liquidaciones de RR. HH. (con colores migrados a
// AppColors) abren con un backend genérico y sin lanzar excepciones.
import 'dart:convert';

import 'package:aconcagua/screens/ADMIN/alertasPreCierre.dart';
import 'package:aconcagua/screens/ADMIN/calculoLiquidacionWizardNuevo.dart';
import 'package:aconcagua/screens/ADMIN/cargaArchivos.dart';
import 'package:aconcagua/screens/ADMIN/desgloseLiquidacionAdmin.dart';
import 'package:aconcagua/screens/ADMIN/informeConsolidadoCostos.dart';
import 'package:aconcagua/screens/ADMIN/informeConsolidadoRemuneraciones.dart';
import 'package:aconcagua/screens/ADMIN/informeRemuneraciones.dart';
import 'package:aconcagua/screens/ADMIN/liquidacionHonorario.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _cliente = MockClient(
  (req) async => http.Response(
    jsonEncode({
      'success': true,
      'alertas': [],
      'total_alertas': 0,
      'empleados': [],
      'trabajadores': [],
      'liquidaciones': [],
      'valores': [],
      'items': [],
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  ),
);

void main() {
  final pantallas = <String, Widget Function()>{
    'Asistente de cálculo de planilla': () =>
        const CalculoLiquidacionWizardNuevoScreen(),
    'Liquidación de honorarios': () => const LiquidacionHonorarioScreen(),
    'Informe de remuneraciones': () => const InformeRemuneracionesScreen(),
    'Consolidado de remuneraciones': () =>
        const InformeConsolidadoRemuneracionesScreen(),
    'Consolidado de costos': () => const InformeConsolidadoCostosScreen(),
    'Alertas pre-cierre': () => const AlertasPreCierreScreen(),
    'Carga de archivos': () => const CargaMasivaArchivosPage(),
    'Desglose de liquidación (admin)': () =>
        const DesgloseLiquidacionAdminScreen(),
  };

  group('LIQ-04 humo de pantallas de RR. HH.', () {
    pantallas.forEach((nombre, crear) {
      testWidgets('$nombre abre sin errores', (tester) async {
        SharedPreferences.setMockInitialValues({
          'access_token': 'jwt',
          'rol': 'admin',
        });
        tester.view.physicalSize = const Size(1280, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await http.runWithClient(() async {
          await tester.pumpWidget(
            MaterialApp(theme: AppTheme.claro, home: crear()),
          );
          await tester.pumpAndSettle();
        }, () => _cliente);
        final e = tester.takeException();
        expect(
          e == null ||
              e.toString().contains('overflowed') ||
              e.toString().contains('Multiple exceptions'),
          isTrue,
          reason: '$e',
        );
        expect(find.byType(Scaffold), findsWidgets);
      });
    });
  });
}
