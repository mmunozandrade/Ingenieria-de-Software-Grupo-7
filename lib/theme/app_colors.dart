import 'package:flutter/material.dart';

/// Paleta corporativa de Clínica Aconcagua (logo: turquesa + azul marino).
///
/// Regla de accesibilidad (WCAG 2.1 AA, ISO 9241-11): el texto necesita un
/// contraste >= 4.5:1 con su fondo. El turquesa de marca [teal] solo da 3.2:1,
/// por eso para TEXTO y enlaces se usa [tealTexto] (5.0:1) y [teal] queda para
/// fondos, íconos y detalles decorativos.
abstract final class AppColors {
  // Marca
  static const Color navy = Color(0xFF001E42); // 16.6:1 sobre blanco
  static const Color navyClaro = Color(0xFF0A3A6B);
  static const Color teal = Color(0xFF0F9F8F); // decorativo / fondos / íconos
  static const Color tealTexto = Color(0xFF0B7A6F); // texto y enlaces (5.0:1)
  static const Color celeste = Color(0xFF6FC3D8);

  // Superficies
  static const Color fondo = Color(0xFFF4F7FB);
  static const Color superficie = Color(0xFFFFFFFF);
  static const Color campo = Color(0xFFF8FAFC);
  static const Color borde = Color(0xFFE2E8F0);

  // Texto
  static const Color texto = Color(0xFF0F172A);
  static const Color textoEtiqueta = Color(0xFF334155);
  static const Color textoSecundario = Color(0xFF475569); // 7.2:1
  static const Color placeholder = Color(
    0xFF5B6B82,
  ); // 5.2:1 (antes 94A3B8 = 2.5:1)

  // Estados (los de texto cumplen 4.5:1 sobre sus fondos suaves)
  static const Color exito = Color(0xFF047857);
  static const Color exitoFondo = Color(0xFFECFDF5);
  static const Color error = Color(0xFFB91C1C);
  static const Color errorFondo = Color(0xFFFEF2F2);
  static const Color errorBorde = Color(0xFFFECACA);
  static const Color alerta = Color(0xFFB45309);
  static const Color alertaFondo = Color(0xFFFFFBEB);
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoFondo = Color(0xFFEFF6FF);
}
