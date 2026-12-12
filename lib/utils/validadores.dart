// Validadores compartidos. La política de contraseña es la MISMA que aplica el
// backend (validar_politica_contrasena): 8-64 caracteres, sin espacios, con al
// menos una letra y un número (ISO/IEC 27001 A.5.17).

/// Devuelve un mensaje de error, o null si la contraseña es válida.
String? validarContrasena(String? valor, {String? distintaDe}) {
  final v = valor ?? '';
  if (v.isEmpty) return 'Obligatorio';
  if (v.length < 8 || v.length > 64) {
    return 'Debe tener entre 8 y 64 caracteres';
  }
  if (v.contains(' ')) return 'No puede contener espacios';
  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
    return 'Debe incluir al menos una letra y un número';
  }
  if (distintaDe != null && v == distintaDe) {
    return 'Debe ser distinta de la actual';
  }
  return null;
}

/// Texto de ayuda con los requisitos, para mostrar bajo el campo.
const String ayudaContrasena =
    'Entre 8 y 64 caracteres, sin espacios, con letras y números.';
