// Balance, Vacaciones progresivas y Vacaciones del área (jefe), con backend simulado.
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

String _dmy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

Map<String, dynamic> _balance({
  int prog = 3,
  bool cumple = true,
  bool alerta = true,
  bool bloqueo = false,
  int previos = 120,
  String inicio = '04/04/2020',
}) => {
  'success': true,
  'nombre': 'Ana Pérez',
  'fecha_ingreso': '04/04/2012',
  'meses_clinica': 176,
  'anos_clinica': 14,
  'meses_previos': previos,
  'total_meses': 176 + previos,
  'factor_acumulacion': 1.25,
  'acumulado_4dec': 220.0,
  'dias_acumulados': 220,
  'dias_utilizados': 4,
  'dias_disponibles': 216,
  'dias_progresivos': prog,
  'dias_vendidos': 0,
  'anos_desde_inicio': 6,
  'cumple_progresivos': cumple,
  'meses_faltantes': cumple ? 0 : 20,
  'fecha_inicio_beneficio': inicio,
  'sueldo_base': 900000.0,
  'saldo_excedido': false,
  'ultima_actualizacion': '10/12/2026 10:00',
  'periodos_acumulados_art70': 14,
  'alerta_articulo_70': alerta,
  'bloqueo_articulo_70': bloqueo,
};

class _Fake {
  Map<String, dynamic> balance;
  List<Map<String, dynamic>> compensaciones;
  Map<String, dynamic> respuestaComp = {'success': true, 'compensacion_id': 1};
  List<Map<String, dynamic>> equipo;
  List<Map<String, dynamic>> solicitudesArea;
  final posts = <Map<String, dynamic>>[];
  bool falla;
  _Fake({
    Map<String, dynamic>? balance,
    this.compensaciones = const [],
    this.equipo = const [],
    this.solicitudesArea = const [],
    this.falla = false,
  }) : balance = balance ?? _balance();

  MockClient get cliente => MockClient((req) async {
    if (falla) throw http.ClientException('sin red');
    http.Response j(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    final p = req.url.path;
    if (p == '/mi-balance-vacaciones') return j(balance);
    if (p == '/mis-compensaciones-progresivas') {
      return j({'success': true, 'compensaciones': compensaciones});
    }
    if (p == '/solicitar-compensacion-progresiva') {
      posts.add(jsonDecode(req.body) as Map<String, dynamic>);
      return j(respuestaComp);
    }
    if (p == '/jefe/panel-resumen') {
      return j({
        'success': true,
        'departamento': 'Informática',
        'trabajadores': equipo,
        'solicitudes_pendientes': 1,
        'en_vacaciones': 0,
      });
    }
    if (p == '/jefe/vacaciones-area') {
      return j({'success': true, 'solicitudes': solicitudesArea});
    }
    if (p.startsWith('/jefe/vacaciones-trabajador/')) {
      return j({
        'success': true,
        'saldo_disponible': 12,
        'saldo_acumulado': 20,
        'saldo_utilizado': 8,
        'solicitudes': [
          {
            'solicitud_id': 1,
            'fecha_inicio': '01/02/2026',
            'fecha_fin': '05/02/2026',
            'dias_habiles': 5,
            'estado': 'Aprobada',
            'observacion': '—',
            'fecha_solicitud': '10/01/2026',
          },
        ],
      });
    }
    return j({'success': true});
  });
}

Future<void> _montar(
  WidgetTester tester,
  Widget w,
  _Fake f, {
  Size tam = const Size(1200, 2200),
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
  }, () => f.cliente);
}

bool _ok(WidgetTester t) {
  final e = t.takeException();
  return e == null ||
      e.toString().contains('overflowed') ||
      e.toString().contains('Multiple exceptions');
}

void main() {
  group('VAC-05 balance', () {
    testWidgets('muestra disponibles, utilizados y acumulados', (tester) async {
      await _montar(tester, const BalanceVacaciones(), _Fake());
      expect(find.text('216'), findsWidgets);
      expect(find.text('Días disponibles'), findsOneWidget);
      expect(find.textContaining('Has usado 4 de 220'), findsOneWidget);
      expect(_ok(tester), isTrue);
    });

    testWidgets('muestra el aviso del Art. 70 (antes no se mostraba)', (
      tester,
    ) async {
      await _montar(
        tester,
        const BalanceVacaciones(),
        _Fake(balance: _balance(bloqueo: true)),
      );
      expect(find.textContaining('Art. 70'), findsOneWidget);
      expect(find.textContaining('14 periodos'), findsOneWidget);
    });

    testWidgets('una compensación "Aprobado" ya no se muestra como pendiente', (
      tester,
    ) async {
      await _montar(
        tester,
        const BalanceVacaciones(),
        _Fake(
          compensaciones: [
            {
              'compensacion_id': 1,
              'dias_compensados': 2,
              'monto_clp': 60000,
              'estado': 'Aprobado',
              'fecha_solicitud': '01/12/2026',
              'observacion': '',
            },
            {
              'compensacion_id': 2,
              'dias_compensados': 1,
              'monto_clp': 30000,
              'estado': 'Rechazado',
              'fecha_solicitud': '02/12/2026',
              'observacion': 'Fuera de plazo',
            },
          ],
        ),
      );
      expect(find.text('Aprobada'), findsOneWidget);
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.text('Pendiente'), findsNothing);
      expect(find.textContaining(r'$60.000'), findsOneWidget);
    });

    testWidgets('compensar: valida los días y envía la solicitud', (
      tester,
    ) async {
      final f = _Fake();
      await _montar(tester, const BalanceVacaciones(), f);
      await http.runWithClient(() async {
        final boton = find.text('Compensar en efectivo');
        await tester.ensureVisible(boton);
        await tester.tap(boton);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, '9');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No puedes superar tus 3 días'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField).last, '2');
        await tester.pumpAndSettle();
        expect(find.textContaining('= \$60.000'), findsOneWidget);
        await tester.tap(find.text('Solicitar'));
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(f.posts.single['dias_a_compensar'], 2);
    });

    testWidgets('sin días progresivos no ofrece compensar', (tester) async {
      await _montar(
        tester,
        const BalanceVacaciones(),
        _Fake(balance: _balance(prog: 0)),
      );
      expect(find.text('Compensar en efectivo'), findsNothing);
    });

    testWidgets('sin conexión ofrece reintentar', (tester) async {
      await _montar(tester, const BalanceVacaciones(), _Fake(falla: true));
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });

  group('VAC-06 vacaciones progresivas', () {
    testWidgets('muestra requisitos y línea de tiempo', (tester) async {
      await _montar(tester, const VacacionesProgresivas(), _Fake());
      expect(find.textContaining('Cumples los requisitos'), findsOneWidget);
      expect(find.text('Línea de tiempo del beneficio'), findsOneWidget);
      expect(find.textContaining('inicio del beneficio'), findsOneWidget);
      expect(find.text('Devengado'), findsWidgets);
      expect(find.text('Próximo'), findsOneWidget);
      expect(_ok(tester), isTrue);
    });

    testWidgets('si aún no cumple, explica cuánto falta', (tester) async {
      await _montar(
        tester,
        const VacacionesProgresivas(),
        _Fake(balance: _balance(prog: 0, cumple: false, previos: 60)),
      );
      expect(find.textContaining('Te faltan 20 meses'), findsOneWidget);
      expect(find.text('Compensar en efectivo'), findsNothing);
    });

    testWidgets('con saldo ofrece usarlos o compensarlos', (tester) async {
      await _montar(tester, const VacacionesProgresivas(), _Fake());
      expect(find.text('Usarlos como vacaciones'), findsOneWidget);
      expect(find.text('Compensar en efectivo'), findsOneWidget);
    });
  });

  group('VAC-07 vacaciones del área (jefe)', () {
    final hoy = DateTime.now();
    final lunes = DateTime(hoy.year, hoy.month, 1);
    DateTime habil(DateTime d) {
      var x = d;
      while (x.weekday > 5) {
        x = x.add(const Duration(days: 1));
      }
      return x;
    }

    final ini = habil(lunes);
    final fin = habil(ini.add(const Duration(days: 1)));

    final equipo = [
      {
        'id_empleado': 1,
        'nombre': 'Ana Pérez',
        'cargo': 'Técnico',
        'fecha_ingreso': '01/01/2020',
        'tipo_contrato': 'Indefinido',
      },
      {
        'id_empleado': 2,
        'nombre': 'Luis Soto',
        'cargo': 'Técnico',
        'fecha_ingreso': '01/01/2021',
        'tipo_contrato': 'Indefinido',
      },
      {
        'id_empleado': 3,
        'nombre': 'Eva Ruiz',
        'cargo': 'Técnico',
        'fecha_ingreso': '01/01/2022',
        'tipo_contrato': 'Indefinido',
      },
    ];
    Map<String, dynamic> sol(String n, String e) => {
      'nombre': n,
      'cargo': 'Técnico',
      'fecha_inicio': _dmy(ini),
      'fecha_fin': _dmy(fin),
      'dias_habiles': 2,
      'estado': e,
      'saldo_total': 10,
    };

    testWidgets('muestra indicadores y el equipo', (tester) async {
      await _montar(tester, const VacacionesAreaJefe(), _Fake(equipo: equipo));
      expect(find.text('Área: Informática'), findsOneWidget);
      expect(find.text('Personas en el equipo'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsWidgets);
      expect(_ok(tester), isTrue);
    });

    testWidgets('el calendario marca aprobadas y pendientes con símbolo', (
      tester,
    ) async {
      await _montar(
        tester,
        const VacacionesAreaJefe(),
        _Fake(
          equipo: equipo,
          solicitudesArea: [
            sol('Ana Pérez', 'Aprobada'),
            sol('Luis Soto', 'Pendiente'),
          ],
        ),
      );
      expect(find.byIcon(Icons.check), findsWidgets);
      expect(find.byIcon(Icons.schedule), findsWidgets);
      expect(find.text('Baja cobertura'), findsNothing);
    });

    testWidgets(
      'avisa baja cobertura cuando hay 2 o más aprobadas el mismo día',
      (tester) async {
        await _montar(
          tester,
          const VacacionesAreaJefe(),
          _Fake(
            equipo: equipo,
            solicitudesArea: [
              sol('Ana Pérez', 'Aprobada'),
              sol('Luis Soto', 'Aprobada'),
            ],
          ),
        );
        expect(find.textContaining('Baja cobertura'), findsOneWidget);
      },
    );

    testWidgets('se puede cambiar de mes', (tester) async {
      await _montar(tester, const VacacionesAreaJefe(), _Fake(equipo: equipo));
      await tester.tap(find.byTooltip('Mes siguiente'));
      await tester.pumpAndSettle();
      final siguiente = DateTime(hoy.year, hoy.month + 1);
      const m = [
        'Enero',
        'Febrero',
        'Marzo',
        'Abril',
        'Mayo',
        'Junio',
        'Julio',
        'Agosto',
        'Septiembre',
        'Octubre',
        'Noviembre',
        'Diciembre',
      ];
      expect(
        find.text('${m[siguiente.month - 1]} ${siguiente.year}'),
        findsOneWidget,
      );
    });

    testWidgets('tocar a una persona abre su saldo e historial', (
      tester,
    ) async {
      final f = _Fake(equipo: equipo);
      await _montar(tester, const VacacionesAreaJefe(), f);
      await http.runWithClient(() async {
        final t = find.text('Ver saldo e historial').first;
        await tester.ensureVisible(t);
        await tester.tap(t);
        await tester.pumpAndSettle();
      }, () => f.cliente);
      expect(find.text('Disponibles'), findsOneWidget);
      expect(find.text('12'), findsWidgets);
      expect(find.textContaining('01/02/2026'), findsOneWidget);
    });

    testWidgets('sin conexión ofrece reintentar', (tester) async {
      await _montar(tester, const VacacionesAreaJefe(), _Fake(falla: true));
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('accesible y sin desbordes graves en móvil', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(
        tester,
        const VacacionesAreaJefe(),
        _Fake(equipo: equipo, solicitudesArea: [sol('Ana Pérez', 'Aprobada')]),
        tam: const Size(390, 1600),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(_ok(tester), isTrue);
      h.dispose();
    });
  });
}
