import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/ADMIN/desgloseLiquidacionWidget.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrl = apiBaseUrl;

const List<String> _meses = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

/// "Mi desglose de sueldo": detalle de haberes y descuentos de una liquidación.
/// Muestra primero lo importante (líquido a pagar, total de haberes y de
/// descuentos) y debajo el detalle concepto por concepto, con el ícono ⓘ que
/// explica cada uno.
class MiDesgloseLiquidacionScreen extends StatefulWidget {
  final int? mesInicial;
  final int? anioInicial;
  const MiDesgloseLiquidacionScreen({
    super.key,
    this.mesInicial,
    this.anioInicial,
  });

  @override
  State<MiDesgloseLiquidacionScreen> createState() =>
      _MiDesgloseLiquidacionScreenState();
}

class _MiDesgloseLiquidacionScreenState
    extends State<MiDesgloseLiquidacionScreen> {
  late int _mes = widget.mesInicial ?? DateTime.now().month;
  late int _anio = widget.anioInicial ?? DateTime.now().year;

  bool _cargando = true;
  String _error = '';
  Map<String, dynamic>? _resultado;

  @override
  void initState() {
    super.initState();
    _consultar();
  }

  Future<void> _consultar() async {
    setState(() {
      _cargando = true;
      _error = '';
      _resultado = null;
    });
    final periodo = '${_mes.toString().padLeft(2, '0')}/$_anio';
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .get(
            Uri.parse(
              '$_apiUrl/mi-desglose-liquidacion?periodo=${Uri.encodeComponent(periodo)}',
            ),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        setState(() => _resultado = data);
      } else {
        setState(
          () => _error = (data['mensaje'] ?? 'No hay datos para este período')
              .toString(),
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _error = 'El servidor tardó demasiado en responder.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo conectar al servidor.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _moverMes(int delta) {
    final d = DateTime(_anio, _mes + delta);
    setState(() {
      _mes = d.month;
      _anio = d.year;
    });
    _consultar();
  }

  /// No hay liquidaciones de meses que aún no llegan: se bloquea la flecha
  /// "mes siguiente" cuando ya se está en el mes actual (o después).
  bool get _esFuturo {
    final h = DateTime.now();
    return !DateTime(_anio, _mes).isBefore(DateTime(h.year, h.month));
  }

  @override
  Widget build(BuildContext context) {
    final anioActual = DateTime.now().year;
    final anios = List<int>.generate(11, (i) => anioActual - i);
    if (!anios.contains(_anio)) anios.add(_anio);

    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Mi desglose de sueldo',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Selector de periodo: flechas + mes + año
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.superficie,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borde),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    IconButton.outlined(
                      tooltip: 'Mes anterior',
                      onPressed: _cargando ? null : () => _moverMes(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<int>(
                        initialValue: _mes,
                        isDense: true,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Mes'),
                        items: [
                          for (var i = 0; i < 12; i++)
                            DropdownMenuItem(
                              value: i + 1,
                              child: Text(_meses[i]),
                            ),
                        ],
                        onChanged: (v) {
                          setState(() => _mes = v ?? _mes);
                          _consultar();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: DropdownButtonFormField<int>(
                        initialValue: _anio,
                        isDense: true,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Año'),
                        items: [
                          for (final a in anios)
                            DropdownMenuItem(value: a, child: Text('$a')),
                        ],
                        onChanged: (v) {
                          setState(() => _anio = v ?? _anio);
                          _consultar();
                        },
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Mes siguiente',
                      onPressed: _cargando || _esFuturo
                          ? null
                          : () => _moverMes(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_cargando)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error.isNotEmpty)
                _sinDatos()
              else if (_resultado != null) ...[
                _resumen(_resultado!),
                const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Toca el ícono ⓘ junto a cada concepto para ver qué significa y cómo se calculó.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                ),
                TarjetaDesgloseLiquidacion(resultado: _resultado!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sinDatos() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        const Icon(
          Icons.receipt_long_outlined,
          size: 52,
          color: AppColors.placeholder,
        ),
        const SizedBox(height: 12),
        Text(
          'No hay desglose para ${_meses[_mes - 1]} $_anio',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.texto,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _error,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textoSecundario),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _consultar,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
      ],
    ),
  );

  int _num(dynamic v) => v is num ? v.round() : (int.tryParse('$v') ?? 0);

  Widget _resumen(Map<String, dynamic> r) {
    final haberes = _num(r['total_haberes']);
    final descuentos = _num(r['total_descuentos']);
    final liquido = _num(r['liquido_a_pagar']);
    return FilaIndicadores(
      hijos: [
        TarjetaIndicador(
          valor: '\$${formatearMiles(liquido)}',
          etiqueta: 'Líquido a pagar',
          detalle: '${_meses[_mes - 1]} $_anio',
          icono: Icons.payments_outlined,
          color: AppColors.exito,
        ),
        TarjetaIndicador(
          valor: '\$${formatearMiles(haberes)}',
          etiqueta: 'Total haberes',
          detalle: 'lo que se te paga',
          icono: Icons.add_circle_outline,
          color: AppColors.info,
        ),
        TarjetaIndicador(
          valor: '\$${formatearMiles(descuentos)}',
          etiqueta: 'Total descuentos',
          detalle: 'previsión, salud, impuestos',
          icono: Icons.remove_circle_outline,
          color: AppColors.alerta,
        ),
      ],
    );
  }
}
