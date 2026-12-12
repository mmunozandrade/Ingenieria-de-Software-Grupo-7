import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/utils/formato.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:aconcagua/widgets/paso_beneficio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrl = apiBaseUrl;

/// Balance de vacaciones del trabajador.
///
/// Muestra qué tiene (acumulado, usado, disponible), si hay riesgo por el
/// Art. 70, cómo va su beneficio progresivo (Art. 68) paso a paso, cómo se
/// calculó todo, y permite compensar días progresivos en efectivo. El servidor
/// es la autoridad: recalcula saldos y el monto de la compensación.
class BalanceVacaciones extends StatefulWidget {
  const BalanceVacaciones({super.key});

  @override
  State<BalanceVacaciones> createState() => _BalanceVacacionesState();
}

class _BalanceVacacionesState extends State<BalanceVacaciones> {
  Map<String, dynamic>? _b;
  List<dynamic> _compensaciones = [];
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
      final h = {'Authorization': 'Bearer $token'};
      final r = await Future.wait([
        http.get(Uri.parse('$_apiUrl/mi-balance-vacaciones'), headers: h),
        http.get(
          Uri.parse('$_apiUrl/mis-compensaciones-progresivas'),
          headers: h,
        ),
      ]).timeout(const Duration(seconds: 20));
      final bal = jsonDecode(r[0].body);
      final comp = jsonDecode(r[1].body);
      if (!mounted) return;
      if (bal['success'] == true) {
        setState(() {
          _b = bal;
          _compensaciones = comp['success'] == true
              ? (comp['compensaciones'] as List? ?? [])
              : [];
        });
      } else {
        setState(
          () => _error = (bal['mensaje'] ?? 'Error al cargar').toString(),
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

  void _aviso(String t, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t),
        backgroundColor: ok ? AppColors.exito : AppColors.error,
      ),
    );
  }

  // ── Compensación en efectivo ───────────────────────────────
  Future<void> _abrirCompensacion() async {
    final disponibles = _n('dias_progresivos');
    final sueldo = ((_b?['sueldo_base']) ?? 0).toDouble();
    if (disponibles <= 0) {
      _aviso(
        'No tienes días progresivos disponibles para compensar.',
        ok: false,
      );
      return;
    }
    final enviar = await showDialog<int>(
      context: context,
      builder: (ctx) =>
          _DialogoCompensacion(disponibles: disponibles, sueldo: sueldo),
    );
    if (enviar == null || !mounted) return;
    await _enviarCompensacion(enviar, sueldo / 30 * enviar);
  }

  Future<void> _enviarCompensacion(int dias, double monto) async {
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .post(
            Uri.parse('$_apiUrl/solicitar-compensacion-progresiva'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'dias_a_compensar': dias,
              'monto_calculado': monto.round(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (data['success'] == true) {
        _aviso('Solicitud enviada. Queda pendiente de aprobación.');
        await _cargar();
      } else {
        _aviso(
          (data['mensaje'] ?? 'No se pudo enviar la solicitud').toString(),
          ok: false,
        );
      }
    } catch (_) {
      _aviso('No se pudo conectar al servidor.', ok: false);
    }
  }

  // ── Interfaz ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Balance de vacaciones',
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
          : _b == null
          ? const Center(child: Text('Sin datos disponibles'))
          : _contenido(),
    );
  }

  Widget _tarjeta(String titulo, IconData icono, Widget hijo, {String? sub}) {
    return Container(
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
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(
              sub,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 16),
          hijo,
        ],
      ),
    );
  }

  Widget _contenido() {
    final acumulados = _n('dias_acumulados');
    final usados = _n('dias_utilizados');
    final disponibles = _n('dias_disponibles');
    final excedido = _b!['saldo_excedido'] == true;
    final alertaArt70 = _b!['alerta_articulo_70'] == true;
    final bloqueoArt70 = _b!['bloqueo_articulo_70'] == true;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilaIndicadores(
              hijos: [
                TarjetaIndicador(
                  valor: '$disponibles',
                  etiqueta: 'Días disponibles',
                  detalle: excedido ? 'saldo excedido' : 'para usar hoy',
                  icono: Icons.beach_access_outlined,
                  color: excedido ? AppColors.error : AppColors.exito,
                ),
                TarjetaIndicador(
                  valor: '$usados',
                  etiqueta: 'Días utilizados',
                  detalle: 'vacaciones aprobadas',
                  icono: Icons.event_available_outlined,
                  color: AppColors.info,
                ),
                TarjetaIndicador(
                  valor: '$acumulados',
                  etiqueta: 'Días acumulados',
                  detalle: 'desde tu ingreso',
                  icono: Icons.savings_outlined,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (excedido)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: AvisoPanel(
                  texto:
                      'Saldo excedido: los días utilizados superan los acumulados. Contacta a Recursos Humanos.',
                  icono: Icons.error_outline,
                  color: AppColors.error,
                  fondo: AppColors.errorFondo,
                ),
              ),
            if (bloqueoArt70 || alertaArt70)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AvisoPanel(
                  icono: Icons.warning_amber_rounded,
                  texto: bloqueoArt70
                      ? 'Art. 70: tienes acumulados ${_n('periodos_acumulados_art70')} periodos de vacaciones sin tomar; la ley solo permite acumular dos consecutivos. Conversa con tu jefatura para programar tu descanso.'
                      : 'Art. 70: ya tienes acumulados dos periodos de vacaciones. Programa un descanso pronto para no perder la posibilidad de acumular.',
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SolicitudVacaciones(),
                    ),
                  ).then((_) => _cargar()),
                  icon: const Icon(Icons.add),
                  label: const Text('Solicitar vacaciones'),
                ),
              ),
            ),
            _tarjeta(
              'Vacaciones normales',
              Icons.beach_access_outlined,
              _normales(acumulados, usados),
              sub: 'Art. 67 del Código del Trabajo · 15 días hábiles por año',
            ),
            _tarjeta(
              'Vacaciones progresivas',
              Icons.trending_up,
              _progresivas(),
              sub:
                  'Art. 68 · días adicionales para quien acumula antigüedad y cotizaciones',
            ),
            if (_compensaciones.isNotEmpty)
              _tarjeta(
                'Mis compensaciones',
                Icons.payments_outlined,
                Column(
                  children: [for (final c in _compensaciones) _compensacion(c)],
                ),
              ),
            _detalle(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Última actualización: ${_b!['ultima_actualizacion'] ?? '—'}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textoSecundario,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _normales(int acumulados, int usados) {
    final pct = acumulados <= 0 ? 0.0 : (usados / acumulados).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Has usado $usados de $acumulados días acumulados',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 12,
              backgroundColor: AppColors.borde,
              color: AppColors.info,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Has usado $usados de $acumulados días acumulados (${(pct * 100).round()}%).',
          style: const TextStyle(color: AppColors.textoEtiqueta),
        ),
      ],
    );
  }

  Widget _paso(
    int numero,
    String titulo,
    String detalle,
    bool listo, {
    double? progreso,
  }) => PasoBeneficio(
    numero: numero,
    titulo: titulo,
    detalle: detalle,
    listo: listo,
    progreso: progreso,
  );

  Widget _progresivas() {
    final cumple = _b!['cumple_progresivos'] == true;
    final previos = _n('meses_previos');
    final faltantes = _n('meses_faltantes');
    final dias = _n('dias_progresivos');
    final inicio = (_b!['fecha_inicio_beneficio'] ?? '—').toString();
    final anos = _n('anos_desde_inicio');
    final previosListos = previos >= 120;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _paso(
          1,
          'Diez años de cotizaciones',
          previosListos
              ? 'Acreditas $previos meses de cotizaciones previas (se consideran hasta 120).'
              : 'Acreditas $previos de 120 meses de cotizaciones previas.',
          previosListos,
          progreso: previos / 120,
        ),
        _paso(
          2,
          'Tres años de antigüedad en la clínica',
          cumple
              ? 'El beneficio comenzó el $inicio; llevas $anos año${anos == 1 ? '' : 's'} con él.'
              : 'Te faltan $faltantes meses para comenzar el beneficio (fecha estimada: $inicio).',
          cumple,
        ),
        _paso(
          3,
          'Días progresivos devengados',
          cumple
              ? 'Cada aniversario del beneficio suma días: 1 en los primeros 3 años, 2 entre el 4.º y el 6.º, y así sucesivamente.'
              : 'Cuando cumplas los pasos anteriores comenzarás a devengar días.',
          cumple && dias > 0,
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.infoFondo,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up, color: AppColors.info),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$dias día${dias == 1 ? '' : 's'} progresivo${dias == 1 ? '' : 's'} disponible${dias == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.info,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (dias > 0) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SolicitudVacaciones(),
                  ),
                ).then((_) => _cargar()),
                icon: const Icon(Icons.beach_access_outlined),
                label: const Text('Usarlos como vacaciones'),
              ),
              FilledButton.icon(
                onPressed: _abrirCompensacion,
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Compensar en efectivo'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _compensacion(dynamic c) {
    final e = (c['estado'] ?? 'Pendiente').toString().toLowerCase();
    // El servidor envía "Aprobado/Rechazado"; antes la pantalla esperaba
    // "Aprobada/Rechazada" y mostraba las aprobadas como pendientes.
    final (texto, icono, color, fondo) = e.startsWith('aprob')
        ? (
            'Aprobada',
            Icons.check_circle_outline,
            AppColors.exito,
            AppColors.exitoFondo,
          )
        : e.startsWith('rechaz')
        ? (
            'Rechazada',
            Icons.cancel_outlined,
            AppColors.error,
            AppColors.errorFondo,
          )
        : (
            'Pendiente',
            Icons.hourglass_bottom,
            AppColors.alerta,
            AppColors.alertaFondo,
          );
    final obs = (c['observacion'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.campo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${c['dias_compensados']} días · \$${formatearMiles(c['monto_clp'])}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.texto,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: fondo,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icono, size: 15, color: color),
                    const SizedBox(width: 4),
                    Text(
                      texto,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Solicitada el ${c['fecha_solicitud']}',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textoSecundario,
            ),
          ),
          if (obs.isNotEmpty)
            Text(
              'Observación: $obs',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textoEtiqueta,
              ),
            ),
        ],
      ),
    );
  }

  Widget _fila(String etiqueta, String valor, {bool fuerte = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              etiqueta,
              style: const TextStyle(color: AppColors.textoSecundario),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            valor,
            style: TextStyle(
              fontWeight: fuerte ? FontWeight.w800 : FontWeight.w600,
              color: AppColors.texto,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detalle() {
    final meses = _n('meses_clinica');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: const Icon(
            Icons.calculate_outlined,
            color: AppColors.tealTexto,
          ),
          title: const Text(
            '¿Cómo se calcularon mis días?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.texto,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          children: [
            _fila('Fecha de ingreso', '${_b!['fecha_ingreso'] ?? '—'}'),
            _fila('Meses en la clínica', '$meses'),
            _fila('Meses de cotizaciones previas', '${_n('meses_previos')}'),
            _fila('Factor (Art. 67)', '1,25 días por mes'),
            _fila('Cálculo', '$meses × 1,25 = ${_b!['acumulado_4dec'] ?? '—'}'),
            _fila('Días acumulados (redondeado)', '${_n('dias_acumulados')}'),
            _fila('Días utilizados', '${_n('dias_utilizados')}'),
            _fila(
              'Días disponibles',
              '${_n('dias_disponibles')}',
              fuerte: true,
            ),
            const SizedBox(height: 8),
            const Text(
              'El factor es de solo lectura: ningún rol, incluido el administrador, puede modificarlo. Las cotizaciones previas solo cuentan para las vacaciones progresivas.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textoSecundario,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Diálogo para elegir cuántos días progresivos compensar. Es un widget propio
/// para que el campo de texto se libere junto con el diálogo (liberarlo antes,
/// mientras la animación de cierre aún corre, provoca errores).
class _DialogoCompensacion extends StatefulWidget {
  final int disponibles;
  final double sueldo;
  const _DialogoCompensacion({required this.disponibles, required this.sueldo});

  @override
  State<_DialogoCompensacion> createState() => _DialogoCompensacionState();
}

class _DialogoCompensacionState extends State<_DialogoCompensacion> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texto = _ctrl.text.trim();
    final n = int.tryParse(texto);
    String? error;
    if (texto.isNotEmpty) {
      if (n == null || n <= 0) {
        error = 'Ingresa un número entero positivo';
      } else if (n > widget.disponibles) {
        error = 'No puedes superar tus ${widget.disponibles} días disponibles';
      }
    }
    final valido = n != null && error == null;
    final monto = valido ? (widget.sueldo / 30 * n) : 0.0;
    return AlertDialog(
      title: const Text('Compensar días progresivos'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvisoPanel(
                texto:
                    'Tienes ${widget.disponibles} días progresivos disponibles. Sueldo base: \$${formatearMiles(widget.sueldo)}.',
                icono: Icons.info_outline,
                color: AppColors.info,
                fondo: AppColors.infoFondo,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _ctrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Días a compensar',
                  hintText: 'Ej: 3',
                  errorText: error,
                ),
              ),
              if (valido) ...[
                const SizedBox(height: 14),
                AvisoPanel(
                  texto:
                      '(\$${formatearMiles(widget.sueldo)} ÷ 30) × $n días = \$${formatearMiles(monto)} aprox.\nEl monto final lo calcula el sistema al registrar la solicitud.',
                  icono: Icons.payments_outlined,
                  color: AppColors.exito,
                  fondo: AppColors.exitoFondo,
                ),
                const SizedBox(height: 8),
                const Text(
                  'La solicitud queda pendiente de aprobación del administrador. Mientras tanto esos días quedan reservados.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textoSecundario,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: valido ? () => Navigator.pop(context, n) : null,
          child: const Text('Solicitar'),
        ),
      ],
    );
  }
}
