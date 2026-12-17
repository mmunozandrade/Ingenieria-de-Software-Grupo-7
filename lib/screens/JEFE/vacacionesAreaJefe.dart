import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrlVacJefe = apiBaseUrl;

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

/// Porcentaje del equipo ausente desde el cual se avisa baja cobertura.
const double _umbralCobertura = 0.3;

DateTime? _parseFecha(String? s) {
  final p = (s ?? '').split('/');
  if (p.length != 3) return null;
  final d = int.tryParse(p[0]), m = int.tryParse(p[1]), a = int.tryParse(p[2]);
  if (d == null || m == null || a == null) return null;
  return DateTime(a, m, d);
}

class _Estado {
  final IconData icono;
  final Color color;
  final Color fondo;
  const _Estado(this.icono, this.color, this.fondo);
}

_Estado _estadoVista(String e) => switch (e) {
  'Aprobada' => const _Estado(
    Icons.check_circle_outline,
    AppColors.exito,
    AppColors.exitoFondo,
  ),
  'Rechazada' => const _Estado(
    Icons.cancel_outlined,
    AppColors.error,
    AppColors.errorFondo,
  ),
  'Cancelada' => const _Estado(
    Icons.block,
    AppColors.textoSecundario,
    Color(0xFFF1F5F9),
  ),
  _ => const _Estado(
    Icons.hourglass_bottom,
    AppColors.alerta,
    AppColors.alertaFondo,
  ),
};

/// Vacaciones del área (jefe): calendario del equipo con cobertura por día y
/// acceso al historial y saldos de cada trabajador. Es de solo lectura: la
/// aprobación la hace Recursos Humanos.
class VacacionesAreaJefe extends StatefulWidget {
  const VacacionesAreaJefe({super.key});

  @override
  State<VacacionesAreaJefe> createState() => _VacacionesAreaJefeState();
}

class _VacacionesAreaJefeState extends State<VacacionesAreaJefe> {
  bool _cargando = true;
  String _error = '';
  String _area = '';
  int _pendientes = 0;
  int _enVacaciones = 0;
  List<Map<String, dynamic>> _equipo = [];
  List<Map<String, dynamic>> _solicitudes = [];
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  String _busqueda = '';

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
        http.get(Uri.parse('$_apiUrlVacJefe/jefe/panel-resumen'), headers: h),
        http.get(Uri.parse('$_apiUrlVacJefe/jefe/vacaciones-area'), headers: h),
      ]).timeout(const Duration(seconds: 20));
      final resumen = jsonDecode(r[0].body);
      final area = jsonDecode(r[1].body);
      if (!mounted) return;
      if (resumen['success'] != true) {
        setState(
          () => _error = (resumen['mensaje'] ?? 'No se pudo cargar tu equipo')
              .toString(),
        );
        return;
      }
      setState(() {
        _area = (resumen['departamento'] ?? '').toString();
        _pendientes = (resumen['solicitudes_pendientes'] ?? 0) as int;
        _enVacaciones = (resumen['en_vacaciones'] ?? 0) as int;
        _equipo = List<Map<String, dynamic>>.from(
          resumen['trabajadores'] ?? [],
        );
        _solicitudes = area['success'] == true
            ? List<Map<String, dynamic>>.from(area['solicitudes'] ?? [])
            : [];
      });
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

  // ── Ausencias del mes ──────────────────────────────────────
  /// nombre -> día del mes -> 'Aprobada' | 'Pendiente'
  Map<String, Map<int, String>> _ausencias() {
    final res = <String, Map<int, String>>{};
    final primero = DateTime(_mes.year, _mes.month, 1);
    final ultimo = DateTime(_mes.year, _mes.month + 1, 0);
    for (final s in _solicitudes) {
      final estado = s['estado'];
      if (estado != 'Aprobada' && estado != 'Pendiente') continue;
      final ini = _parseFecha(s['fecha_inicio']?.toString());
      final fin = _parseFecha(s['fecha_fin']?.toString());
      if (ini == null || fin == null) continue;
      final mapa = res.putIfAbsent('${s['nombre']}', () => {});
      for (var d = ini; !d.isAfter(fin); d = d.add(const Duration(days: 1))) {
        if (d.isBefore(primero) || d.isAfter(ultimo) || d.weekday > 5) continue;
        // Aprobada prevalece sobre pendiente en un mismo día.
        if (mapa[d.day] != 'Aprobada') mapa[d.day] = estado as String;
      }
    }
    return res;
  }

  void _cambiarMes(int delta) =>
      setState(() => _mes = DateTime(_mes.year, _mes.month + delta));

  List<Map<String, dynamic>> get _equipoFiltrado {
    final q = _busqueda.trim().toLowerCase();
    if (q.isEmpty) return _equipo;
    return _equipo
        .where((t) => '${t['nombre']} ${t['cargo']}'.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Vacaciones del área',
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

  Widget _contenido() {
    final ausencias = _ausencias();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_area.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Área: $_area',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textoEtiqueta,
                  ),
                ),
              ),
            FilaIndicadores(
              hijos: [
                TarjetaIndicador(
                  valor: '${_equipo.length}',
                  etiqueta: 'Personas en el equipo',
                  icono: Icons.groups_outlined,
                ),
                TarjetaIndicador(
                  valor: '$_enVacaciones',
                  etiqueta: 'De vacaciones hoy',
                  detalle: _enVacaciones == 0
                      ? 'equipo completo'
                      : 'ausentes hoy',
                  icono: Icons.beach_access_outlined,
                  color: AppColors.info,
                ),
                TarjetaIndicador(
                  valor: '$_pendientes',
                  etiqueta: 'Solicitudes pendientes',
                  detalle: _pendientes == 0
                      ? 'ninguna'
                      : 'las resuelve RR. HH.',
                  icono: Icons.hourglass_bottom,
                  color: AppColors.alerta,
                ),
              ],
            ),
            const SizedBox(height: 18),
            _calendarioEquipo(ausencias),
            const SizedBox(height: 22),
            const Text(
              'Equipo',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.texto,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _busqueda = v),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre o cargo…',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 12),
            if (_equipoFiltrado.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No hay personas con ese filtro.',
                    style: TextStyle(color: AppColors.textoSecundario),
                  ),
                ),
              )
            else
              for (final t in _equipoFiltrado) _tarjetaTrabajador(t),
          ],
        ),
      ),
    );
  }

  Widget _calendarioEquipo(Map<String, Map<int, String>> ausencias) {
    final diasMes = DateUtils.getDaysInMonth(_mes.year, _mes.month);
    final hoy = DateUtils.dateOnly(DateTime.now());
    // Cobertura: personas con vacaciones APROBADAS ese día.
    final ausentesPorDia = List<int>.generate(diasMes + 1, (d) => 0);
    for (final m in ausencias.values) {
      m.forEach((d, e) {
        if (e == 'Aprobada') ausentesPorDia[d]++;
      });
    }
    final total = _equipo.isEmpty ? 1 : _equipo.length;
    final diasRiesgo = [
      for (var d = 1; d <= diasMes; d++)
        if (ausentesPorDia[d] >= 2 &&
            ausentesPorDia[d] / total >= _umbralCobertura)
          d,
    ];
    final nombres = _equipo.map((t) => '${t['nombre']}').toList();

    Widget celda(int d, String? estado, {required String nombre}) {
      final fecha = DateTime(_mes.year, _mes.month, d);
      final finde = fecha.weekday > 5;
      final esHoy = DateUtils.isSameDay(fecha, hoy);
      final ap = estado == 'Aprobada';
      final pe = estado == 'Pendiente';
      return Container(
        width: 26,
        height: 30,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: ap
              ? AppColors.exito
              : pe
              ? AppColors.alertaFondo
              : (finde ? const Color(0xFFF1F5F9) : AppColors.campo),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: esHoy
                ? AppColors.teal
                : (pe ? AppColors.alerta : Colors.transparent),
            width: esHoy ? 2 : 1,
          ),
        ),
        child: Center(
          child: ap
              ? const Icon(Icons.check, size: 14, color: Colors.white)
              : pe
              ? const Icon(Icons.schedule, size: 13, color: AppColors.alerta)
              : null,
        ),
      );
    }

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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.tealTexto,
                  ),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Calendario del equipo',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.texto,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Mes anterior',
                    onPressed: () => _cambiarMes(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Flexible(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${_meses[_mes.month - 1]} ${_mes.year}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.texto,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Mes siguiente',
                    onPressed: () => _cambiarMes(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (diasRiesgo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AvisoPanel(
                texto:
                    'Baja cobertura: el ${diasRiesgo.take(6).join(', ')}${diasRiesgo.length > 6 ? ' y ${diasRiesgo.length - 6} día(s) más' : ''} de ${_meses[_mes.month - 1].toLowerCase()} hay 2 o más personas (≥ ${(_umbralCobertura * 100).round()}% del equipo) con vacaciones aprobadas.',
                icono: Icons.warning_amber_rounded,
              ),
            ),
          if (nombres.isEmpty)
            const Text(
              'Tu equipo aún no tiene personas asignadas.',
              style: TextStyle(color: AppColors.textoSecundario),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 160),
                      for (var d = 1; d <= diasMes; d++)
                        Container(
                          width: 26,
                          margin: const EdgeInsets.all(1),
                          child: ExcludeSemantics(
                            child: Text(
                              '$d',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight:
                                    DateTime(_mes.year, _mes.month, d).weekday >
                                        5
                                    ? FontWeight.w400
                                    : FontWeight.w700,
                                color: AppColors.textoSecundario,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (final n in nombres)
                    Semantics(
                      container: true,
                      label:
                          '$n: ${(ausencias[n] ?? {}).values.where((e) => e == 'Aprobada').length} días de vacaciones aprobados y ${(ausencias[n] ?? {}).values.where((e) => e == 'Pendiente').length} pendientes en ${_meses[_mes.month - 1].toLowerCase()}',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 160,
                            child: Text(
                              n,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                          ),
                          for (var d = 1; d <= diasMes; d++)
                            celda(d, ausencias[n]?[d], nombre: n),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      const SizedBox(
                        width: 160,
                        child: Text(
                          'Ausentes (aprobadas)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textoSecundario,
                          ),
                        ),
                      ),
                      for (var d = 1; d <= diasMes; d++)
                        Container(
                          width: 26,
                          margin: const EdgeInsets.all(1),
                          child: ExcludeSemantics(
                            child: Text(
                              ausentesPorDia[d] == 0
                                  ? ''
                                  : '${ausentesPorDia[d]}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: diasRiesgo.contains(d)
                                    ? AppColors.alerta
                                    : AppColors.textoSecundario,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: const [
              _Leyenda(
                color: AppColors.exito,
                icono: Icons.check,
                texto: 'Vacaciones aprobadas',
              ),
              _Leyenda(
                color: AppColors.alertaFondo,
                borde: AppColors.alerta,
                icono: Icons.schedule,
                texto: 'Pendiente de RR. HH.',
                iconoColor: AppColors.alerta,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tarjetaTrabajador(Map<String, dynamic> t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => _DetalleTrabajador(trabajador: t),
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borde),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                  child: Text(
                    '${t['nombre']}'.trim().isEmpty
                        ? '?'
                        : '${t['nombre']}'.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t['nombre']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.texto,
                        ),
                      ),
                      Text(
                        '${t['cargo']}, ingresó el ${t['fecha_ingreso']}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Ver saldo e historial',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.tealTexto,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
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

class _Leyenda extends StatelessWidget {
  final Color color;
  final Color? borde;
  final Color? iconoColor;
  final IconData icono;
  final String texto;
  const _Leyenda({
    required this.color,
    required this.icono,
    required this.texto,
    this.borde,
    this.iconoColor,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: borde ?? Colors.transparent),
        ),
        child: Icon(icono, size: 13, color: iconoColor ?? Colors.white),
      ),
      const SizedBox(width: 6),
      Text(
        texto,
        style: const TextStyle(
          fontSize: 12.5,
          color: AppColors.textoSecundario,
        ),
      ),
    ],
  );
}

/// Saldos e historial de un trabajador del área.
class _DetalleTrabajador extends StatefulWidget {
  final Map<String, dynamic> trabajador;
  const _DetalleTrabajador({required this.trabajador});

  @override
  State<_DetalleTrabajador> createState() => _DetalleTrabajadorState();
}

class _DetalleTrabajadorState extends State<_DetalleTrabajador> {
  bool _cargando = true;
  String _error = '';
  Map<String, dynamic> _saldos = {};
  List<Map<String, dynamic>> _solicitudes = [];
  String _estado = 'Todos';
  DateTimeRange? _rango;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  String _iso(DateTime d) => d.toIso8601String().split('T')[0];

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final params = <String, String>{};
      if (_estado != 'Todos') params['estado'] = _estado;
      if (_rango != null) {
        params['fecha_desde'] = _iso(_rango!.start);
        params['fecha_hasta'] = _iso(_rango!.end);
      }
      final r = await http
          .get(
            Uri.parse(
              '$_apiUrlVacJefe/jefe/vacaciones-trabajador/${widget.trabajador['id_empleado']}',
            ).replace(queryParameters: params.isEmpty ? null : params),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        setState(() {
          _saldos = {
            'disponible': data['saldo_disponible'],
            'acumulado': data['saldo_acumulado'],
            'utilizado': data['saldo_utilizado'],
          };
          _solicitudes = List<Map<String, dynamic>>.from(
            data['solicitudes'] ?? [],
          );
        });
      } else {
        setState(
          () => _error = (data['mensaje'] ?? 'Error al cargar el historial')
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

  Future<void> _elegirRango() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2),
      initialDateRange: _rango,
    );
    if (r != null) {
      setState(() => _rango = r);
      _cargar();
    }
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final t = widget.trabajador;
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: Text(
          '${t['nombre']}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${t['cargo']} · ${t['tipo_contrato'] ?? ''}',
                style: const TextStyle(color: AppColors.textoSecundario),
              ),
              const SizedBox(height: 12),
              if (!_cargando && _error.isEmpty)
                FilaIndicadores(
                  hijos: [
                    TarjetaIndicador(
                      valor: '${_saldos['disponible'] ?? 0}',
                      etiqueta: 'Disponibles',
                      icono: Icons.beach_access_outlined,
                      color: AppColors.exito,
                    ),
                    TarjetaIndicador(
                      valor: '${_saldos['utilizado'] ?? 0}',
                      etiqueta: 'Utilizados',
                      icono: Icons.event_available_outlined,
                      color: AppColors.info,
                    ),
                    TarjetaIndicador(
                      valor: '${_saldos['acumulado'] ?? 0}',
                      etiqueta: 'Acumulados',
                      icono: Icons.savings_outlined,
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final e in [
                    'Todos',
                    'Pendiente',
                    'Aprobada',
                    'Rechazada',
                    'Cancelada',
                  ])
                    ChoiceChip(
                      label: Text(e),
                      selected: _estado == e,
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        color: _estado == e
                            ? Colors.white
                            : AppColors.textoEtiqueta,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) {
                        setState(() => _estado = e);
                        _cargar();
                      },
                    ),
                  OutlinedButton.icon(
                    onPressed: _elegirRango,
                    icon: const Icon(Icons.date_range_outlined, size: 18),
                    label: Text(
                      _rango == null
                          ? 'Rango de fechas'
                          : '${_fmt(_rango!.start)} – ${_fmt(_rango!.end)}',
                    ),
                  ),
                  if (_rango != null)
                    TextButton(
                      onPressed: () {
                        setState(() => _rango = null);
                        _cargar();
                      },
                      child: const Text('Quitar rango'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (_cargando)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error.isNotEmpty)
                Column(
                  children: [
                    AvisoPanel(
                      texto: _error,
                      icono: Icons.cloud_off_outlined,
                      color: AppColors.error,
                      fondo: AppColors.errorFondo,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _cargar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                )
              else if (_solicitudes.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No hay solicitudes con ese filtro.',
                      style: TextStyle(color: AppColors.textoSecundario),
                    ),
                  ),
                )
              else
                for (final s in _solicitudes) _fila(s),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(Map<String, dynamic> s) {
    final v = _estadoVista('${s['estado']}');
    final obs = '${s['observacion'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.superficie,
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
                  '${s['fecha_inicio']} → ${s['fecha_fin']}',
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
                  color: v.fondo,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(v.icono, size: 15, color: v.color),
                    const SizedBox(width: 4),
                    Text(
                      '${s['estado']}',
                      style: TextStyle(
                        color: v.color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${s['dias_habiles']} días hábiles · solicitada el ${s['fecha_solicitud']}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textoSecundario,
            ),
          ),
          if (obs.isNotEmpty && obs != '—')
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Observación: $obs',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textoEtiqueta,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
