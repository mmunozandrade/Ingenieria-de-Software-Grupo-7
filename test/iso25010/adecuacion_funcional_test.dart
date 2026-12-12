// ISO/IEC 25010 · Adecuación funcional (corrección funcional)
// Técnicas ISO/IEC/IEEE 29119-4: partición de equivalencia y valores límite.
import 'package:flutter_test/flutter_test.dart';

import 'package:aconcagua/screens/ADMIN/calculoLiquidacionTotal.dart' as total;
import 'package:aconcagua/screens/ADMIN/calculoLiquidacionTotalNuevo.dart'
    as nuevo;
import 'package:aconcagua/screens/ADMIN/liquidacionHonorario.dart' as honorario;

void main() {
  final implementaciones = <String, String Function(dynamic)>{
    'calculoLiquidacionTotal': total.formatearMiles,
    'calculoLiquidacionTotalNuevo': nuevo.formatearMiles,
    'liquidacionHonorario': honorario.formatearMiles,
  };

  implementaciones.forEach((origen, formatearMiles) {
    group('AF-01 formatearMiles ($origen)', () {
      test('AF-01.1 enteros válidos (clase válida)', () {
        expect(formatearMiles(1500000), '1.500.000');
        expect(formatearMiles(529000), '529.000');
      });
      test(
        'AF-01.2 valores límite de agrupación 999 / 1000 / 999999 / 1000000',
        () {
          expect(formatearMiles(0), '0');
          expect(formatearMiles(999), '999');
          expect(formatearMiles(1000), '1.000');
          expect(formatearMiles(999999), '999.999');
          expect(formatearMiles(1000000), '1.000.000');
        },
      );
      test('AF-01.3 negativos (descuentos)', () {
        expect(formatearMiles(-1000), '-1.000');
        expect(formatearMiles(-999), '-999');
      });
      test('AF-01.4 decimales se redondean al peso', () {
        expect(formatearMiles(1234.4), '1.234');
        expect(formatearMiles(1234.5), '1.235');
      });
      test('AF-01.5 entradas inválidas / nulas no rompen la UI', () {
        expect(formatearMiles(null), '0');
        expect(formatearMiles('abc'), '0');
        expect(formatearMiles('1500000'), '1.500.000');
      });
      test(
        'AF-01.6 monto decimal recibido como texto (p.ej. Decimal serializado '
        'por el backend "1500000.00") no debe mostrarse como 0',
        () {
          expect(formatearMiles('1500000.00'), '1.500.000');
        },
      );
    });
  });

  group('AF-02 desformatearMiles', () {
    test('AF-02.1 ida y vuelta formatear → desformatear', () {
      for (final v in [0, 7, 1000, 529000, 1500000, 123456789]) {
        expect(nuevo.desformatearMiles(nuevo.formatearMiles(v)), v);
        expect(honorario.desformatearMiles(honorario.formatearMiles(v)), v);
      }
    });
    test('AF-02.2 texto vacío o sin dígitos → null', () {
      expect(nuevo.desformatearMiles(''), isNull);
      expect(nuevo.desformatearMiles('abc'), isNull);
      expect(honorario.desformatearMiles(''), isNull);
    });
    test('AF-02.3 ignora símbolos de moneda y espacios', () {
      expect(nuevo.desformatearMiles(r'$ 1.500.000'), 1500000);
    });
  });

  group('AF-03 formatearHorasMinutos', () {
    test('AF-03.1 conversiones típicas', () {
      expect(nuevo.formatearHorasMinutos(4.25), '4:15');
      expect(nuevo.formatearHorasMinutos(0.5), '0:30');
      expect(nuevo.formatearHorasMinutos(2), '2:00');
      expect(nuevo.formatearHorasMinutos('1.75'), '1:45');
    });
    test('AF-03.2 nulo / inválido', () {
      expect(nuevo.formatearHorasMinutos(null), '0:00');
      expect(nuevo.formatearHorasMinutos('x'), '0:00');
    });
    test('AF-03.3 valor límite: minutos nunca deben llegar a 60', () {
      // 1.999 h = 1 h 59,94 min → debe mostrarse "2:00", no "1:60".
      expect(nuevo.formatearHorasMinutos(1.999), '2:00');
    });
  });

  group('AF-04 MilesInputFormatter (campo de monto en vivo)', () {
    TextEditingValue fmt(String s) => nuevo.MilesInputFormatter()
        .formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: s));

    test('AF-04.1 aplica separador de miles mientras se escribe', () {
      expect(fmt('1').text, '1');
      expect(fmt('1000').text, '1.000');
      expect(fmt('1.0000').text, '10.000');
      expect(fmt('1000000').text, '1.000.000');
    });
    test('AF-04.2 descarta caracteres no numéricos', () {
      expect(fmt('12a3b').text, '123');
      expect(fmt('abc').text, '');
    });
    test('AF-04.3 cursor queda al final', () {
      final r = fmt('1000000');
      expect(r.selection.baseOffset, r.text.length);
    });
  });
}
