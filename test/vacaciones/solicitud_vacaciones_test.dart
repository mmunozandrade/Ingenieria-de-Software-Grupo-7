// Pantalla "Solicitar vacaciones" (calendario visual) con backend simulado.
import 'dart:convert';

import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _meses = [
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
const _respaldo = [
  '2026-01-01',
  '2026-04-03',
  '2026-04-04',
  '2026-05-01',
  '2026-05-21',
  '2026-06-22',
  '2026-06-29',
  '2026-07-16',
  '2026-08-15',
  '2026-09-18',
  '2026-09-19',
  '2026-10-12',
  '2026-10-31',
  '2026-11-01',
  '2026-12-08',
  '2026-12-25',
];

String _k(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _dmy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Lunes (>= hoy + 14 días) cuya semana lun-vie no tiene feriados del respaldo.
DateTime _lunes({int desplazarSemanas = 0}) {
  var d = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 14));
  d = d.subtract(Duration(days: d.weekday - 1));
  d = d.add(Duration(days: 7 * desplazarSemanas));
  while (true) {
    final hayFeriado = List.generate(
      7,
      (i) => _k(d.add(Duration(days: i))),
    ).any(_respaldo.contains);
    if (!hayFeriado) return d;
    d = d.add(const Duration(days: 7));
  }
}

class _Fake {
  int disponibles;
  int progresivos;
  List<Map<String, dynamic>> solicitudes;
  Map<String, dynamic> respuestaPost;
  bool falla;
  final posts = <Map<String, dynamic>>[];
  _Fake({
    this.disponibles = 15,
    this.progresivos = 0,
    this.solicitudes = const [],
    this.respuestaPost = const {'success': true, 'dias_habiles': 5},
    this.falla = false,
  });

  MockClient get cliente => MockClient((req) async {
    if (falla) throw http.ClientException('sin red');
    http.Response j(Object o) => http.Response(
      jsonEncode(o),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    switch (req.url.path) {
      case '/mi-balance-vacaciones':
        return j({
          'success': true,
          'dias_disponibles': disponibles,
          'dias_progresivos': progresivos,
        });
      case '/mis-solicitudes-vacaciones':
        return j({'success': true, 'solicitudes': solicitudes});
      case '/feriados':
        return j({'success': true, 'feriados': []});
      case '/solicitar-vacaciones':
        posts.add(jsonDecode(req.body) as Map<String, dynamic>);
        return j(respuestaPost);
    }
    return j({'success': true});
  });
}

Future<void> _montar(
  WidgetTester tester,
  _Fake f, {
  Size tam = const Size(1280, 1000),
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
      MaterialApp(theme: AppTheme.claro, home: const SolicitudVacaciones()),
    );
    await tester.pumpAndSettle();
  }, () => f.cliente);
}

Future<void> _irAlMes(WidgetTester tester, DateTime d) async {
  final objetivo = '${_meses[d.month - 1]} ${d.year}';
  for (var i = 0; i < 14 && find.text(objetivo).evaluate().isEmpty; i++) {
    await tester.tap(find.byTooltip('Mes siguiente'));
    await tester.pumpAndSettle();
  }
}

Future<void> _tocar(WidgetTester tester, DateTime d) async {
  await _irAlMes(tester, d);
  final celda = find.descendant(
    of: find.byType(GridView),
    matching: find.text('${d.day}'),
  );
  await tester.ensureVisible(celda.first);
  await tester.tap(celda.first);
  await tester.pumpAndSettle();
}

Future<void> _enviarConClic(WidgetTester tester, _Fake f) async {
  await http.runWithClient(() async {
    final b = find.text('Enviar solicitud');
    await tester.ensureVisible(b);
    await tester.tap(b);
    await tester.pumpAndSettle();
  }, () => f.cliente);
}

void main() {
  group('VAC-01 solicitar vacaciones', () {
    testWidgets('muestra los saldos y el calendario', (tester) async {
      await _montar(tester, _Fake(disponibles: 15, progresivos: 4));
      expect(find.text('Solicitar vacaciones'), findsOneWidget);
      expect(find.text('15'), findsWidgets);
      expect(find.text('4'), findsWidgets);
      expect(find.text('1. Elige tus fechas'), findsOneWidget);
      expect(find.byTooltip('Mes siguiente'), findsOneWidget);
    });

    testWidgets(
      'una semana lunes a viernes = 5 días hábiles y envía el pedido correcto',
      (tester) async {
        final f = _Fake();
        await _montar(tester, f);
        final lu = _lunes();
        await _tocar(tester, lu);
        await _tocar(tester, lu.add(const Duration(days: 4)));
        expect(find.text('5'), findsWidgets);
        expect(find.text('10'), findsWidgets); // 15 - 5
        await _enviarConClic(tester, f);
        expect(f.posts, hasLength(1));
        expect(f.posts.first['fecha_inicio'], _k(lu));
        expect(f.posts.first['fecha_fin'], _k(lu.add(const Duration(days: 4))));
        expect(f.posts.first['tipo_dias'], 'normal');
        expect(f.posts.first['dias_habiles'], 5);
        expect(find.textContaining('Solicitud enviada'), findsOneWidget);
      },
    );

    testWidgets('los fines de semana no se descuentan', (tester) async {
      await _montar(tester, _Fake());
      final lu = _lunes();
      await _tocar(tester, lu);
      await _tocar(tester, lu.add(const Duration(days: 6))); // hasta el domingo
      expect(find.text('7'), findsWidgets); // corridos
      expect(find.textContaining('no se descuentan (2)'), findsOneWidget);
    });

    testWidgets('no se puede empezar en fin de semana', (tester) async {
      await _montar(tester, _Fake());
      final sab = _lunes().add(const Duration(days: 5));
      await _tocar(tester, sab);
      expect(find.textContaining('primer día debe ser hábil'), findsOneWidget);
    });

    testWidgets('no deja pedir más días que el saldo', (tester) async {
      final f = _Fake(disponibles: 3);
      await _montar(tester, f);
      final lu = _lunes();
      await _tocar(tester, lu);
      await _tocar(tester, lu.add(const Duration(days: 4)));
      expect(find.textContaining('solo tienes 3'), findsOneWidget);
      final boton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Enviar solicitud'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(boton.onPressed, isNull);
      expect(f.posts, isEmpty);
    });

    testWidgets('las solicitudes pendientes reservan saldo', (tester) async {
      final lu = _lunes(desplazarSemanas: 6);
      final f = _Fake(
        disponibles: 10,
        solicitudes: [
          {
            'estado': 'Pendiente',
            'fecha_inicio': _dmy(lu),
            'fecha_fin': _dmy(lu.add(const Duration(days: 4))),
            'dias_habiles': 5,
            'tipo_dias': 'normal',
          },
        ],
      );
      await _montar(tester, f);
      expect(find.textContaining('5 reservados'), findsOneWidget);
    });

    testWidgets('no permite cruzar una solicitud existente', (tester) async {
      final lu = _lunes();
      final martes = lu.add(const Duration(days: 1));
      final f = _Fake(
        solicitudes: [
          {
            'estado': 'Aprobada',
            'fecha_inicio': _dmy(martes),
            'fecha_fin': _dmy(martes),
            'dias_habiles': 1,
            'tipo_dias': 'normal',
          },
        ],
      );
      await _montar(tester, f);
      await _tocar(tester, lu);
      await _tocar(tester, lu.add(const Duration(days: 3)));
      expect(find.textContaining('se cruza con una solicitud'), findsOneWidget);
      expect(find.text('Enviar solicitud'), findsOneWidget);
    });

    testWidgets('muestra el mensaje del servidor cuando rechaza', (
      tester,
    ) async {
      final f = _Fake(
        respuestaPost: {
          'success': false,
          'mensaje':
              'Ya tienes una solicitud pendiente que se cruza con estas fechas',
        },
      );
      await _montar(tester, f);
      final lu = _lunes();
      await _tocar(tester, lu);
      await _tocar(tester, lu.add(const Duration(days: 1)));
      await _enviarConClic(tester, f);
      expect(find.textContaining('se cruza con estas fechas'), findsOneWidget);
    });

    testWidgets('sin saldo progresivo no se puede elegir ese tipo', (
      tester,
    ) async {
      await _montar(tester, _Fake(progresivos: 0));
      final seg = tester.widget<SegmentedButton<String>>(
        find.byType(SegmentedButton<String>),
      );
      expect(
        seg.segments.firstWhere((s) => s.value == 'progresivo').enabled,
        isFalse,
      );
    });

    testWidgets('si falla la carga ofrece reintentar', (tester) async {
      await _montar(tester, _Fake(falla: true));
      expect(find.textContaining('No se pudo conectar'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('accesible: etiquetas y áreas táctiles', (tester) async {
      final h = tester.ensureSemantics();
      await _montar(tester, _Fake(), tam: const Size(900, 1400));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();
    });

    testWidgets('en móvil no desborda', (tester) async {
      await _montar(tester, _Fake(), tam: const Size(390, 844));
      final e = tester.takeException();
      expect(e == null || e.toString().contains('overflowed'), isTrue);
      expect(find.text('1. Elige tus fechas'), findsOneWidget);
    });
  });
}
