import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Tema global de la app. Todas las pantallas heredan estos estilos; así los
/// campos, botones, tarjetas y diálogos se ven y comportan igual en todo el
/// sistema (consistencia = ISO 9241-110 / ISO 25010 usabilidad).
///
/// Pensado para personas de 30 a 50 años: texto base de 16 px, botones de al
/// menos 48 px de alto, estados de hover, foco y presión bien visibles.
abstract final class AppTheme {
  static const double radio = 12;
  static const String fuente = 'NunitoSans';

  /// Forma distintiva de la marca: la "a" del logo es redonda con una esquina
  /// recta. Se usa solo en íconos de módulos, avatares y el saludo.
  static BorderRadius formaMarca(double r) => BorderRadius.only(
    topLeft: Radius.circular(r),
    topRight: Radius.circular(r),
    bottomLeft: Radius.circular(r),
    bottomRight: Radius.circular(r * 0.18),
  );

  static ThemeData get claro {
    final esquema = ColorScheme.fromSeed(
      seedColor: AppColors.azul,
      primary: AppColors.azul,
      onPrimary: Colors.white,
      secondary: AppColors.tealTexto,
      onSecondary: Colors.white,
      error: AppColors.error,
      surface: AppColors.superficie,
      onSurface: AppColors.texto,
    );

    OutlineInputBorder borde(Color c, [double ancho = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radio),
      borderSide: BorderSide(color: c, width: ancho),
    );

    // Borde visible al navegar con teclado (foco), en todos los botones.
    WidgetStateProperty<BorderSide?> foco(BorderSide? normal) =>
        WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? const BorderSide(color: AppColors.aqua, width: 3)
              : normal,
        );

    const etiquetaBoton = TextStyle(
      fontFamily: fuente,
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
    );
    final formaBoton = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radio),
    );

    final base = ThemeData(useMaterial3: true, fontFamily: fuente);
    final texto = base.textTheme
        .copyWith(
          displaySmall: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
          headlineMedium: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
          headlineSmall: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
          titleMedium: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
          titleSmall: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: const TextStyle(fontSize: 17, height: 1.5),
          bodyMedium: const TextStyle(fontSize: 16, height: 1.5),
          bodySmall: const TextStyle(fontSize: 14, height: 1.45),
          labelLarge: etiquetaBoton,
          labelMedium: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(
          bodyColor: AppColors.texto,
          displayColor: AppColors.navy,
          fontFamily: fuente,
        );

    return base.copyWith(
      colorScheme: esquema,
      textTheme: texto,
      scaffoldBackgroundColor: AppColors.fondo,
      visualDensity: VisualDensity.standard,
      // Barras de las pantallas internas: blancas con título azul marino,
      // igual que el panel principal. El color fuerte queda para el saludo.
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.superficie,
        foregroundColor: AppColors.navy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: AppColors.borde)),
        iconTheme: IconThemeData(color: AppColors.navy),
        actionsIconTheme: IconThemeData(color: AppColors.navy),
        titleTextStyle: TextStyle(
          fontFamily: fuente,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.superficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: const TextStyle(
          color: AppColors.placeholder,
          fontSize: 15.5,
        ),
        labelStyle: const TextStyle(
          color: AppColors.textoSecundario,
          fontSize: 15.5,
        ),
        floatingLabelStyle: const TextStyle(
          color: AppColors.azul,
          fontWeight: FontWeight.w700,
        ),
        border: borde(AppColors.borde, 1.2),
        enabledBorder: borde(AppColors.borde, 1.2),
        hoverColor: AppColors.azulSuave,
        focusedBorder: borde(AppColors.azul, 2),
        errorBorder: borde(AppColors.error, 1.2),
        focusedErrorBorder: borde(AppColors.error, 2),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style:
            ElevatedButton.styleFrom(
              backgroundColor: AppColors.azul,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              textStyle: etiquetaBoton,
              shape: formaBoton,
              elevation: 0,
            ).copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.disabled)
                    ? AppColors.borde
                    : (s.contains(WidgetState.hovered) ||
                          s.contains(WidgetState.pressed))
                    ? AppColors.azulHover
                    : AppColors.azul,
              ),
              side: foco(null),
            ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              backgroundColor: AppColors.azul,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              textStyle: etiquetaBoton,
              shape: formaBoton,
            ).copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.disabled)
                    ? AppColors.borde
                    : (s.contains(WidgetState.hovered) ||
                          s.contains(WidgetState.pressed))
                    ? AppColors.azulHover
                    : AppColors.azul,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.disabled)
                    ? AppColors.textoSecundario
                    : Colors.white,
              ),
              side: foco(null),
              elevation: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.hovered) ? 2 : 0,
              ),
            ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: AppColors.navy,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              textStyle: etiquetaBoton,
              shape: formaBoton,
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.focused)
                    ? const BorderSide(color: AppColors.aqua, width: 3)
                    : s.contains(WidgetState.hovered)
                    ? const BorderSide(color: AppColors.azul, width: 1.6)
                    : const BorderSide(color: Color(0xFFB9CCD9), width: 1.4),
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.hovered)
                    ? AppColors.azulSuave
                    : AppColors.superficie,
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.azul,
          minimumSize: const Size(48, 48),
          textStyle: etiquetaBoton,
          shape: formaBoton,
        ).copyWith(side: foco(null)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
        ).copyWith(side: foco(null)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(48, 48),
          selectedBackgroundColor: AppColors.navy,
          selectedForegroundColor: Colors.white,
          textStyle: etiquetaBoton.copyWith(fontSize: 15),
        ),
      ),
      chipTheme: ChipThemeData(
        labelStyle: const TextStyle(
          fontFamily: fuente,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        side: const BorderSide(color: AppColors.borde),
        shape: const StadiumBorder(),
        backgroundColor: AppColors.superficie,
        selectedColor: AppColors.navy,
        checkmarkColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.azul,
        foregroundColor: Colors.white,
        hoverColor: AppColors.azulHover,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 4,
        highlightElevation: 2,
        extendedTextStyle: const TextStyle(
          fontFamily: fuente,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      cardTheme: CardThemeData(
        color: AppColors.superficie,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borde),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.superficie,
        titleTextStyle: const TextStyle(
          fontFamily: fuente,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: fuente,
          fontSize: 16,
          height: 1.5,
          color: AppColors.texto,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        contentTextStyle: const TextStyle(
          fontFamily: fuente,
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radio),
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        textStyle: TextStyle(
          fontFamily: fuente,
          fontSize: 14,
          color: Colors.white,
        ),
        waitDuration: Duration(milliseconds: 400),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.borde, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.azul,
      ),
      focusColor: AppColors.aqua.withValues(alpha: 0.18),
      hoverColor: AppColors.azulSuave,
    );
  }
}
