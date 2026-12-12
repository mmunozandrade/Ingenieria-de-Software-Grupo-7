import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/balanceVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:aconcagua/widgets/paso_beneficio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrl = apiBaseUrl;

/// Vacaciones progresivas (Art. 68 del Código del Trabajo).
///
/// Explica de forma visual si el trabajador cumple los requisitos, desde
/// cuándo rige su beneficio y qué días ya se devengaron y cuáles vendrán, y
/// lleva directo a usarlos o compensarlos. La **línea de tiempo es una
/// proyección referencial** calculada con la regla vigente; el saldo oficial
/// lo calcula siempre el servidor.
class VacacionesProgresivas extends StatefulWidget {
  const VacacionesProgresivas({super.key});

  @override
  State<VacacionesProgresivas> createState() => _VacacionesProgresivasState();
}

class _Aniversario {
  final DateTime fecha;
  final int numero; // 0 = inicio del beneficio
  final int dias;
  const _Aniversario(this.fecha, this.numero, this.dias);
}

class _VacacionesProgresivasState extends State<VacacionesProgresivas> {
  Map<String, dynamic>? _b;
  bool _cargando = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .get(
            Uri.parse('$_apiUrl/mi-balance-vacaciones'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        setState(() => _b = data);
      } else {
        setState(
          () => _error = (data['mensaje'] ?? 'No se pudo obtener tu balance')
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

  int _n(String k) => ((_b?[k]) ?? 0) is num ? ((_b?[k]) ?? 0).round() : 0;

  DateTime? _fecha(String? s) {
    final p = (s ?? '').split('/');
    if (p.length != 3) return null;
    final d = int.tryParse(p[0]),
        m = int.tryParse(p[1]),
        a = int.tryParse(p[2]);
    if (d == null || m == null || a == null) return null;
    return DateTime(a, m, d);
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Aniversarios desde el inicio del beneficio: cada uno suma
  /// (años completos ÷ 3) + 1 días. Se muestran los vividos y los próximos 3.
  List<_Aniversario> _linea(DateTime inicio) {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final lista = <_Aniversario>[];
    var futuros = 0;
    for (var n = 0; n < 60 && futuros < 3; n++) {
      final f = DateTime(inicio.year + n, inicio.month, inicio.day);
      lista.add(_Aniversario(f, n, n ~/ 3 + 1));
      if (f.isAfter(hoy)) futuros++;
    }
    return lista;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Vacaciones progresivas',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargar,
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvisoPanel(
                      texto: _error,
                      icono: Icons.cloud_off_outlined,
                      color: AppColors.error,
                      fondo: AppColors.errorFondo,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _cargar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : _contenido(),
    );
  }

  Widget _tarjeta(String titulo, IconData icono, Widget hijo) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(20),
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
            Icon(icono, color: AppColors.tealTexto),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.texto,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        hijo,
      ],
    ),
  );

  Widget _contenido() {
    final cumple = _b!['cumple_progresivos'] == true;
    final dias = _n('dias_progresivos');
    final previos = _n('meses_previos');
    final faltantes = _n('meses_faltantes');
    final anos = _n('anos_desde_inicio');
    final inicio = _fecha(_b!['fecha_inicio_beneficio']?.toString());

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AvisoPanel(
              texto: cumple
                  ? 'Cumples los requisitos del Art. 68. Tu beneficio rige desde el ${_b!['fecha_inicio_beneficio']}.'
                  : 'Aún no cumples los requisitos del Art. 68. Te faltan $faltantes meses para comenzar a devengar días progresivos.',
              icono: cumple ? Icons.verified_outlined : Icons.hourglass_bottom,
              color: cumple ? AppColors.exito : AppColors.alerta,
              fondo: cumple ? AppColors.exitoFondo : AppColors.alertaFondo,
            ),
            const SizedBox(height: 16),
            FilaIndicadores(
              hijos: [
                TarjetaIndicador(
                  valor: '$dias',
                  etiqueta: 'Días progresivos disponibles',
                  detalle: dias > 0
                      ? 'puedes usarlos o compensarlos'
                      : 'sin saldo por ahora',
                  icono: Icons.trending_up,
                  color: AppColors.info,
                ),
                TarjetaIndicador(
                  valor: cumple ? '$anos' : '—',
                  etiqueta: 'Años con el beneficio',
                  detalle: cumple
                      ? 'desde ${_b!['fecha_inicio_beneficio']}'
                      : 'aún no comienza',
                  icono: Icons.timeline,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (dias > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SolicitudVacaciones(),
                        ),
                      ).then((_) => _cargar()),
                      icon: const Icon(Icons.beach_access_outlined),
                      label: const Text('Usarlos como vacaciones'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BalanceVacaciones(),
                        ),
                      ).then((_) => _cargar()),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Compensar en efectivo'),
                    ),
                  ],
                ),
              ),
            _tarjeta(
              'Requisitos',
              Icons.fact_check_outlined,
              Column(
                children: [
                  PasoBeneficio(
                    numero: 1,
                    titulo: 'Diez años de cotizaciones',
                    detalle: previos >= 120
                        ? 'Acreditas $previos meses de cotizaciones previas (se consideran hasta 120).'
                        : 'Acreditas $previos de 120 meses de cotizaciones previas. Si tienes más, pide a RRHH que registre tu certificado de AFP.',
                    listo: previos >= 120,
                    progreso: previos / 120,
                  ),
                  PasoBeneficio(
                    numero: 2,
                    titulo: 'Tres años de antigüedad en la clínica',
                    detalle: cumple
                        ? 'Cumplido: el beneficio comenzó el ${_b!['fecha_inicio_beneficio']}.'
                        : 'Fecha estimada de inicio: ${_b!['fecha_inicio_beneficio'] ?? '—'}.',
                    listo: cumple,
                  ),
                ],
              ),
            ),
            if (inicio != null)
              _tarjeta(
                'Línea de tiempo del beneficio',
                Icons.timeline,
                _lineaDeTiempo(inicio),
              ),
            _tarjeta(
              '¿Cómo funciona?',
              Icons.help_outline,
              const Text(
                'Quien acredita 10 años de cotizaciones y 3 años con el empleador actual tiene derecho a días adicionales de feriado: 1 día por cada aniversario durante los primeros 3 años del beneficio, 2 durante los 3 siguientes, y así sucesivamente. Los días se acumulan año a año.\n\nSi presentas tu certificado de cotizaciones (AFP) después de un aniversario, ese día no se devenga. Por eso conviene entregarlo a RRHH apenas lo tengas.',
                style: TextStyle(color: AppColors.textoEtiqueta, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lineaDeTiempo(DateTime inicio) {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final filas = _linea(inicio);
    var proximoMarcado = false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final a in filas)
          Builder(
            builder: (_) {
              final pasado = !a.fecha.isAfter(hoy);
              final esProximo = !pasado && !proximoMarcado;
              if (esProximo) proximoMarcado = true;
              final (icono, color, estado) = pasado
                  ? (Icons.check_circle, AppColors.exito, 'Devengado')
                  : esProximo
                  ? (Icons.flag_circle_outlined, AppColors.info, 'Próximo')
                  : (
                      Icons.radio_button_unchecked,
                      AppColors.textoSecundario,
                      'Futuro',
                    );
              return Semantics(
                container: true,
                label:
                    '${_fmt(a.fecha)}: suma ${a.dias} día${a.dias == 1 ? '' : 's'}, $estado',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(icono, color: color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          a.numero == 0
                              ? '${_fmt(a.fecha)} · inicio del beneficio'
                              : '${_fmt(a.fecha)} · aniversario ${a.numero}',
                          style: TextStyle(
                            fontWeight: esProximo
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: AppColors.texto,
                          ),
                        ),
                      ),
                      Text(
                        '+${a.dias} día${a.dias == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 78,
                        child: Text(
                          estado,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Proyección referencial según la regla vigente. El saldo oficial lo calcula el sistema y puede diferir si presentaste tu certificado de AFP después de algún aniversario.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textoSecundario,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
