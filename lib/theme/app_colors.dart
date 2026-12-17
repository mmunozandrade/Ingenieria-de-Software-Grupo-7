import 'package:flutter/material.dart';

/// Paleta corporativa del Centro Clínico Aconcagua.
///
/// Fuente: hoja de estilos oficial del sitio de la clínica (accaconcagua.cl):
/// --blue #0072C0, --navy #142B48, --teal #008D85 / #087C73, --aqua #00AB9E,
/// --ink #183149, --muted #536B7D, --line #DCE8EE, --wash #F3F8FA.
///
/// Regla de accesibilidad (WCAG 2.1 AA, ISO 9241-11): el texto necesita un
/// contraste >= 4.5:1 con su fondo. Por eso el aqua (2.9:1) y el turquesa
/// #008D85 (4.1:1) quedan para íconos, bordes y detalles; el texto turquesa
/// usa [tealTexto] (#087C73, 5.1:1).
abstract final class AppColors {
  // Marca
  static const Color azul = Color(0xFF0072C0); // acción principal (5.0:1)
  static const Color azulHover = Color(0xFF005B99); // hover / presionado
  static const Color navy = Color(0xFF142B48); // títulos y navegación (14.3:1)
  static const Color navyClaro = Color(0xFF1F3F63);
  static const Color teal = Color(0xFF008D85); // íconos, bordes (UI >= 3:1)
  static const Color tealTexto = Color(0xFF087C73); // texto y enlaces (5.1:1)
  static const Color aqua = Color(0xFF00AB9E); // solo decorativo
  static const Color celeste = Color(0xFF6FC3D8);

  // Superficies
  static const Color fondo = Color(0xFFEDF4F9); // celeste claro de la marca
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color campo = Color(0xFFF8FAFC);
  static const Color borde = Color(0xFFDCE8EE);
  static const Color azulSuave = Color(0xFFE8F2FA); // fondos de selección

  // Texto
  static const Color texto = Color(0xFF183149);
  static const Color textoEtiqueta = Color(0xFF2C4560);
  static const Color textoSecundario = Color(0xFF536B7D); // 5.6:1
  static const Color placeholder = Color(0xFF5B6B82); // 5.2:1

  // Estados (los de texto cumplen 4.5:1 sobre sus fondos suaves)
  static const Color exito = Color(0xFF047857);
  static const Color exitoFondo = Color(0xFFECFDF5);
  static const Color error = Color(0xFFB91C1C);
  static const Color errorFondo = Color(0xFFFEF2F2);
  static const Color errorBorde = Color(0xFFFECACA);
  static const Color alerta = Color(0xFFB45309);
  static const Color alertaFondo = Color(0xFFFFFBEB);
  static const Color info = Color(0xFF0060A3);
  static const Color infoFondo = Color(0xFFEAF4FB);
}
