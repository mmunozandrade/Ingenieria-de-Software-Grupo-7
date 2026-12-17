import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:aconcagua/auth/session_service.dart';

// ============================================================
// NOTIFICACIONES ART. 70 — Campana con badge para el Admin
// ============================================================
class NotificacionesArticulo70 extends StatefulWidget {
  const NotificacionesArticulo70({super.key});

  @override
  State<NotificacionesArticulo70> createState() =>
      _NotificacionesArticulo70State();
}

class _NotificacionesArticulo70State extends State<NotificacionesArticulo70> {
  int _count = 0;
  List<dynamic> _alertas = [];
  bool _cargando = false;

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    setState(() => _cargando = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/alertas-articulo-70'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() {
          _alertas = data['alertas'] ?? [];
          _count = data['count'] ?? 0;
        });
      }
    } catch (_) {
    } finally {
      setState(() => _cargando = false);
    }
  }

  void _abrirPanel() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: _PanelAlertasArt70(
            alertas: _alertas,
            cargando: _cargando,
            onRefresh: _cargarAlertas,
          ),
        ),
      ),
    ).then((_) => _cargarAlertas());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_outlined, color: AppColors.navy),
          tooltip: 'Alertas Art. 70 (feriado acumulado)',
          onPressed: _abrirPanel,
        ),
        if (_count > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _count > 9 ? '9+' : '$_count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class _PanelAlertasArt70 extends StatelessWidget {
  final List<dynamic> alertas;
  final bool cargando;
  final VoidCallback onRefresh;

  const _PanelAlertasArt70({
    required this.alertas,
    required this.cargando,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Alertas',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Trabajadores con 2 o mas periodos anuales de vacaciones sin usar.',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 16),
          Flexible(
            child: cargando
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : alertas.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No hay alertas activas.',
                        style: TextStyle(color: AppColors.textoSecundario),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: alertas.length,
                    itemBuilder: (ctx, i) {
                      final a = alertas[i];
                      final bool bloqueado = a['bloqueado'] == true;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: bloqueado
                              ? const Color(0xFFFEE2E2)
                              : AppColors.alertaFondo,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: bloqueado
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    a['nombre'] ?? '—',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bloqueado
                                        ? Colors.red
                                        : const Color(0xFFF59E0B),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    bloqueado ? 'BLOQUEADO' : 'ALERTA',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Cargo: ${a['cargo'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                            Text(
                              'Periodos acumulados sin usar: ${a['periodos_acumulados']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                            Text(
                              'Dias normales disponibles: ${a['dias_disponibles']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ALERTAS DE VENCIMIENTO DE CONTRATO — Icono "CONTRATOS" con
// badge para el Admin. Mismo patron que NotificacionesArticulo70.
// ============================================================
class NotificacionesContratos extends StatefulWidget {
  const NotificacionesContratos({super.key});

  @override
  State<NotificacionesContratos> createState() =>
      _NotificacionesContratosState();
}

class _NotificacionesContratosState extends State<NotificacionesContratos> {
  int _count = 0;
  List<dynamic> _alertas = [];

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/alertas-vencimiento-contrato'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true && mounted) {
        setState(() {
          _alertas = data['alertas'] ?? [];
          _count = _alertas.length;
        });
      }
    } catch (_) {
      // Si falla, el contador de alertas queda como estaba.
    }
  }

  void _abrirPanel() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: const _PanelAlertasContratos(),
        ),
      ),
    ).then((_) => _cargarAlertas());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TextButton.icon(
          onPressed: _abrirPanel,
          icon: const Icon(
            Icons.description_outlined,
            color: AppColors.navy,
            size: 20,
          ),
          label: const Text(
            'Contratos',
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (_count > 0)
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _count > 9 ? '9+' : '$_count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

// El panel hace su PROPIA carga (independiente del icono que lo abre),
// para que el circulo de "cargando" siempre se detenga bien sin
// importar en que momento exacto se haya abierto el dialogo.
class _PanelAlertasContratos extends StatefulWidget {
  const _PanelAlertasContratos();

  @override
  State<_PanelAlertasContratos> createState() => _PanelAlertasContratosState();
}

class _PanelAlertasContratosState extends State<_PanelAlertasContratos> {
  List<dynamic> _alertas = [];
  bool _cargando = true;
  bool _forzandoRevision = false;

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    setState(() => _cargando = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/alertas-vencimiento-contrato'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (mounted && data['success'] == true) {
        setState(() => _alertas = data['alertas'] ?? []);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _forzarRevision() async {
    setState(() => _forzandoRevision = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.post(
        Uri.parse('$apiBaseUrl/admin/forzar-revision-contratos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['mensaje'] ??
                (data['success'] == true ? 'Revisión ejecutada' : 'Error'),
          ),
          backgroundColor: data['success'] == true ? Colors.green : Colors.red,
        ),
      );
      if (data['success'] == true) _cargarAlertas();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo conectar al servidor'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _forzandoRevision = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alertas = _alertas;
    final cargando = _cargando;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Contratos por Vencer',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Trabajadores con contrato a Plazo Fijo dentro de los proximos 30 dias.',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _forzandoRevision ? null : _forzarRevision,
              icon: _forzandoRevision
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 16),
              label: const Text(
                'Forzar revisión ahora',
                style: TextStyle(fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.alerta),
                foregroundColor: AppColors.alerta,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Flexible(
            child: cargando
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : alertas.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No hay alertas activas.',
                        style: TextStyle(color: AppColors.textoSecundario),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: alertas.length,
                    itemBuilder: (ctx, i) {
                      final a = alertas[i];
                      final int diasRestantes =
                          (a['dias_restantes'] as num?)?.toInt() ?? 999;
                      final bool muyUrgente = diasRestantes <= 5;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    a['nombre_completo'] ?? '—',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                if (muyUrgente) ...[
                                  const Text(
                                    'URGENTE',
                                    style: TextStyle(
                                      color: Color(0xFFB91C1C),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${a['dias_restantes']} dia(s)',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'RUT: ${a['rut'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                            Text(
                              'Tipo de contrato: ${a['tipo_contrato'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                            Text(
                              'Vence el: ${a['fecha_vencimiento'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Vacaciones Progresivas alcanzadas (Art. 68) ────────────────
// Mismo patron exacto que NotificacionesContratos: icono con badge
// de conteo, y un panel independiente que hace su propia carga.
class NotificacionesVacacionesProgresivas extends StatefulWidget {
  const NotificacionesVacacionesProgresivas({super.key});

  @override
  State<NotificacionesVacacionesProgresivas> createState() =>
      _NotificacionesVacacionesProgresivasState();
}

class _NotificacionesVacacionesProgresivasState
    extends State<NotificacionesVacacionesProgresivas> {
  int _count = 0;
  List<dynamic> _alertas = [];

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/alertas-vacaciones-progresivas'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true && mounted) {
        setState(() {
          _alertas = data['alertas'] ?? [];
          _count = _alertas.length;
        });
      }
    } catch (_) {
      // Si falla, el contador de alertas queda como estaba.
    }
  }

  void _abrirPanel() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: const _PanelAlertasVacacionesProgresivas(),
        ),
      ),
    ).then((_) => _cargarAlertas());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        TextButton.icon(
          onPressed: _abrirPanel,
          icon: const Icon(Icons.trending_up, color: AppColors.navy, size: 20),
          label: const Text(
            'Progresivas',
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (_count > 0)
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _count > 9 ? '9+' : '$_count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class _PanelAlertasVacacionesProgresivas extends StatefulWidget {
  const _PanelAlertasVacacionesProgresivas();

  @override
  State<_PanelAlertasVacacionesProgresivas> createState() =>
      _PanelAlertasVacacionesProgresivasState();
}

class _PanelAlertasVacacionesProgresivasState
    extends State<_PanelAlertasVacacionesProgresivas> {
  List<dynamic> _alertas = [];
  bool _cargando = true;
  bool _forzandoRevision = false;

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    setState(() => _cargando = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/admin/alertas-vacaciones-progresivas'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (mounted && data['success'] == true) {
        setState(() => _alertas = data['alertas'] ?? []);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _forzarRevision() async {
    setState(() => _forzandoRevision = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.post(
        Uri.parse('$apiBaseUrl/admin/forzar-revision-vacaciones-progresivas'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['mensaje'] ??
                (data['success'] == true ? 'Revisión ejecutada' : 'Error'),
          ),
          backgroundColor: data['success'] == true ? Colors.green : Colors.red,
        ),
      );
      if (data['success'] == true) _cargarAlertas();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo conectar al servidor'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _forzandoRevision = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alertas = _alertas;
    final cargando = _cargando;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Vacaciones Progresivas Alcanzadas',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Trabajadores que ya cumplen el derecho a vacaciones progresivas (Art. 68).',
            style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _forzandoRevision ? null : _forzarRevision,
              icon: _forzandoRevision
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 16),
              label: const Text(
                'Forzar revisión ahora',
                style: TextStyle(fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.exito),
                foregroundColor: AppColors.exito,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Flexible(
            child: cargando
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : alertas.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No hay alertas activas.',
                        style: TextStyle(color: AppColors.textoSecundario),
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: alertas.length,
                    itemBuilder: (ctx, i) {
                      final a = alertas[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.exitoFondo,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a['nombre'] ?? '—',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'RUT: ${a['rut'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textoEtiqueta,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              a['mensaje'] ?? '',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF065F46),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Notificado el: ${a['fecha_envio'] ?? '—'}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.placeholder,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
