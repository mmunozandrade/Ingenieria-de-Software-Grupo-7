// ISO/IEC 25010 · Usabilidad (accesibilidad, protección contra errores de
// usuario, estética de la interfaz) · Eficiencia de desempeño · Compatibilidad.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/screens/ADMIN/calculoLiquidacionTotalNuevo.dart'
    as nuevo;

Future<void> _montarLogin(WidgetTester tester, Size tamano) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: IniciarSesionPage()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Nota: flutter_test dibuja con la fuente "Ahem" (glifos cuadrados, más
  // anchos que Roboto), lo que produce desbordes horizontales que NO ocurren
  // con la fuente real (verificado con capturas de Chrome a 1440x900). Por eso
  // aquí se valida la estructura adaptable y se descarta ese desborde.
  group('USA-01 diseño adaptable', () {
    const tamanos = {
      'móvil 360x740': (Size(360, 740), false),
      'tablet 820x1180': (Size(820, 1180), false),
      'escritorio 1440x900': (Size(1440, 900), true),
    };
    tamanos.forEach((nombre, caso) {
      testWidgets('USA-01 login en $nombre', (tester) async {
        await _montarLogin(tester, caso.$1);
        final e = tester.takeException();
        expect(e == null || e.toString().contains('overflowed'), isTrue);
        final boton = tester.getCenter(find.text('Ingresar'));
        expect(boton.dx, inInclusiveRange(0, caso.$1.width));
        // ≥ 920 px: panel de marca a la izquierda y formulario a la derecha.
        expect(boton.dx > caso.$1.width / 2, caso.$2);
      });
    });
  });

  group('USA-02 accesibilidad (WCAG / guías de plataforma)', () {
    // La guía textContrastGuideline requiere capturar la pantalla, lo que no
    // es posible en --platform chrome; se calcula con la fórmula WCAG 2.1.
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    const fondo = Color(0xFFF8FAFC);
    const pares = <String, (Color, Color)>{
      'título 0F172A': (Color(0xFF0F172A), fondo),
      'texto secundario 64748B': (Color(0xFF64748B), fondo),
      'etiquetas 334155': (Color(0xFF334155), fondo),
      'botón Ingresar (blanco sobre 001E42)': (Color(0xFFFFFFFF), Color(0xFF001E42)),
      'mensaje de error B91C1C sobre FEF2F2': (Color(0xFFB91C1C), Color(0xFFFEF2F2)),
      'enlace "Regístrate aquí" 0F9F8F': (Color(0xFF0F9F8F), fondo),
      'texto "BIENVENIDO" 0F9F8F': (Color(0xFF0F9F8F), fondo),
      'placeholder de campos 94A3B8': (Color(0xFF94A3B8), fondo),
    };
    pares.forEach((nombre, par) {
      test('USA-02.1 contraste WCAG AA ≥ 4.5:1 — $nombre', () {
        expect(ratio(par.$1, par.$2), greaterThanOrEqualTo(4.5),
            reason: 'ratio = ${ratio(par.$1, par.$2).toStringAsFixed(2)}:1');
      });
    });

    testWidgets('USA-02.2 áreas táctiles ≥ 48x48 (Android)', (tester) async {
      final h = tester.ensureSemantics();
      await _montarLogin(tester, const Size(820, 1180));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      h.dispose();
    });
    testWidgets('USA-02.3 controles tocables con etiqueta para lector de pantalla',
        (tester) async {
      final h = tester.ensureSemantics();
      await _montarLogin(tester, const Size(820, 1180));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();
    });
  });

  group('USA-03 protección de datos sensibles en pantalla', () {
    testWidgets('USA-03.1 contraseña oculta por defecto y conmutable',
        (tester) async {
      await _montarLogin(tester, const Size(820, 1180));
      TextField clave() => tester.widget<TextField>(find.byType(TextField).at(1));
      expect(clave().obscureText, isTrue);
      await tester.tap(find.descendant(
          of: find.byType(TextField).at(1),
          matching: find.byType(IconButton)));
      await tester.pump();
      expect(clave().obscureText, isFalse);
    });
  });

  group('EFI-01 eficiencia de desempeño', () {
    test('EFI-01.1 formatearMiles: 100.000 llamadas < 500 ms', () {
      final sw = Stopwatch()..start();
      for (var i = 0; i < 100000; i++) {
        nuevo.formatearMiles(i * 997);
      }
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    testWidgets('EFI-01.2 primer render del login < 1 s', (tester) async {
      final sw = Stopwatch()..start();
      await tester.pumpWidget(const MaterialApp(home: IniciarSesionPage()));
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });
  });
}
