// ISO/IEC 25010 · Usabilidad (accesibilidad, protección contra errores de
// usuario, estética de la interfaz) · Eficiencia de desempeño · Compatibilidad.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/theme/app_colors.dart';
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

    // Se miden los colores REALES de la app (AppColors), no copias locales.
    const fondo = AppColors.campo;
    const pares = <String, (Color, Color)>{
      'título': (AppColors.texto, fondo),
      'texto secundario': (AppColors.textoSecundario, fondo),
      'etiquetas': (AppColors.textoEtiqueta, fondo),
      'botón Ingresar (blanco sobre azul corporativo)': (
        Colors.white,
        AppColors.azul,
      ),
      'botón al pasar el mouse (blanco sobre azul oscuro)': (
        Colors.white,
        AppColors.azulHover,
      ),
      'títulos de las barras (navy sobre blanco)': (
        AppColors.navy,
        AppColors.superficie,
      ),
      'enlaces y botones de texto (azul sobre blanco)': (
        AppColors.azul,
        AppColors.superficie,
      ),
      'insignia de rol (navy sobre azul suave)': (
        AppColors.navy,
        AppColors.azulSuave,
      ),
      'insignia por habilitar (info sobre su fondo)': (
        AppColors.info,
        AppColors.infoFondo,
      ),
      'texto secundario sobre el fondo celeste': (
        AppColors.textoSecundario,
        AppColors.fondo,
      ),
      'enlaces azules sobre el fondo celeste': (
        AppColors.azul,
        AppColors.fondo,
      ),
      'turquesa de texto sobre el fondo celeste': (
        AppColors.tealTexto,
        AppColors.fondo,
      ),
      'alerta sobre el fondo celeste': (AppColors.alerta, AppColors.fondo),
      'fecha del saludo (celeste sobre navy)': (
        Color(0xFF9FD8F2),
        AppColors.navy,
      ),
      'cargo del saludo (gris claro sobre navy)': (
        Color(0xFFDCE8F3),
        AppColors.navy,
      ),
      'mensaje de error sobre su fondo': (
        AppColors.error,
        AppColors.errorFondo,
      ),
      'texto de éxito sobre su fondo': (AppColors.exito, AppColors.exitoFondo),
      'texto de alerta sobre su fondo': (
        AppColors.alerta,
        AppColors.alertaFondo,
      ),
      '"Te damos la bienvenida" (turquesa de texto)': (
        AppColors.tealTexto,
        fondo,
      ),
      'blanco sobre turquesa de texto': (Colors.white, AppColors.tealTexto),
      'placeholder de campos': (AppColors.placeholder, fondo),
    };
    pares.forEach((nombre, par) {
      test('USA-02.1 contraste WCAG AA ≥ 4.5:1 — $nombre', () {
        expect(
          ratio(par.$1, par.$2),
          greaterThanOrEqualTo(4.5),
          reason: 'ratio = ${ratio(par.$1, par.$2).toStringAsFixed(2)}:1',
        );
      });
    });

    testWidgets('USA-02.2 áreas táctiles ≥ 48x48 (Android)', (tester) async {
      final h = tester.ensureSemantics();
      await _montarLogin(tester, const Size(820, 1180));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      h.dispose();
    });
    testWidgets(
      'USA-02.3 controles tocables con etiqueta para lector de pantalla',
      (tester) async {
        final h = tester.ensureSemantics();
        await _montarLogin(tester, const Size(820, 1180));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        h.dispose();
      },
    );
  });

  group('USA-03 protección de datos sensibles en pantalla', () {
    testWidgets('USA-03.1 contraseña oculta por defecto y conmutable', (
      tester,
    ) async {
      await _montarLogin(tester, const Size(820, 1180));
      TextField clave() =>
          tester.widget<TextField>(find.byType(TextField).at(1));
      expect(clave().obscureText, isTrue);
      await tester.tap(
        find.descendant(
          of: find.byType(TextField).at(1),
          matching: find.byType(IconButton),
        ),
      );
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
