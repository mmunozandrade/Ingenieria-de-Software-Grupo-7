// Pantallas de liquidaciones: "Mis liquidaciones", "Mi desglose" y el hub de RR. HH.
import 'dart:convert';

import 'package:aconcagua/screens/ADMIN/liquidaciones.dart';
import 'package:aconcagua/screens/USUARIO/descargaLiquidacion.dart';
import 'package:aconcagua/screens/USUARIO/miDesgloseLiquidacion.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _liq(
  int id,
  String periodo,
  String cod, {
  bool disp = true,
}) => {
  'id': id,
  'nombre_archivo': 'liq_$cod.pdf',
  'periodo': periodo,
  'periodo_codigo': cod,
  'tamano_kb': 42.5,
  'fecha_subida': '05/11/2026',
  'codigo_verificacion': 'ABC123XYZ$id',
  'disponible': disp,
};

Map<String, dynamic> _desglose() => {
  'success': true,
  'nombre': 'Ana Pérez',
  'periodo': '10/2026',
  'rut': '11.111.111-1',
  'cargo': 'Técnico',
  'fecha_ingreso': '01/01/2020',
  'sueldo_base_completo': 900000,
  'items': {
    'sueldo_base': 900000,
    'bonos_imponibles': 0,
    'movilizacion_colacion': 0,
    'bonos_no_imponibles_otros': 0,
    'horas_extras': 0,
    'excedente_no_imponible': 0,
    'gratificacion': 0,
    'descuento_atraso': 0,
    'descuento_afp': 103000,
    'descuento_salud': 63000,
    'descuento_afc': 5400,
    'impuesto_unico': 0,
    'descuento_prestamo': 0,
    'descuento_anticipo': 0,
  },
  'descripciones': <String, dynamic>{},
  'detalle_haberes': <String, dynamic>{},
  'info_conceptos': <String, dynamic>{},
  'total_haberes': 900000,
  'total_descuentos': 171400,
  'liquido_a_pagar': 728600,
};

class _Fake {
  List<Map<String, dynamic>> liquidaciones;
  bool falla;
  int alertas;
  bool desgloseOk;
  final peticiones = <Uri>[];
  _Fake({
    this.liquidaciones = const [],
    this.falla = false,
    this.alertas = 4,
    this.desgloseOk = true,
  });

  MockClient get cliente => MockClient((req) async {
    if (falla) throw http.ClientException('sin red');
    peticiones.add(req.url);
    http.Response j(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final p = req.url.path;
    if (p == '/mi-ficha') {
      return j({
        'success': true,
        'nombre_completo': 'Ana Pérez Soto',
        'rut': '11.111.111-1',
        'cargo': 'Técnico',
      });
    }
    if (p == '/mis-liquidaciones') {
      return j({'success': true, 'liquidaciones': liquidaciones});
    }
    if (p.startsWith('/descargar-liquidacion/')) {
      return http.Response(
        '%PDF-1.4',
        200,
        headers: {'content-type': 'application/pdf'},
      );
    }
    if (p == '/mi-desglose-liquidacion') {
      return desgloseOk
          ? j(_desglose())
          : j({
              'success': false,
              'mensaje':
                  'La liquidación no se encuentra disponible por el momento.',
            });
    }
    if (p == '/admin/alertas-pre-cierre') {
      return j({
        'success': true,
        'periodo': req.url.queryParameters['periodo'],
        'total_alertas': alertas,
        'alertas': List.filled(alertas, {}),
      });
    }
    return j({'success': true});
  });
}

Future<void> _montar(
  WidgetTester tester,
  Widget w,
  _Fake f, {
  Size tam = const Size(1100, 2000),
  String rol = 'usuario',
}) async {
  SharedPreferences.setMockInitialValues({'access_token': 'jwt', 'rol': rol});
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await http.runWithClient(() async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.claro, home: w));
    await tester.pumpAndSettle();
  }, () => f.cliente);
}

bool _ok(WidgetTester t) {
  final e = t.takeException();
  return e == null ||
      e.toString().contains('overflowed') ||
      e.toString().contains('Multiple exceptions');
}

void main() {
  final lista = [
    _liq(3, 'Octubre 2026', '202610'),
    _liq(2, 'Septiembre 2026', '202609', disp: false),
    _liq(1, 'Diciembre 2025', '202512'),
  ];

  group('LIQ-01 mis liquidaciones (trabajador)', () {
    testWidgets('lista agrupada por año con perfil y códigos', (tester) async {
      await _montar(
        tester,
        const DescargaLiquidacion(),
        _Fake(liquidaciones: lista),
      );
      expect(find.text('Ana Pérez Soto'), findsOneWidget);
      expect(find.text('Octubre 2026'), findsOneWidget);
      expect(find.text('Diciembre 2025'), findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('2025'), findsOneWidget);
      expect(find.textContaining('ABC123XYZ3'), findsOneWidget);
      expect(_ok(tester), isTrue);
    });

    testWidgets(
      'el filtro por año y mes funciona con el periodo "Octubre 2026" (antes no mostraba nada)',
      (tester) async {
        await _montar(
          tester,
          const DescargaLiquidacion(),
          _Fake(liquidaciones: lista),
        );
        await tester.tap(find.byType(DropdownButtonFormField<int>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('2026').last);
        await tester.pumpAndSettle();
        expect(find.text('Octubre 2026'), findsOneWidget);
        expect(find.text('Diciembre 2025'), findsNothing);
        expect(find.text('2 liquidaciones'), findsOneWidget);
        await tester.tap(find.byType(DropdownButtonFormField<int>).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Octubre').last);
        await tester.pumpAndSettle();
        expect(find.text('1 liquidación'), findsOneWidget);
        expect(find.text('Quitar filtros'), findsOneWidget);
      },
    );

    testWidgets(
      'una liquidación no disponible se marca y no se puede descargar',
      (tester) async {
        await _montar(
          tester,
          const DescargaLiquidacion(),
          _Fake(liquidaciones: lista),
        );
        expect(find.text('No disponible'), findsOneWidget);
        final botones = tester
            .widgetList<FilledButton>(
              find.widgetWithText(FilledButton, 'Descargar'),
            )
            .toList();
        expect(botones.where((b) => b.onPressed == null), hasLength(1));
      },
    );

    testWidgets('descargar pide el PDF al servidor', (tester) async {
      final f = _Fake(liquidaciones: lista);
      await _montar(tester, const DescargaLiquidacion(), f);
      await http.runWithClient(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Descargar').first);
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(
        f.peticiones.any((u) => u.path == '/descargar-liquidacion/3'),
        isTrue,
      );
      expect(find.textContaining('descargada'), findsOneWidget);
    });

    testWidgets('sin liquidaciones lo explica', (tester) async {
      await _montar(tester, const DescargaLiquidacion(), _Fake());
      expect(
        find.text('Aún no tienes liquidaciones publicadas'),
        findsOneWidget,
      );
    });

    testWidgets('sin conexión ofrece reintentar', (tester) async {
      await _montar(tester, const DescargaLiquidacion(), _Fake(falla: true));
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('accesible y sin desbordes graves en móvil', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(
        tester,
        const DescargaLiquidacion(),
        _Fake(liquidaciones: lista),
        tam: const Size(390, 1800),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(_ok(tester), isTrue);
      h.dispose();
    });
  });

  group('LIQ-02 mi desglose (trabajador)', () {
    testWidgets('muestra líquido, haberes y descuentos del mes', (
      tester,
    ) async {
      await _montar(
        tester,
        const MiDesgloseLiquidacionScreen(mesInicial: 10, anioInicial: 2026),
        _Fake(),
      );
      expect(find.text('Líquido a pagar'), findsOneWidget);
      expect(find.text('\$728.600'), findsWidgets);
      expect(find.text('\$900.000'), findsWidgets);
      expect(find.text('\$171.400'), findsWidgets);
      expect(_ok(tester), isTrue);
    });

    testWidgets('consulta el periodo recibido y las flechas cambian de mes', (
      tester,
    ) async {
      final f = _Fake();
      await _montar(
        tester,
        const MiDesgloseLiquidacionScreen(mesInicial: 10, anioInicial: 2026),
        f,
      );
      expect(f.peticiones.last.queryParameters['periodo'], '10/2026');
      await http.runWithClient(() async {
        await tester.tap(find.byTooltip('Mes anterior'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.peticiones.last.queryParameters['periodo'], '09/2026');
    });

    testWidgets(
      'sin liquidación en el mes lo explica con el mensaje del servidor',
      (tester) async {
        await _montar(
          tester,
          const MiDesgloseLiquidacionScreen(mesInicial: 10, anioInicial: 2026),
          _Fake(desgloseOk: false),
        );
        expect(
          find.textContaining('No hay desglose para Octubre 2026'),
          findsOneWidget,
        );
        expect(
          find.textContaining('no se encuentra disponible'),
          findsOneWidget,
        );
      },
    );

    testWidgets('no permite avanzar más allá del mes actual', (tester) async {
      final h = DateTime.now();
      await _montar(
        tester,
        MiDesgloseLiquidacionScreen(mesInicial: h.month, anioInicial: h.year),
        _Fake(),
      );
      final sig = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right),
      );
      expect(sig.onPressed, isNull);
    });
  });

  group('LIQ-03 hub de liquidaciones (RR. HH.)', () {
    testWidgets('muestra los 4 pasos y todos sus accesos', (tester) async {
      await _montar(tester, const LiquidacionesScreen(), _Fake(), rol: 'admin');
      for (final t in [
        'Paso 1 · Revisa las alertas',
        'Paso 2 · Calcula las liquidaciones',
        'Paso 3 · Genera los informes',
        'Paso 4 · Publica los archivos',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      for (final t in [
        'Alertas pre-cierre',
        'Liquidación de planilla',
        'Liquidación de honorarios',
        'Informe de remuneraciones',
        'Consolidado de remuneraciones',
        'Consolidado de costos',
        'Carga de archivos',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(_ok(tester), isTrue);
    });

    testWidgets('el estado del periodo muestra las alertas pendientes', (
      tester,
    ) async {
      await _montar(
        tester,
        const LiquidacionesScreen(),
        _Fake(alertas: 4),
        rol: 'admin',
      );
      expect(find.textContaining('4 alertas pendientes'), findsOneWidget);
      expect(find.text('4 por revisar'), findsOneWidget);
    });

    testWidgets('sin alertas indica que se puede cerrar', (tester) async {
      await _montar(
        tester,
        const LiquidacionesScreen(),
        _Fake(alertas: 0),
        rol: 'admin',
      );
      expect(
        find.textContaining('se puede proceder con el cierre'),
        findsOneWidget,
      );
      expect(find.text('Sin alertas'), findsOneWidget);
    });

    testWidgets('cambiar de mes vuelve a consultar el periodo', (tester) async {
      final f = _Fake();
      await _montar(tester, const LiquidacionesScreen(), f, rol: 'admin');
      await http.runWithClient(() async {
        await tester.tap(find.byTooltip('Mes anterior'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      final ahora = DateTime.now();
      final ant = DateTime(ahora.year, ahora.month - 1);
      expect(
        f.peticiones.last.queryParameters['periodo'],
        '${ant.month.toString().padLeft(2, '0')}/${ant.year}',
      );
    });

    testWidgets('si no se puede consultar el estado, igual deja trabajar', (
      tester,
    ) async {
      await _montar(
        tester,
        const LiquidacionesScreen(),
        _Fake(falla: true),
        rol: 'admin',
      );
      expect(
        find.textContaining('No se pudo consultar el estado'),
        findsOneWidget,
      );
      expect(find.text('Liquidación de planilla'), findsOneWidget);
    });

    testWidgets('accesible y sin desbordes graves en móvil', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(
        tester,
        const LiquidacionesScreen(),
        _Fake(),
        tam: const Size(390, 2400),
        rol: 'admin',
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(_ok(tester), isTrue);
      h.dispose();
    });
  });
}
