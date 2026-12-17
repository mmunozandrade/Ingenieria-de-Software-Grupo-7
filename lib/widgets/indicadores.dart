import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Tarjeta de un indicador numérico (saldo, pendientes, etc.).
/// Si se pasa [onTap] es clicable. El color se acompaña siempre de un ícono y
/// de texto: nunca se comunica un estado solo con color (WCAG 1.4.1).
class TarjetaIndicador extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final String? detalle;
  final IconData icono;
  final Color color;
  final VoidCallback? onTap;

  const TarjetaIndicador({
    super.key,
    required this.valor,
    required this.etiqueta,
    required this.icono,
    this.detalle,
    this.color = AppColors.tealTexto,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$etiqueta: $valor${detalle != null ? '. $detalle' : ''}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          hoverColor: AppColors.azulSuave.withValues(alpha: 0.6),
          child: Container(
            constraints: const BoxConstraints(minHeight: 100),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borde),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: AppTheme.formaMarca(15),
                  ),
                  child: Icon(icono, color: color),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        valor,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: color,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        etiqueta,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textoEtiqueta,
                        ),
                      ),
                      if (detalle != null)
                        Text(
                          detalle!,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textoSecundario,
                          ),
                        ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.textoSecundario,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Distribuye indicadores en una fila que pasa a columna en pantallas angostas.
class FilaIndicadores extends StatelessWidget {
  final List<Widget> hijos;
  const FilaIndicadores({super.key, required this.hijos});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = c.maxWidth >= 760
            ? hijos.length.clamp(1, 4)
            : (c.maxWidth >= 480 ? 2 : 1);
        // En una sola fila, todas las tarjetas quedan del mismo alto.
        if (columnas == hijos.length && columnas > 1) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < hijos.length; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(child: hijos[i]),
                ],
              ],
            ),
          );
        }
        final ancho = (c.maxWidth - (columnas - 1) * 14) / columnas;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [for (final h in hijos) SizedBox(width: ancho, child: h)],
        );
      },
    );
  }
}

/// Aviso con ícono y texto (no depende solo del color).
class AvisoPanel extends StatelessWidget {
  final String texto;
  final IconData icono;
  final Color color;
  final Color fondo;
  const AvisoPanel({
    super.key,
    required this.texto,
    this.icono = Icons.info_outline,
    this.color = AppColors.alerta,
    this.fondo = AppColors.alertaFondo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(color: color, fontSize: 15, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
