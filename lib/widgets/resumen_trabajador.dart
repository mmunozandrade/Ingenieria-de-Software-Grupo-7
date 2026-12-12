import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/balanceVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/historialVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Resumen de vacaciones para el panel del trabajador y del jefe: saldo,
/// progresivos, solicitudes pendientes y próximas vacaciones, con acceso directo
/// a solicitar. Los datos vienen de /mi-balance-vacaciones y
/// /mis-solicitudes-vacaciones (los mismos que usa el resto de la app).
class ResumenTrabajador extends StatefulWidget {
  const ResumenTrabajador({super.key});

  @override
  State<ResumenTrabajador> createState() => _ResumenTrabajadorState();
}

class _ResumenTrabajadorState extends State<ResumenTrabajador> {
  bool _cargando = true;
  String? _error;
  int _disponibles = 0;
  int _progresivos = 0;
  bool _alertaArt70 = false;
  bool _bloqueoArt70 = false;
  int _pendientes = 0;
  String? _proxima; // "dd/mm/aaaa al dd/mm/aaaa"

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
      _error = null;
    });
    try {
      final token = await SessionService.obtenerToken();
      final h = {'Authorization': 'Bearer $token'};
      final r = await Future.wait([
        http.get(Uri.parse('$apiBaseUrl/mi-balance-vacaciones'), headers: h),
        http.get(
          Uri.parse('$apiBaseUrl/mis-solicitudes-vacaciones'),
          headers: h,
        ),
      ]).timeout(const Duration(seconds: 20));
      final bal = jsonDecode(r[0].body);
      final sol = jsonDecode(r[1].body);
      if (!mounted) return;
      if (bal['success'] != true) {
        setState(() {
          _error = bal['mensaje']?.toString() ?? 'No se pudo cargar tu saldo';
          _cargando = false;
        });
        return;
      }
      int pend = 0;
      DateTime? prox;
      String? proxTxt;
      final hoy = DateTime.now();
      final hoy0 = DateTime(hoy.year, hoy.month, hoy.day);
      if (sol['success'] == true) {
        for (final s in (sol['solicitudes'] as List)) {
          if (s['estado'] == 'Pendiente') pend++;
          if (s['estado'] == 'Aprobada') {
            final ini = _parseFecha(s['fecha_inicio']);
            if (ini != null &&
                !ini.isBefore(hoy0) &&
                (prox == null || ini.isBefore(prox))) {
              prox = ini;
              proxTxt = '${s['fecha_inicio']} al ${s['fecha_fin']}';
            }
          }
        }
      }
      setState(() {
        _disponibles = (bal['dias_disponibles'] ?? 0) as int;
        _progresivos = (bal['dias_progresivos'] ?? 0) as int;
        _alertaArt70 = bal['alerta_articulo_70'] == true;
        _bloqueoArt70 = bal['bloqueo_articulo_70'] == true;
        _pendientes = pend;
        _proxima = proxTxt;
        _cargando = false;
      });
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _error = 'El servidor tardó demasiado en responder.';
          _cargando = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'No se pudo conectar al servidor.';
          _cargando = false;
        });
      }
    }
  }

  void _ir(Widget pantalla) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => pantalla),
  ).then((_) => _cargar());

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const SizedBox(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvisoPanel(
            texto: '$_error No se pudo mostrar el resumen de tus vacaciones.',
            icono: Icons.cloud_off_outlined,
            color: AppColors.error,
            fondo: AppColors.errorFondo,
          ),
          TextButton.icon(
            onPressed: _cargar,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilaIndicadores(
          hijos: [
            TarjetaIndicador(
              valor: '$_disponibles',
              etiqueta: 'Días de vacaciones',
              detalle: 'disponibles hoy',
              icono: Icons.beach_access_outlined,
              onTap: () => _ir(const BalanceVacaciones()),
            ),
            TarjetaIndicador(
              valor: '$_progresivos',
              etiqueta: 'Días progresivos',
              detalle: _progresivos > 0 ? 'disponibles' : 'sin saldo por ahora',
              icono: Icons.trending_up,
              color: AppColors.info,
            ),
            TarjetaIndicador(
              valor: '$_pendientes',
              etiqueta: 'Solicitudes pendientes',
              detalle: _pendientes > 0 ? 'esperando respuesta' : 'ninguna',
              icono: Icons.hourglass_bottom,
              color: AppColors.alerta,
              onTap: () => _ir(const HistorialVacaciones()),
            ),
            TarjetaIndicador(
              valor: _proxima == null ? '—' : 'Próximas',
              etiqueta: 'Mis próximas vacaciones',
              detalle: _proxima ?? 'sin vacaciones aprobadas',
              icono: Icons.event_available_outlined,
              color: AppColors.exito,
            ),
          ],
        ),
        if (_bloqueoArt70 || _alertaArt70) ...[
          const SizedBox(height: 14),
          AvisoPanel(
            texto: _bloqueoArt70
                ? 'Tienes acumulados más de dos periodos de vacaciones sin tomar. Conversa con tu jefatura para programarlas.'
                : 'Tienes acumulados dos periodos de vacaciones. Considera programar un descanso pronto: la ley limita la acumulación (Art. 70).',
            icono: Icons.warning_amber_rounded,
          ),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _ir(const SolicitudVacaciones()),
            icon: const Icon(Icons.add),
            label: const Text('Solicitar vacaciones'),
          ),
        ),
      ],
    );
  }
}
