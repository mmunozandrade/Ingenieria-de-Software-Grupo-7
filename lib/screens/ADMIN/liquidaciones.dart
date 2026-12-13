import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/ADMIN/alertasPreCierre.dart';
import 'package:aconcagua/screens/ADMIN/calculoLiquidacionWizardNuevo.dart';
import 'package:aconcagua/screens/ADMIN/cargaArchivos.dart';
import 'package:aconcagua/screens/ADMIN/informeConsolidadoCostos.dart';
import 'package:aconcagua/screens/ADMIN/informeConsolidadoRemuneraciones.dart';
import 'package:aconcagua/screens/ADMIN/informeRemuneraciones.dart';
import 'package:aconcagua/screens/ADMIN/liquidacionHonorario.dart';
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

/// Liquidaciones: el recorrido mensual de RR. HH. en 4 pasos.
///
/// 1) Revisar las alertas del periodo → 2) Calcular (planilla u honorarios; el
/// asistente termina en el cierre) → 3) Generar los informes → 4) Publicar los
/// archivos. Arriba se ve el estado del periodo (alertas pendientes) para saber
/// si se puede cerrar.
class LiquidacionesScreen extends StatefulWidget {
  const LiquidacionesScreen({super.key});

  @override
  State<LiquidacionesScreen> createState() => _LiquidacionesScreenState();
}

class _LiquidacionesScreenState extends State<LiquidacionesScreen> {
  DateTime _periodo = DateTime(DateTime.now().year, DateTime.now().month);
  bool _cargandoAlertas = true;
  int? _alertas; // null = no se pudo leer

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    setState(() {
      _cargandoAlertas = true;
      _alertas = null;
    });
    final periodo =
        '${_periodo.month.toString().padLeft(2, '0')}/${_periodo.year}';
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .get(
            Uri.parse(
              '$_apiUrl/admin/alertas-pre-cierre?periodo=${Uri.encodeComponent(periodo)}',
            ),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 25));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      setState(() {
        _alertas = data['success'] == true
            ? ((data['total_alertas'] ??
                          (data['alertas'] as List?)?.length ??
                          0)
                      as num)
                  .toInt()
            : null;
      });
    } on TimeoutException {
      // sin dato: se muestra "no disponible"
    } catch (_) {
      // sin dato
    } finally {
      if (mounted) setState(() => _cargandoAlertas = false);
    }
  }

  void _moverMes(int delta) {
    setState(() => _periodo = DateTime(_periodo.year, _periodo.month + delta));
    _cargarAlertas();
  }

  void _abrir(Widget pantalla) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => pantalla),
  ).then((_) => _cargarAlertas());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Liquidaciones',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _estadoPeriodo(),
              const SizedBox(height: 22),
              _paso(
                1,
                'Revisa las alertas',
                'Detecta trabajadores sin liquidación calculada, montos inusuales y otras inconsistencias antes de cerrar.',
                [
                  _TarjetaAccion(
                    icono: Icons.fact_check_outlined,
                    titulo: 'Alertas pre-cierre',
                    descripcion:
                        'Validaciones del periodo con la acción correctiva sugerida.',
                    etiqueta: _etiquetaAlertas(),
                    onTap: () => _abrir(const AlertasPreCierreScreen()),
                  ),
                ],
              ),
              _paso(
                2,
                'Calcula las liquidaciones',
                'Elige según el tipo de contrato. El asistente guía el registro paso a paso y termina en el cierre del periodo.',
                [
                  _TarjetaAccion(
                    icono: Icons.calculate_outlined,
                    titulo: 'Liquidación de planilla',
                    descripcion:
                        'Contrato Indefinido, Plazo Fijo o Por Obra: registro completo paso a paso hasta el cierre.',
                    onTap: () =>
                        _abrir(const CalculoLiquidacionWizardNuevoScreen()),
                  ),
                  _TarjetaAccion(
                    icono: Icons.receipt_outlined,
                    titulo: 'Liquidación de honorarios',
                    descripcion:
                        'Contrato Honorario (boleta): honorario bruto menos la retención de impuesto.',
                    onTap: () => _abrir(const LiquidacionHonorarioScreen()),
                  ),
                ],
              ),
              _paso(
                3,
                'Genera los informes',
                'Exporta lo que necesitas para contabilidad y gerencia.',
                [
                  _TarjetaAccion(
                    icono: Icons.description_outlined,
                    titulo: 'Informe de remuneraciones',
                    descripcion: 'Por trabajador y periodo (Excel o PDF).',
                    onTap: () => _abrir(const InformeRemuneracionesScreen()),
                  ),
                  _TarjetaAccion(
                    icono: Icons.groups_outlined,
                    titulo: 'Consolidado de remuneraciones',
                    descripcion:
                        'Costo trabajador vs. costo empleador de todos, con el total del periodo.',
                    onTap: () =>
                        _abrir(const InformeConsolidadoRemuneracionesScreen()),
                  ),
                  _TarjetaAccion(
                    icono: Icons.account_balance_outlined,
                    titulo: 'Consolidado de costos',
                    descripcion: 'Costo total del empleador del periodo.',
                    onTap: () => _abrir(const InformeConsolidadoCostosScreen()),
                  ),
                ],
              ),
              _paso(
                4,
                'Publica los archivos',
                'Sube las liquidaciones para que cada trabajador las vea en "Mis liquidaciones".',
                [
                  _TarjetaAccion(
                    icono: Icons.upload_file_outlined,
                    titulo: 'Carga de archivos',
                    descripcion:
                        'Importar liquidaciones masivamente (PDF o Excel).',
                    onTap: () => _abrir(const CargaMasivaArchivosPage()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _etiquetaAlertas() {
    if (_cargandoAlertas) return null;
    if (_alertas == null) return 'No disponible';
    return _alertas == 0 ? 'Sin alertas' : '$_alertas por revisar';
  }

  Widget _estadoPeriodo() {
    final listo = _alertas == 0;
    final nombre = '${_meses[_periodo.month - 1]} ${_periodo.year}';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_note_outlined, color: AppColors.tealTexto),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Estado del periodo',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.texto,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Mes anterior',
                onPressed: () => _moverMes(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  nombre,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.texto,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Mes siguiente',
                onPressed: () => _moverMes(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_cargandoAlertas)
            const LinearProgressIndicator()
          else
            AvisoPanel(
              texto: _alertas == null
                  ? 'No se pudo consultar el estado de $nombre. Puedes seguir trabajando; vuelve a intentarlo más tarde.'
                  : listo
                  ? 'Sin alertas pendientes en $nombre: se puede proceder con el cierre.'
                  : '$_alertas alerta${_alertas == 1 ? '' : 's'} pendiente${_alertas == 1 ? '' : 's'} en $nombre. Revísalas antes de cerrar el periodo.',
              icono: _alertas == null
                  ? Icons.help_outline
                  : (listo
                        ? Icons.check_circle_outline
                        : Icons.warning_amber_rounded),
              color: _alertas == null
                  ? AppColors.textoSecundario
                  : (listo ? AppColors.exito : AppColors.alerta),
              fondo: _alertas == null
                  ? AppColors.campo
                  : (listo ? AppColors.exitoFondo : AppColors.alertaFondo),
            ),
        ],
      ),
    );
  }

  Widget _paso(int n, String titulo, String ayuda, List<Widget> tarjetas) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  color: AppColors.navy,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$n',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Paso $n · $titulo',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.texto,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 4, bottom: 12),
            child: Text(
              ayuda,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textoSecundario,
                height: 1.4,
              ),
            ),
          ),
          Wrap(spacing: 14, runSpacing: 14, children: tarjetas),
        ],
      ),
    );
  }
}

class _TarjetaAccion extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final String? etiqueta;
  final VoidCallback onTap;
  const _TarjetaAccion({
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.onTap,
    this.etiqueta,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 316,
      child: Semantics(
        button: true,
        label: '$titulo. $descripcion${etiqueta != null ? '. $etiqueta' : ''}',
        excludeSemantics: true,
        child: Material(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 120),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.teal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icono, color: AppColors.tealTexto),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          titulo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.texto,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.textoSecundario,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    descripcion,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textoSecundario,
                      height: 1.35,
                    ),
                  ),
                  if (etiqueta != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      etiqueta!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: etiqueta == 'Sin alertas'
                            ? AppColors.exito
                            : (etiqueta == 'No disponible'
                                  ? AppColors.textoSecundario
                                  : AppColors.alerta),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
