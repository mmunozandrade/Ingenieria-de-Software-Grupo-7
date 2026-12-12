import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/utils/descargas.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrlHist = apiBaseUrl;

/// Historial de las solicitudes de vacaciones del trabajador: filtro por estado
/// y año, tarjetas con estado (ícono + texto), cancelación y recibo en PDF.
class HistorialVacaciones extends StatefulWidget {
  const HistorialVacaciones({super.key});

  @override
  State<HistorialVacaciones> createState() => _HistorialVacacionesState();
}

class _EstadoVista {
  final IconData icono;
  final Color color;
  final Color fondo;
  const _EstadoVista(this.icono, this.color, this.fondo);
}

const Map<String, _EstadoVista> _estados = {
  'Pendiente': _EstadoVista(
    Icons.hourglass_bottom,
    AppColors.alerta,
    AppColors.alertaFondo,
  ),
  'Aprobada': _EstadoVista(
    Icons.check_circle_outline,
    AppColors.exito,
    AppColors.exitoFondo,
  ),
  'Rechazada': _EstadoVista(
    Icons.cancel_outlined,
    AppColors.error,
    AppColors.errorFondo,
  ),
  'Cancelada': _EstadoVista(
    Icons.block,
    AppColors.textoSecundario,
    Color(0xFFF1F5F9),
  ),
};

class _HistorialVacacionesState extends State<HistorialVacaciones> {
  List<Map<String, dynamic>> _historial = [];
  bool _cargando = true;
  String _error = '';
  String _estadoFiltro = 'Todas';
  int _anioFiltro = 0; // 0 = todos

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  Future<void> _cargarHistorial() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http
          .get(
            Uri.parse('$_apiUrlHist/mis-solicitudes-vacaciones'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(response.body);
      if (!mounted) return;
      if (data['success'] == true) {
        setState(() {
          _historial = List<Map<String, dynamic>>.from(
            data['solicitudes'] ?? [],
          );
        });
      } else {
        setState(
          () => _error = (data['mensaje'] ?? 'Error al cargar').toString(),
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

  void _mensaje(String texto, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: ok ? AppColors.exito : AppColors.error,
      ),
    );
  }

  Future<void> _descargarRecibo(int idSolicitud) async {
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlHist/vacaciones/recibo/$idSolicitud'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final esPdf = (response.headers['content-type'] ?? '').contains(
        'application/pdf',
      );
      if (response.statusCode == 200 && esPdf) {
        descargarArchivo(
          response.bodyBytes,
          'recibo_vacaciones_$idSolicitud.pdf',
          tipo: 'application/pdf',
        );
        _mensaje('Recibo descargado');
      } else {
        var texto = 'No se pudo generar el recibo';
        try {
          texto = jsonDecode(response.body)['mensaje'] ?? texto;
        } catch (_) {}
        _mensaje(texto, ok: false);
      }
    } catch (_) {
      _mensaje('No se pudo conectar al servidor', ok: false);
    }
  }

  Future<void> _cancelarSolicitud(int idSolicitud, bool aprobada) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: Text(
          aprobada
              ? 'Esta solicitud ya fue aprobada. Si la cancelas, los días volverán a tu saldo. ¿Quieres cancelarla?'
              : '¿Quieres retirar esta solicitud de vacaciones?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .put(
            Uri.parse(
              '$_apiUrlHist/solicitud-vacaciones/$idSolicitud/cancelar',
            ),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      _mensaje(
        (data['mensaje'] ?? 'No se pudo cancelar').toString(),
        ok: data['success'] == true,
      );
      if (data['success'] == true) _cargarHistorial();
    } catch (_) {
      _mensaje('No se pudo conectar al servidor', ok: false);
    }
  }

  // ── Filtros ────────────────────────────────────────────────
  int? _anioDe(Map<String, dynamic> s) {
    final p = (s['fecha_inicio'] ?? '').toString().split('/');
    return p.length == 3 ? int.tryParse(p[2]) : null;
  }

  List<int> get _anios {
    final set = <int>{DateTime.now().year};
    for (final s in _historial) {
      final a = _anioDe(s);
      if (a != null) set.add(a);
    }
    return set.toList()..sort((a, b) => b.compareTo(a));
  }

  List<Map<String, dynamic>> get _porAnio => _anioFiltro == 0
      ? _historial
      : _historial.where((s) => _anioDe(s) == _anioFiltro).toList();

  List<Map<String, dynamic>> get _filtradas => _estadoFiltro == 'Todas'
      ? _porAnio
      : _porAnio.where((s) => s['estado'] == _estadoFiltro).toList();

  int _contar(String estado) => estado == 'Todas'
      ? _porAnio.length
      : _porAnio.where((s) => s['estado'] == estado).length;

  String _plural(String e) => switch (e) {
    'Todas' => 'Todas',
    'Pendiente' => 'Pendientes',
    _ => '${e}s',
  };

  // ── Interfaz ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Historial de vacaciones',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargarHistorial,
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
                      onPressed: _cargarHistorial,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : _historial.isEmpty
          ? _vacio()
          : _lista(),
    );
  }

  Widget _vacio() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.beach_access_outlined,
            size: 56,
            color: AppColors.placeholder,
          ),
          const SizedBox(height: 12),
          const Text(
            'Aún no has solicitado vacaciones',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.texto,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Cuando lo hagas, verás aquí el estado de cada solicitud.',
            style: TextStyle(color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const SolicitudVacaciones()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Solicitar vacaciones'),
          ),
        ],
      ),
    ),
  );

  Widget _lista() {
    final filtradas = _filtradas;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final e in [
                  'Todas',
                  'Pendiente',
                  'Aprobada',
                  'Rechazada',
                  'Cancelada',
                ])
                  ChoiceChip(
                    selected: _estadoFiltro == e,
                    selectedColor: AppColors.navy,
                    labelStyle: TextStyle(
                      color: _estadoFiltro == e
                          ? Colors.white
                          : AppColors.textoEtiqueta,
                      fontWeight: FontWeight.w600,
                    ),
                    label: Text('${_plural(e)} (${_contar(e)})'),
                    onSelected: (_) => setState(() => _estadoFiltro = e),
                  ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<int>(
                    initialValue: _anioFiltro,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'Año'),
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('Todos')),
                      for (final a in _anios)
                        DropdownMenuItem(value: a, child: Text('$a')),
                    ],
                    onChanged: (v) => setState(() => _anioFiltro = v ?? 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (filtradas.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'No hay solicitudes con ese filtro.',
                    style: TextStyle(color: AppColors.textoSecundario),
                  ),
                ),
              )
            else
              for (final s in filtradas) _tarjeta(s),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(Map<String, dynamic> s) {
    final estado = (s['estado'] ?? 'Pendiente').toString();
    final v = _estados[estado] ?? _estados['Pendiente']!;
    final id = s['id_solicitud'] as int;
    final progresivo = s['tipo_dias'] == 'progresivo';
    final obs = (s['observacion'] ?? '').toString();

    return Semantics(
      container: true,
      label:
          'Solicitud ${s['fecha_inicio']} al ${s['fecha_fin']}, ${s['dias_habiles']} días hábiles, estado $estado',
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borde),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                decoration: BoxDecoration(
                  color: v.color,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(14),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s['fecha_inicio']} → ${s['fecha_fin']}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.texto,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: v.fondo,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(v.icono, size: 15, color: v.color),
                                const SizedBox(width: 5),
                                Text(
                                  estado,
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
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          _dato(
                            Icons.event_note_outlined,
                            '${s['dias_habiles']} días hábiles',
                          ),
                          _dato(
                            progresivo
                                ? Icons.trending_up
                                : Icons.beach_access_outlined,
                            progresivo ? 'Días progresivos' : 'Días normales',
                          ),
                          _dato(
                            Icons.send_outlined,
                            'Solicitada el ${s['fecha_solicitud']}',
                          ),
                          if (s['fecha_decision'] != null)
                            _dato(
                              Icons.gavel_outlined,
                              'Resuelta el ${s['fecha_decision']}',
                            ),
                        ],
                      ),
                      if (obs.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.campo,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.borde),
                          ),
                          child: Text(
                            'Observación: $obs',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textoEtiqueta,
                            ),
                          ),
                        ),
                      ],
                      if (s['puede_cancelar'] == true ||
                          estado == 'Aprobada') ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (estado == 'Aprobada')
                              OutlinedButton.icon(
                                onPressed: () => _descargarRecibo(id),
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 18,
                                ),
                                label: const Text('Descargar recibo'),
                              ),
                            if (s['puede_cancelar'] == true)
                              TextButton.icon(
                                onPressed: () => _cancelarSolicitud(
                                  id,
                                  estado == 'Aprobada',
                                ),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                ),
                                label: const Text('Cancelar solicitud'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dato(IconData icono, String texto) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icono, size: 16, color: AppColors.textoSecundario),
      const SizedBox(width: 5),
      // Flexible: en pantallas angostas el texto se ajusta en vez de desbordar.
      Flexible(
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textoSecundario,
          ),
        ),
      ),
    ],
  );
}
