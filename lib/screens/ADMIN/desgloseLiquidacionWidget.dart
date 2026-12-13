import 'package:flutter/material.dart';
import 'package:aconcagua/utils/formato.dart';
import 'package:aconcagua/theme/app_colors.dart';
export 'package:aconcagua/utils/formato.dart'
    show formatearMiles, formatearHorasMinutos;

class ItemDesglose extends StatelessWidget {
  final String titulo;
  final int monto;
  final String? descripcion;
  final bool esDescuento;
  final bool destacado;
  final String? subtitulo;

  /// Informacion completa para la ventana del icono "i": nombre,
  /// descripcion, base de calculo, valor/formula aplicada y resultado.
  /// Si no viene, la ventana muestra al menos el nombre, la
  /// descripcion y el resultado del propio item.
  final Map<String, dynamic>? info;

  const ItemDesglose({
    super.key,
    required this.titulo,
    required this.monto,
    this.descripcion,
    this.esDescuento = false,
    this.destacado = false,
    this.subtitulo,
    this.info,
  });

  Widget _seccionInfo(String etiqueta, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta.toUpperCase(),
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: AppColors.textoSecundario,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            texto,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textoEtiqueta,
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarDescripcion(BuildContext context) {
    final nombre = (info?['nombre'] ?? titulo).toString();
    final descripcionTexto =
        (info?['descripcion'] ??
                descripcion ??
                'Descripción del ítem no disponible por el momento.')
            .toString();
    final baseCalculo = info?['base_calculo']?.toString();
    final valorFormula = info?['valor_o_formula']?.toString();
    final resultado = info?['resultado_clp'] ?? monto;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          nombre,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.navy,
          ),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _seccionInfo('Qué representa', descripcionTexto),
                if (baseCalculo != null && baseCalculo.isNotEmpty)
                  _seccionInfo('Base de cálculo', baseCalculo),
                if (valorFormula != null && valorFormula.isNotEmpty)
                  _seccionInfo(
                    'Valor ingresado / fórmula aplicada',
                    valorFormula,
                  ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: esDescuento
                        ? AppColors.errorFondo
                        : AppColors.exitoFondo,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: esDescuento
                          ? AppColors.errorBorde
                          : const Color(0xFFA7F3D0),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Resultado',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                      Text(
                        '${esDescuento ? "-" : ""}\$${formatearMiles(resultado)} CLP',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: esDescuento
                              ? AppColors.error
                              : AppColors.exito,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = esDescuento ? AppColors.error : AppColors.texto;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        titulo,
                        style: TextStyle(
                          fontSize: destacado ? 15 : 13,
                          fontWeight: destacado
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: destacado
                              ? AppColors.navy
                              : AppColors.textoSecundario,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _mostrarDescripcion(context),
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.info_outline,
                          size: 16,
                          color: AppColors.placeholder,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${esDescuento ? "-" : ""}\$${formatearMiles(monto)} CLP',
                style: TextStyle(
                  fontSize: destacado ? 16 : 13,
                  fontWeight: destacado ? FontWeight.bold : FontWeight.w600,
                  color: destacado ? AppColors.exito : color,
                ),
              ),
            ],
          ),
          if (subtitulo != null && subtitulo!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitulo!,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.placeholder,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class TarjetaDesgloseLiquidacion extends StatelessWidget {
  final Map<String, dynamic> resultado;

  const TarjetaDesgloseLiquidacion({super.key, required this.resultado});

  @override
  Widget build(BuildContext context) {
    final items = resultado['items'] as Map<String, dynamic>;
    final descripciones = resultado['descripciones'] as Map<String, dynamic>;
    final detalleHaberes =
        resultado['detalle_haberes'] as Map<String, dynamic>? ?? {};
    final infoConceptos =
        resultado['info_conceptos'] as Map<String, dynamic>? ?? {};

    String? resumenBonos(dynamic detalle) {
      if (detalle == null || (detalle as List).isEmpty) return null;
      return detalle
          .map((b) => '${b['tipo']}: \$${formatearMiles(b['monto'])} CLP')
          .join(' · ');
    }

    String? resumenBonoExcepcional(
      dynamic detalle, {
      bool soloImponibles = false,
    }) {
      if (detalle == null) return null;
      final lista = (detalle as List).where(
        (b) => !soloImponibles || b['clasificacion'] == 'Imponible',
      );
      if (lista.isEmpty) return null;
      return lista
          .map((b) => '${b['concepto']}: \$${formatearMiles(b['monto'])} CLP')
          .join(' · ');
    }

    final subtituloBonosImponibles = [
      resumenBonos(detalleHaberes['detalle_bonos_imponibles']),
      resumenBonoExcepcional(
        detalleHaberes['detalle_bono_excepcional'],
        soloImponibles: true,
      ),
    ].where((s) => s != null && s.isNotEmpty).join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${resultado['nombre']} · ${resultado['periodo']}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
              ),
              if (resultado['sueldo_base_completo'] != null)
                Text(
                  'Sueldo Base Contrato: \$${formatearMiles(resultado['sueldo_base_completo'])} / mes',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
            ],
          ),
          Text(
            'Rut:${resultado['rut'] ?? ''}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textoSecundario,
            ),
          ),
          if (resultado['fecha_ingreso'] != null)
            Text(
              'Fecha de ingreso: ${resultado['fecha_ingreso']}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textoSecundario,
              ),
            ),
          if (resultado['cargo'] != null &&
              resultado['cargo'].toString().isNotEmpty)
            Text(
              'Cargo: ${resultado['cargo']}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textoSecundario,
              ),
            ),
          const SizedBox(height: 16),

          const Text(
            'HABERES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.exito,
              letterSpacing: 1,
            ),
          ),
          const Divider(),
          ItemDesglose(
            titulo: detalleHaberes['es_proporcional'] == true
                ? 'Sueldo proporcional'
                : 'Sueldo base',
            monto: items['sueldo_base'],
            info: infoConceptos['sueldo_base'],
            descripcion: descripciones['sueldo_base'],
            subtitulo: detalleHaberes['es_proporcional'] == true
                ? 'En función de ${detalleHaberes['detalle_proporcional']}'
                : null,
          ),
          ItemDesglose(
            titulo: 'Bonos imponibles',
            monto: items['bonos_imponibles'],
            info: infoConceptos['bonos_imponibles'],
            descripcion: descripciones['bonos_imponibles'],
            subtitulo: subtituloBonosImponibles.isNotEmpty
                ? subtituloBonosImponibles
                : null,
          ),
          ItemDesglose(
            titulo: 'Movilización y Colación',
            monto: items['movilizacion_colacion'],
            info: infoConceptos['movilizacion_colacion'],
            descripcion: descripciones['bonos_no_imponibles'],
            subtitulo:
                ((detalleHaberes['colacion_total'] ?? 0) > 0 ||
                    (detalleHaberes['locomocion_total'] ?? 0) > 0)
                ? 'Colación: \$${formatearMiles(detalleHaberes['colacion_total'])} CLP · Locomoción: \$${formatearMiles(detalleHaberes['locomocion_total'])} CLP'
                : null,
          ),
          if ((items['bonos_no_imponibles_otros'] ?? 0) > 0)
            ItemDesglose(
              titulo: 'Otros bonos no imponibles',
              monto: items['bonos_no_imponibles_otros'],
              info: infoConceptos['otros_bonos_no_imponibles'],
              descripcion:
                  'Bonos condicionales o excepcionales clasificados como no imponibles este período.',
            ),
          ItemDesglose(
            titulo: 'Horas extras',
            monto: items['horas_extras'],
            info: infoConceptos['horas_extras'],
            descripcion: descripciones['horas_extras'],
            subtitulo: (detalleHaberes['horas_extra_horas'] ?? 0) > 0
                ? '${detalleHaberes['horas_extra_horas']} horas extra ingresadas'
                : null,
          ),
          if ((items['excedente_no_imponible'] ?? 0) > 0)
            ItemDesglose(
              titulo: 'Excedente movilización/colación (imponible)',
              monto: items['excedente_no_imponible'],
              info: infoConceptos['excedente_no_imponible'],
              descripcion: descripciones['excedente_no_imponible'],
            ),
          if ((items['gratificacion'] ?? 0) > 0)
            ItemDesglose(
              titulo: 'Gratificación legal',
              monto: items['gratificacion'],
              info: infoConceptos['gratificacion'],
              descripcion: descripciones['gratificacion'],
            ),
          if ((items['descuento_atraso'] ?? 0) > 0)
            ItemDesglose(
              titulo: 'Descuento de atraso',
              monto: items['descuento_atraso'],
              info: infoConceptos['descuento_atraso'],
              descripcion: descripciones['descuento_retraso'],
              esDescuento: true,
              subtitulo:
                  '${formatearHorasMinutos(detalleHaberes['horas_atraso_total'])} horas de atraso ingresadas',
            ),
          const SizedBox(height: 4),
          ItemDesglose(
            titulo: 'Total haberes',
            monto: resultado['total_haberes'],
            info: infoConceptos['total_haberes'],
            descripcion:
                'Suma de todos los conceptos que se pagan al trabajador este período.',
            destacado: true,
          ),

          if (resultado['bases_calculo'] != null) ...[
            const SizedBox(height: 20),
            const Text(
              'BASES DE CÁLCULO',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.info,
                letterSpacing: 1,
              ),
            ),
            const Divider(),
            if (resultado['bases_calculo']['total_imponible_afp_salud'] != null)
              ItemDesglose(
                titulo: 'Total Imponible AFP y Salud',
                monto: resultado['bases_calculo']['total_imponible_afp_salud'],
                info: infoConceptos['base_afp_salud'],
                descripcion:
                    'Base sobre la que se calculan los descuentos de AFP y Salud, limitada al tope configurado.',
              ),
            if (resultado['bases_calculo']['total_imponible_afc'] != null)
              ItemDesglose(
                titulo: 'Total Imponible AFC',
                monto: resultado['bases_calculo']['total_imponible_afc'],
                info: infoConceptos['base_afc'],
                descripcion:
                    'Base sobre la que se calcula el Seguro de Cesantía, limitada al tope configurado.',
              ),
            if (resultado['bases_calculo']['total_tributable'] != null)
              ItemDesglose(
                titulo: 'Total Tributable',
                monto: resultado['bases_calculo']['total_tributable'],
                info: infoConceptos['base_tributable'],
                descripcion:
                    'Total imponible menos AFP, Salud y AFC del trabajador. Es la base sobre la que se calcula el Impuesto Único.',
              ),
          ],

          const SizedBox(height: 20),
          const Text(
            'DESCUENTOS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.error,
              letterSpacing: 1,
            ),
          ),
          const Divider(),
          ItemDesglose(
            titulo: 'AFP',
            monto: items['descuento_afp'],
            info: infoConceptos['descuento_afp'],
            descripcion: descripciones['descuento_afp'],
            esDescuento: true,
          ),
          ItemDesglose(
            titulo: 'Salud',
            monto: items['descuento_salud'],
            info: infoConceptos['descuento_salud'],
            descripcion: descripciones['descuento_salud'],
            esDescuento: true,
          ),
          ItemDesglose(
            titulo: 'Seguro de Cesantía (AFC)',
            monto: items['descuento_afc'],
            info: infoConceptos['descuento_afc'],
            descripcion: descripciones['descuento_afc'],
            esDescuento: true,
          ),
          ItemDesglose(
            titulo: 'Impuesto único',
            monto: items['impuesto_unico'],
            info: infoConceptos['impuesto_unico'],
            descripcion: resultado['impuesto_disponible'] == true
                ? descripciones['impuesto_unico']
                : '${descripciones['impuesto_unico']} (Falta cargar la UTM del período; se muestra como \$0 mientras tanto).',
            esDescuento: true,
          ),
          if ((items['descuento_prestamo'] ?? 0) > 0)
            ItemDesglose(
              titulo: 'Préstamo',
              monto: items['descuento_prestamo'],
              info: infoConceptos['descuento_prestamo'],
              descripcion: descripciones['descuento_prestamo'],
              esDescuento: true,
            ),
          ItemDesglose(
            titulo: 'Anticipo de Sueldo',
            monto: items['descuento_anticipo'] ?? 0,
            info: infoConceptos['descuento_anticipo'],
            descripcion: descripciones['descuento_anticipo'],
            esDescuento: true,
          ),
          const SizedBox(height: 4),
          ItemDesglose(
            titulo: 'Total descuentos',
            monto: resultado['total_descuentos'],
            info: infoConceptos['total_descuentos'],
            descripcion: 'Suma de todos los descuentos aplicados este período.',
            esDescuento: true,
            destacado: true,
          ),

          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.exitoFondo,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ItemDesglose(
                  titulo: 'LÍQUIDO A PAGAR',
                  monto: resultado['liquido_a_pagar'],
                  info: infoConceptos['liquido_a_pagar'],
                  descripcion: descripciones['liquido_a_pagar'],
                  destacado: true,
                ),
                if (resultado['liquido_a_pagar_palabras'] != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '(${resultado['liquido_a_pagar_palabras']})',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF166534),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
