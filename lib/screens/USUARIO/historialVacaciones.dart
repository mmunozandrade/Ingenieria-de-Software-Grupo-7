import 'dart:convert';
import 'package:aconcagua/config.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:aconcagua/utils/descargas.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';

const String _apiUrlHist = apiBaseUrl;

class HistorialVacaciones extends StatefulWidget {
  const HistorialVacaciones({super.key});

  @override
  State<HistorialVacaciones> createState() => _HistorialVacacionesState();
}

class _HistorialVacacionesState extends State<HistorialVacaciones> {
  List<Map<String, dynamic>> _historial = [];
  bool _cargando = true;
  String _error = '';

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
      // Se carga todo el historial; el filtro por mes y año se aplica en pantalla.
      final uri = Uri.parse('$_apiUrlHist/mis-solicitudes-vacaciones');

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() {
          _historial = List<Map<String, dynamic>>.from(
            data['solicitudes'] ?? [],
          );
        });
      } else {
        setState(() => _error = data['mensaje'] ?? 'Error al cargar');
      }
    } catch (e) {
      setState(() => _error = 'No se pudo conectar al servidor');
    } finally {
      setState(() => _cargando = false);
    }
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

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Recibo descargado en Descargas'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // El servidor respondio con un error (JSON) en vez del PDF
        String mensaje = 'No se pudo generar el recibo';
        try {
          final data = jsonDecode(response.body);
          mensaje = data['mensaje'] ?? mensaje;
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo conectar al servidor'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _cancelarSolicitud(int idSolicitud, bool aprobada) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: Text(
          aprobada
              ? 'Esta solicitud ya fue aprobada. Si la cancelas, los días '
                    'volverán a tu saldo. ¿Quieres cancelarla?'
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(data['mensaje'] ?? 'No se pudo cancelar'),
          backgroundColor: data['success'] == true ? Colors.green : Colors.red,
        ),
      );
      if (data['success'] == true) _cargarHistorial();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo conectar al servidor'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'Aprobada':
        return Colors.green;
      case 'Rechazada':
        return Colors.red;
      case 'Cancelada':
        return const Color(0xFF475569);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  Color _bgEstado(String estado) {
    switch (estado) {
      case 'Aprobada':
        return const Color(0xFFD1FAE5);
      case 'Rechazada':
        return const Color(0xFFFEE2E2);
      case 'Cancelada':
        return const Color(0xFFE2E8F0);
      default:
        return const Color(0xFFFEF3C7);
    }
  }

  // ── Filtro por mes y año ──
  static const List<String> _nombresMes = [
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
  int _filtroMes = 0; // 0 = todos los meses
  int _filtroAnio = 0; // 0 = todos los años

  // Devuelve [mes, año] a partir de un texto como "MM/AAAA" o "DD/MM/AAAA".
  List<int?> _mesAnio(dynamic texto) {
    final partes = (texto ?? '').toString().split('/');
    if (partes.length <= 2) return [null, null];
    return [int.tryParse(partes[1]), int.tryParse(partes[2])];
  }

  List<dynamic> _filtradas() {
    return _historial.where((s) {
      final ma = _mesAnio(s['fecha_inicio']);
      if (_filtroMes != 0 && ma[0] != _filtroMes) return false;
      if (_filtroAnio != 0 && ma[1] != _filtroAnio) return false;
      return true;
    }).toList();
  }

  // Años que aparecen en los datos (mas el año actual), del mas nuevo al mas antiguo.
  List<int> _aniosFiltro() {
    final anios = <int>{DateTime.now().year};
    for (final s in _historial) {
      final y = _mesAnio(s['fecha_inicio'])[1];
      if (y != null) anios.add(y);
    }
    return anios.toList()..sort((a, b) => b.compareTo(a));
  }

  Widget _construirFiltro(int cantidad) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Filtrar por:',
          style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        SizedBox(
          width: 150,
          child: DropdownButtonFormField<int>(
            initialValue: _filtroMes,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Mes',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            items: [
              const DropdownMenuItem(value: 0, child: Text('Todos')),
              for (int i = 0; i < 12; i++)
                DropdownMenuItem(value: i + 1, child: Text(_nombresMes[i])),
            ],
            onChanged: (v) => setState(() => _filtroMes = v ?? 0),
          ),
        ),
        SizedBox(
          width: 120,
          child: DropdownButtonFormField<int>(
            initialValue: _filtroAnio,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Año',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            items: [
              const DropdownMenuItem(value: 0, child: Text('Todos')),
              for (final y in _aniosFiltro())
                DropdownMenuItem(value: y, child: Text('$y')),
            ],
            onChanged: (v) => setState(() => _filtroAnio = v ?? 0),
          ),
        ),
        if (_filtroMes != 0 || _filtroAnio != 0)
          IconButton(
            tooltip: 'Quitar filtro',
            icon: const Icon(
              Icons.filter_alt_off_outlined,
              size: 20,
              color: Colors.red,
            ),
            onPressed: () => setState(() {
              _filtroMes = 0;
              _filtroAnio = 0;
            }),
          ),
        Text(
          '$cantidad solicitud${cantidad == 1 ? '' : 'es'}',
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtradas = _filtradas();
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF001E42),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Historial de Vacaciones',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _cargarHistorial,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final ancho = constraints.maxWidth;
          final bool esEscritorio = ancho >= 1280;
          final bool esTablet = ancho >= 768 && ancho < 1280;
          final double maxWidthContenido = esEscritorio
              ? 900
              : (esTablet ? 720 : double.infinity);

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidthContenido),
              child: Column(
                children: [
                  // Filtro por mes y año
                  Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: _construirFiltro(filtradas.length),
                  ),

                  // Lista
                  Expanded(
                    child: _cargando
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFF001E42),
                            ),
                          )
                        : _error.isNotEmpty
                        ? Center(
                            child: Text(
                              _error,
                              style: const TextStyle(color: Colors.red),
                            ),
                          )
                        : _historial.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.beach_access_outlined,
                                  size: 48,
                                  color: Color(0xFF94A3B8),
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'No tienes solicitudes de vacaciones',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : filtradas.isEmpty
                        ? const Center(
                            child: Text(
                              'No hay solicitudes para el período seleccionado.',
                              style: TextStyle(
                                fontSize: 15,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtradas.length,
                            itemBuilder: (context, index) {
                              final s = filtradas[index];
                              final estado = s['estado'] ?? 'Pendiente';
                              final id = s['id_solicitud'] as int;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Header
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.calendar_today_outlined,
                                              size: 16,
                                              color: Color(0xFF64748B),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '${s['fecha_inicio']} - ${s['fecha_fin']}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _bgEstado(estado),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            estado,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: _colorEstado(estado),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Detalles
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 8,
                                      children: [
                                        _ItemHistorial(
                                          label: 'Días hábiles',
                                          valor: '${s['dias_habiles']}',
                                        ),
                                        _ItemHistorial(
                                          label: 'Fecha de solicitud',
                                          valor: s['fecha_solicitud'] ?? '—',
                                        ),
                                        if (s['fecha_decision'] != null)
                                          _ItemHistorial(
                                            label: 'Fecha de decisión',
                                            valor: s['fecha_decision'],
                                          ),
                                      ],
                                    ),

                                    // Observacion
                                    if (s['observacion'] != null &&
                                        s['observacion']
                                            .toString()
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Text(
                                          'Observación: ${s['observacion']}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ],

                                    if (s['puede_cancelar'] == true) ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () => _cancelarSolicitud(
                                            id,
                                            estado == 'Aprobada',
                                          ),
                                          icon: const Icon(
                                            Icons.cancel_outlined,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Cancelar solicitud',
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                Colors.red.shade800,
                                          ),
                                        ),
                                      ),
                                    ],

                                    // Boton descargar si aprobada
                                    if (estado == 'Aprobada') ...[
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        height: 40,
                                        child: ElevatedButton.icon(
                                          onPressed: () => _descargarRecibo(id),
                                          icon: const Icon(
                                            Icons.picture_as_pdf_outlined,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Descargar Recibo PDF',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(
                                              0xFF1D4ED8,
                                            ),
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ItemHistorial extends StatelessWidget {
  final String label;
  final String valor;
  const _ItemHistorial({required this.label, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}
