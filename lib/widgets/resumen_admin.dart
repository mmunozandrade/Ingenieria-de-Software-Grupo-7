import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/ADMIN/CompensacionesAdmin.dart';
import 'package:aconcagua/screens/ADMIN/aprobarAnticipos.dart';
import 'package:aconcagua/screens/ADMIN/aprobarHorasExtras.dart';
import 'package:aconcagua/screens/ADMIN/aprobarSolicitudesV.dart';
import 'package:aconcagua/screens/ADMIN/cuentasPendientes.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Bandeja "Por atender" del administrador: cuántas solicitudes esperan su
/// decisión, con acceso directo a cada pantalla de aprobación.
class ResumenAdmin extends StatefulWidget {
  const ResumenAdmin({super.key});

  @override
  State<ResumenAdmin> createState() => _ResumenAdminState();
}

class _ResumenAdminState extends State<ResumenAdmin> {
  bool _cargando = true;
  final Map<String, int?> _n = {}; // null = no se pudo leer

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<int?> _contar(String ruta, String clave, Map<String, String> h) async {
    try {
      final r = await http.get(Uri.parse('$apiBaseUrl$ruta'), headers: h);
      final d = jsonDecode(r.body);
      if (d['success'] != true) return null;
      return (d[clave] as List).length;
    } catch (_) {
      return null;
    }
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final token = await SessionService.obtenerToken();
    final h = {'Authorization': 'Bearer $token'};
    final r =
        await Future.wait([
          _contar(
            '/admin/solicitudes-vacaciones?estado=Pendiente',
            'solicitudes',
            h,
          ),
          _contar('/admin/cuentas-pendientes', 'cuentas', h),
          _contar('/admin/anticipos-sueldo?estado=pendiente', 'anticipos', h),
          _contar('/admin/horas-extras-solicitudes', 'solicitudes', h),
        ]).timeout(
          const Duration(seconds: 25),
          onTimeout: () => [null, null, null, null],
        );
    if (!mounted) return;
    setState(() {
      _n['vac'] = r[0];
      _n['cuentas'] = r[1];
      _n['anticipos'] = r[2];
      _n['horas'] = r[3];
      _cargando = false;
    });
  }

  void _ir(Widget pantalla) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => pantalla),
  ).then((_) => _cargar());

  Widget _tarjeta(
    String clave,
    String etiqueta,
    IconData icono,
    Widget pantalla,
  ) {
    final n = _n[clave];
    return TarjetaIndicador(
      valor: n == null ? '—' : '$n',
      etiqueta: etiqueta,
      detalle: n == null
          ? 'no disponible'
          : (n == 0 ? 'al día' : 'por revisar'),
      icono: n == null
          ? Icons.help_outline
          : (n == 0 ? Icons.check_circle_outline : icono),
      color: n == null
          ? AppColors.textoSecundario
          : (n == 0 ? AppColors.exito : AppColors.alerta),
      onTap: () => _ir(pantalla),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const SizedBox(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Por atender',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.textoEtiqueta,
          ),
        ),
        const SizedBox(height: 12),
        FilaIndicadores(
          hijos: [
            _tarjeta(
              'vac',
              'Solicitudes de vacaciones',
              Icons.beach_access_outlined,
              const AprobarSolicitudesV(),
            ),
            _tarjeta(
              'cuentas',
              'Cuentas por habilitar',
              Icons.person_add_alt_1_outlined,
              const CuentasPendientes(),
            ),
            _tarjeta(
              'anticipos',
              'Anticipos de sueldo',
              Icons.attach_money,
              const AprobarAnticiposScreen(),
            ),
            _tarjeta(
              'horas',
              'Horas extras',
              Icons.schedule,
              const AprobarHorasExtrasScreen(),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _ir(const CompensacionesAdmin()),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Compensaciones de días progresivos'),
          ),
        ),
      ],
    );
  }
}
