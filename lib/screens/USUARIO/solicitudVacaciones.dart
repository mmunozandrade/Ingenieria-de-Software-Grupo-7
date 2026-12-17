import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/historialVacaciones.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/calendario_vacaciones.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrlVac = apiBaseUrl;

// Respaldo si no hay conexión para pedir /feriados al servidor (fuente única).
const List<String> _feriadosRespaldo = [
  '2026-01-01',
  '2026-04-03',
  '2026-04-04',
  '2026-05-01',
  '2026-05-21',
  '2026-06-22',
  '2026-06-29',
  '2026-07-16',
  '2026-08-15',
  '2026-09-18',
  '2026-09-19',
  '2026-10-12',
  '2026-10-31',
  '2026-11-01',
  '2026-12-08',
  '2026-12-25',
];

/// Solicitud de vacaciones con calendario visual.
///
/// El trabajador ve de una vez sus saldos, los feriados, las fechas que ya tiene
/// solicitadas y el efecto de su elección (días hábiles y saldo restante). El
/// servidor sigue siendo la autoridad: vuelve a calcular los días y valida
/// solapes y saldo, y su mensaje se muestra tal cual.
class SolicitudVacaciones extends StatefulWidget {
  const SolicitudVacaciones({super.key});

  @override
  State<SolicitudVacaciones> createState() => _SolicitudVacacionesState();
}

class _SolicitudVacacionesState extends State<SolicitudVacaciones> {
  DateTime? _inicio;
  DateTime? _fin;
  String _tipo = 'normal'; // 'normal' | 'progresivo'

  bool _cargando = true;
  String? _errorCarga;
  int _saldoNormal = 0;
  int _saldoProg = 0;
  int _reservadoNormal = 0;
  int _reservadoProg = 0;
  final Map<String, String> _feriados = {};
  final Map<String, String> _ocupados = {};

  bool _enviando = false;
  String _mensaje = '';
  bool _exito = false;
  String _avisoSeleccion = '';

  late final DateTime _hoy = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  DateTime? _parseFecha(String? s) {
    final p = (s ?? '').split('/');
    if (p.length != 3) return null;
    final d = int.tryParse(p[0]),
        m = int.tryParse(p[1]),
        a = int.tryParse(p[2]);
    if (d == null || m == null || a == null) return null;
    return DateTime(a, m, d);
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final token = await SessionService.obtenerToken();
      final h = {'Authorization': 'Bearer $token'};
      final r = await Future.wait([
        http.get(Uri.parse('$_apiUrlVac/mi-balance-vacaciones'), headers: h),
        http.get(
          Uri.parse('$_apiUrlVac/mis-solicitudes-vacaciones'),
          headers: h,
        ),
        http.get(Uri.parse('$_apiUrlVac/feriados'), headers: h),
      ]).timeout(const Duration(seconds: 20));
      final bal = jsonDecode(r[0].body);
      final sol = jsonDecode(r[1].body);
      final fer = jsonDecode(r[2].body);
      if (!mounted) return;
      if (bal['success'] != true) {
        setState(() {
          _errorCarga =
              bal['mensaje']?.toString() ?? 'No se pudo cargar tu saldo.';
          _cargando = false;
        });
        return;
      }
      _feriados.clear();
      for (final f in _feriadosRespaldo) {
        _feriados[f] = 'Feriado';
      }
      if (fer['success'] == true) {
        for (final f in (fer['feriados'] as List)) {
          _feriados[f['fecha'] as String] = (f['descripcion'] ?? 'Feriado')
              .toString();
        }
      }
      _ocupados.clear();
      int resN = 0, resP = 0;
      if (sol['success'] == true) {
        for (final s in (sol['solicitudes'] as List)) {
          final estado = s['estado'];
          if (estado != 'Pendiente' && estado != 'Aprobada') continue;
          if (estado == 'Pendiente') {
            final n = (s['dias_habiles'] ?? 0) as int;
            if (s['tipo_dias'] == 'progresivo') {
              resP += n;
            } else {
              resN += n;
            }
          }
          final ini = _parseFecha(s['fecha_inicio']);
          final fin = _parseFecha(s['fecha_fin']);
          if (ini == null || fin == null) continue;
          for (
            var d = ini;
            !d.isAfter(fin);
            d = d.add(const Duration(days: 1))
          ) {
            _ocupados[claveFecha(d)] = estado as String;
          }
        }
      }
      setState(() {
        _saldoNormal = (bal['dias_disponibles'] ?? 0) as int;
        _saldoProg = (bal['dias_progresivos'] ?? 0) as int;
        _reservadoNormal = resN;
        _reservadoProg = resP;
        _cargando = false;
      });
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _errorCarga = 'El servidor tardó demasiado en responder.';
          _cargando = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorCarga = 'No se pudo conectar al servidor.';
          _cargando = false;
        });
      }
    }
  }

  // ── Cálculos ────────────────────────────────────────────────
  bool _esHabil(DateTime d) =>
      d.weekday < 6 && !_feriados.containsKey(claveFecha(d));

  int get _diasHabiles {
    if (_inicio == null || _fin == null) return 0;
    var n = 0;
    for (
      var d = _inicio!;
      !d.isAfter(_fin!);
      d = d.add(const Duration(days: 1))
    ) {
      if (_esHabil(d)) n++;
    }
    return n;
  }

  int get _diasCorridos => _inicio == null || _fin == null
      ? 0
      : _fin!.difference(_inicio!).inDays + 1;

  int get _disponible {
    final base = _tipo == 'progresivo' ? _saldoProg : _saldoNormal;
    final res = _tipo == 'progresivo' ? _reservadoProg : _reservadoNormal;
    return (base - res).clamp(0, 100000);
  }

  bool get _excedeSaldo => _diasHabiles > _disponible;
  bool get _puedeEnviar =>
      !_enviando &&
      _inicio != null &&
      _fin != null &&
      _diasHabiles > 0 &&
      !_excedeSaldo;

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  void _alTocarDia(DateTime d) {
    setState(() {
      _mensaje = '';
      _avisoSeleccion = '';
      final empezando = _inicio == null || _fin != null || d.isBefore(_inicio!);
      if (empezando) {
        if (!_esHabil(d)) {
          _avisoSeleccion =
              'El primer día debe ser hábil (lunes a viernes, sin feriados).';
          return;
        }
        _inicio = d;
        _fin = null;
        return;
      }
      // Segundo toque: cierra el rango, sin cruzar días ya solicitados.
      for (
        var x = _inicio!;
        !x.isAfter(d);
        x = x.add(const Duration(days: 1))
      ) {
        if (_ocupados.containsKey(claveFecha(x))) {
          _avisoSeleccion =
              'Ese rango se cruza con una solicitud que ya tienes (${_fmt(x)}).';
          return;
        }
      }
      _fin = d;
    });
  }

  void _limpiar() => setState(() {
    _inicio = null;
    _fin = null;
    _avisoSeleccion = '';
    _mensaje = '';
  });

  Future<void> _enviar() async {
    if (!_puedeEnviar) return;
    setState(() {
      _enviando = true;
      _mensaje = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .post(
            Uri.parse('$_apiUrlVac/solicitar-vacaciones'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'fecha_inicio': claveFecha(_inicio!),
              'fecha_fin': claveFecha(_fin!),
              'dias_habiles': _diasHabiles,
              'tipo_dias': _tipo,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      final ok = data['success'] == true;
      setState(() {
        _exito = ok;
        _mensaje = ok
            ? 'Solicitud enviada (${data['dias_habiles'] ?? _diasHabiles} días hábiles). Quedó pendiente de aprobación.'
            : (data['mensaje'] ?? 'No se pudo enviar la solicitud').toString();
      });
      if (ok) {
        _limpiar();
        _mensaje = 'Solicitud enviada. Quedó pendiente de aprobación.';
        _exito = true;
      }
      await _cargar();
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _exito = false;
          _mensaje =
              'El servidor tardó demasiado en responder. Revisa tu historial antes de reintentar.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _exito = false;
          _mensaje = 'No se pudo conectar al servidor.';
        });
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  // ── Interfaz ────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Solicitar vacaciones',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistorialVacaciones()),
            ),
            icon: const Icon(Icons.history, color: AppColors.navy),
            label: const Text(
              'Mi historial',
              style: TextStyle(color: AppColors.navy),
            ),
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _errorCarga != null
          ? _errorVista()
          : _contenido(),
    );
  }

  Widget _errorVista() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvisoPanel(
            texto: _errorCarga!,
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
  );

  Widget _contenido() {
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth >= 900;
        final calendario = _tarjeta(_calendarioBloque());
        final resumen = _tarjeta(_resumenBloque());
        return SingleChildScrollView(
          padding: EdgeInsets.all(ancho ? 28 : 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _saldos(),
                  const SizedBox(height: 18),
                  if (ancho)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: calendario),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: resumen),
                      ],
                    )
                  else ...[
                    calendario,
                    const SizedBox(height: 14),
                    resumen,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tarjeta(Widget hijo) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.superficie,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.borde),
    ),
    child: hijo,
  );

  Widget _saldos() {
    return FilaIndicadores(
      hijos: [
        TarjetaIndicador(
          valor: '${(_saldoNormal - _reservadoNormal).clamp(0, 100000)}',
          etiqueta: 'Días normales disponibles',
          detalle: _reservadoNormal > 0
              ? '$_reservadoNormal reservados en solicitudes pendientes'
              : 'listos para usar',
          icono: Icons.beach_access_outlined,
        ),
        TarjetaIndicador(
          valor: '${(_saldoProg - _reservadoProg).clamp(0, 100000)}',
          etiqueta: 'Días progresivos disponibles',
          detalle: _reservadoProg > 0
              ? '$_reservadoProg reservados en solicitudes pendientes'
              : (_saldoProg == 0 ? 'sin saldo por ahora' : 'listos para usar'),
          icono: Icons.trending_up,
          color: AppColors.info,
        ),
      ],
    );
  }

  Widget _calendarioBloque() {
    final ultimo = DateTime(_hoy.year + 1, _hoy.month, _hoy.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const Text(
            '1. Elige tus fechas',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.texto,
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Toca el primer día y luego el último. Los fines de semana y feriados no se descuentan.',
          style: TextStyle(color: AppColors.textoSecundario, fontSize: 13.5),
        ),
        const SizedBox(height: 14),
        CalendarioVacaciones(
          inicio: _inicio,
          fin: _fin,
          feriados: _feriados,
          ocupados: _ocupados,
          primerDia: _hoy,
          ultimoDia: ultimo,
          onDia: _alTocarDia,
        ),
        if (_avisoSeleccion.isNotEmpty) ...[
          const SizedBox(height: 12),
          AvisoPanel(texto: _avisoSeleccion, icono: Icons.info_outline),
        ],
      ],
    );
  }

  Widget _resumenBloque() {
    final progBloqueado = _saldoProg - _reservadoProg <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const Text(
            '2. Revisa y envía',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.texto,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Tipo de días',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textoEtiqueta,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: true,
          segments: [
            const ButtonSegment(
              value: 'normal',
              label: Text('Normales'),
              icon: Icon(Icons.beach_access_outlined),
            ),
            ButtonSegment(
              value: 'progresivo',
              label: const Text('Progresivos'),
              icon: const Icon(Icons.trending_up),
              enabled: !progBloqueado,
            ),
          ],
          selected: {_tipo},
          onSelectionChanged: (s) => setState(() {
            _tipo = s.first;
            _mensaje = '';
          }),
        ),
        const SizedBox(height: 18),
        _filaResumen('Desde', _inicio == null ? '—' : _fmt(_inicio!)),
        _filaResumen(
          'Hasta',
          _fin == null ? 'elige el último día' : _fmt(_fin!),
        ),
        const Divider(height: 24),
        _filaResumen('Días corridos', _fin == null ? '—' : '$_diasCorridos'),
        _filaResumen(
          'Fines de semana y feriados',
          _fin == null
              ? '—'
              : 'no se descuentan (${_diasCorridos - _diasHabiles})',
        ),
        _filaResumen(
          'Días hábiles a descontar',
          _fin == null ? '—' : '$_diasHabiles',
          destacado: true,
        ),
        const Divider(height: 24),
        _filaResumen(
          'Saldo ${_tipo == 'progresivo' ? 'progresivo' : 'normal'} actual',
          '$_disponible',
        ),
        _filaResumen(
          'Saldo si se aprueba',
          _fin == null ? '—' : '${_disponible - _diasHabiles}',
          destacado: true,
          color: _excedeSaldo ? AppColors.error : AppColors.exito,
        ),
        if (_fin != null && _excedeSaldo) ...[
          const SizedBox(height: 10),
          AvisoPanel(
            texto:
                'Pides $_diasHabiles días hábiles y solo tienes $_disponible disponibles. Acorta el rango o cambia el tipo de días.',
            icono: Icons.error_outline,
            color: AppColors.error,
            fondo: AppColors.errorFondo,
          ),
        ],
        if (_fin != null && !_excedeSaldo && _diasHabiles == 0) ...[
          const SizedBox(height: 10),
          const AvisoPanel(
            texto: 'El rango elegido no contiene días hábiles.',
            icono: Icons.info_outline,
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _puedeEnviar ? _enviar : null,
          icon: _enviando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send_outlined),
          label: Text(_enviando ? 'Enviando…' : 'Enviar solicitud'),
        ),
        if (_inicio != null) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: _limpiar,
            child: const Text('Borrar selección'),
          ),
        ],
        if (_mensaje.isNotEmpty) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: AvisoPanel(
              texto: _mensaje,
              icono: _exito ? Icons.check_circle_outline : Icons.error_outline,
              color: _exito ? AppColors.exito : AppColors.error,
              fondo: _exito ? AppColors.exitoFondo : AppColors.errorFondo,
            ),
          ),
          if (_exito)
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HistorialVacaciones()),
              ),
              icon: const Icon(Icons.history),
              label: const Text('Ver mi historial'),
            ),
        ],
      ],
    );
  }

  Widget _filaResumen(
    String etiqueta,
    String valor, {
    bool destacado = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              etiqueta,
              style: TextStyle(
                color: AppColors.textoSecundario,
                fontWeight: destacado ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            valor,
            style: TextStyle(
              fontWeight: destacado ? FontWeight.w800 : FontWeight.w600,
              fontSize: destacado ? 17 : 14,
              color: color ?? AppColors.texto,
            ),
          ),
        ],
      ),
    );
  }
}
