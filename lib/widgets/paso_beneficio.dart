import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Un paso de un requisito (p. ej. "10 años de cotizaciones"): círculo con
/// número o check, título, detalle y, opcionalmente, una barra de avance.
/// Lo cumplido se indica con ícono y la palabra "cumplido", no solo con color.
class PasoBeneficio extends StatelessWidget {
  final int numero;
  final String titulo;
  final String detalle;
  final bool listo;
  final double? progreso;

  const PasoBeneficio({
    super.key,
    required this.numero,
    required this.titulo,
    required this.detalle,
    required this.listo,
    this.progreso,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(right: 12, top: 2),
          decoration: BoxDecoration(
            color: listo ? AppColors.exito : AppColors.campo,
            shape: BoxShape.circle,
            border: Border.all(
              color: listo ? AppColors.exito : AppColors.borde,
            ),
          ),
          child: Center(
            child: listo
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    '$numero',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textoEtiqueta,
                    ),
                  ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$titulo${listo ? ' · cumplido' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.texto,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detalle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textoSecundario,
                    height: 1.35,
                  ),
                ),
                if (progreso != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    label:
                        'Avance ${(progreso!.clamp(0.0, 1.0) * 100).round()}%',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progreso!.clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: AppColors.borde,
                        color: listo ? AppColors.exito : AppColors.teal,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
