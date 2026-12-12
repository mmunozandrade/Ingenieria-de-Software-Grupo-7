// Funciones de formato compartidas (antes estaban copiadas en 4 pantallas,
// todas con los mismos defectos).

/// Convierte un valor del backend a número. Acepta int, double y texto en
/// formato "1500000.00" (Decimal serializado) o chileno "1.500.000,50".
double _aNumero(dynamic valor) {
  if (valor == null) return 0;
  if (valor is num) return valor.toDouble();
  var s = valor.toString().trim();
  if (s.isEmpty) return 0;
  // Formato chileno: puntos de miles (y coma decimal opcional).
  if (RegExp(r'^-?\d{1,3}(\.\d{3})+(,\d+)?$').hasMatch(s)) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else {
    s = s.replaceAll(',', '.');
  }
  return double.tryParse(s) ?? 0;
}

/// Formatea con puntos de miles (estilo chileno): 1500000 -> "1.500.000".
/// Acepta int, double o texto ("1500000.00" -> "1.500.000").
String formatearMiles(dynamic valor) {
  final int numero = _aNumero(valor).round();
  final bool esNegativo = numero < 0;
  final String digitos = numero.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digitos.length; i++) {
    if (i > 0 && (digitos.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digitos[i]);
  }
  return (esNegativo ? '-' : '') + buffer.toString();
}

/// Convierte horas decimales (4.25) a HH:MM ("4:15"). Los minutos nunca
/// llegan a 60: 1.999 horas -> "2:00" (antes mostraba "1:60").
String formatearHorasMinutos(dynamic horasDecimal) {
  final double valor = _aNumero(horasDecimal);
  final int totalMinutos = (valor * 60).round();
  final int horas = totalMinutos ~/ 60;
  final int minutos = totalMinutos % 60;
  return '$horas:${minutos.toString().padLeft(2, '0')}';
}
