import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';

const String _apiUrlAprobarAnt = 'http://127.0.0.1:8000';

/// Pantalla del ADMINISTRADOR para revisar y decidir las solicitudes
/// pendientes de Anticipo de Sueldo Excepcional. Al decidir, el
/// sistema notifica al trabajador por correo institucional, y si es
/// aprobado, el descuento se aplica solo en la liquidacion del
/// periodo (sin ningun paso adicional aqui).
class AprobarAnticiposScreen extends StatefulWidget {
  const AprobarAnticiposScreen({super.key});

  @override
  State<AprobarAnticiposScreen> createState() => _AprobarAnticiposScreenState();
}

class _AprobarAnticiposScreenState extends State<AprobarAnticiposScreen> {
  List<dynamic> _anticipos = [];
  bool _cargando = true;
  String _error = '';

  // Filtros (mismo sistema que Aprobar Solicitudes de Vacaciones):
  // estado (Pendiente / Aprobado / Rechazado / Todos) y año del periodo.
  String _filtro = 'Pendiente';
  int? _anioFiltro;
  final _anioCtrl = TextEditingController();

  @override
  void dispose() {
    _anioCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _cargarAnticipos();
  }

  Future<void> _cargarAnticipos() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      // El estado se filtra en el servidor; 'Todos' no envía ningún estado.
      final uri = Uri.parse('$_apiUrlAprobarAnt/admin/anticipos-sueldo')
          .replace(
            queryParameters: _filtro == 'Todos'
                ? null
                : {'estado': _filtro.toLowerCase()},
          );
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() => _anticipos = data['anticipos'] ?? []);
      } else {
        setState(() => _error = data['mensaje'] ?? 'Error al cargar');
      }
    } catch (_) {
      setState(() => _error = 'No se pudo conectar al servidor');
    } finally {
      setState(() => _cargando = false);
    }
  }

  Future<void> _decidir(int anticipoId, String estado) async {
    String? observacion;
    if (estado == 'rechazado') {
      observacion = await _pedirObservacion();
      if (observacion == null) return; // cancelado
    }
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.put(
        Uri.parse(
          '$_apiUrlAprobarAnt/admin/anticipos-sueldo/$anticipoId/decision',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'estado': estado,
          if (observacion != null) 'observacion': observacion,
        }),
      );
      final data = jsonDecode(response.body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['mensaje'] ?? (data['success'] == true ? 'Listo' : 'Error'),
          ),
          backgroundColor: data['success'] == true ? Colors.green : Colors.red,
        ),
      );
      if (data['success'] == true) _cargarAnticipos();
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

  Future<String?> _pedirObservacion() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Motivo del rechazo'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Explica brevemente el motivo (opcional)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
  }

  String _formatearMiles(dynamic valor) {
    final soloDigitos = valor.toString().replaceAll(RegExp(r'[^0-9]'), '');
    if (soloDigitos.isEmpty) return '0';
    final buffer = StringBuffer();
    for (int i = 0; i < soloDigitos.length; i++) {
      final posicionDesdeDerecha = soloDigitos.length - i;
      buffer.write(soloDigitos[i]);
      if (posicionDesdeDerecha > 1 && posicionDesdeDerecha % 3 == 1)
        buffer.write('.');
    }
    return buffer.toString();
  }

  // Año del periodo (MM/AAAA) de un anticipo, o null si no se puede leer.
  int? _anioDePeriodo(dynamic periodo) {
    final partes = (periodo ?? '').toString().split('/');
    return partes.length == 2 ? int.tryParse(partes[1]) : null;
  }

  List<dynamic> _anticiposFiltrados() {
    if (_anioFiltro == null) return _anticipos;
    return _anticipos
        .where((a) => _anioDePeriodo(a['periodo']) == _anioFiltro)
        .toList();
  }

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'aprobado':
        return const Color(0xFF059669);
      case 'rechazado':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = _anticiposFiltrados();
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF001E42),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Aprobar Anticipos',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _cargarAnticipos,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _filtro == 'Todos'
                        ? 'Solicitudes de Anticipo Excepcional'
                        : 'Solicitudes de Anticipo Excepcional ${_filtro}s',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF001E42),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Filtros estado
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      for (final f in const [
                        'Pendiente',
                        'Aprobado',
                        'Rechazado',
                        'Todos',
                      ])
                        _FiltroBtn(
                          texto: f,
                          activo: _filtro == f,
                          onTap: () {
                            setState(() => _filtro = f);
                            _cargarAnticipos();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Filtro por año
                  Row(
                    children: [
                      const Text(
                        'Filtrar por año:',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: _anioCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: 'Ej: 2026',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                          onChanged: (v) {
                            final anio = int.tryParse(v);
                            if (anio != null && v.length == 4) {
                              setState(() => _anioFiltro = anio);
                            } else if (v.isEmpty) {
                              setState(() => _anioFiltro = null);
                            }
                          },
                        ),
                      ),
                      if (_anioFiltro != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _anioCtrl.clear();
                            setState(() => _anioFiltro = null);
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0xFFE2E8F0)),
                  const SizedBox(height: 16),
                  if (_cargando)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_error.isNotEmpty)
                    Text(_error, style: const TextStyle(color: Colors.red))
                  else if (lista.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Center(
                        child: Text(
                          _filtro == 'Pendiente' && _anioFiltro == null
                              ? 'No hay solicitudes pendientes.'
                              : 'No hay solicitudes para el filtro seleccionado.',
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      ),
                    )
                  else
                    ...lista.map(
                      (a) => Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: a['estado'] == 'pendiente'
                                ? const Color(0xFFFDE68A)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  a['nombre_trabajador'] ?? 'Trabajador',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _colorEstado('${a['estado']}'),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${a['estado'] ?? 'pendiente'}'
                                        .toUpperCase(),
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
                                color: Color(0xFF475569),
                              ),
                            ),
                            Text(
                              'Periodo: ${a['periodo']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '\$${_formatearMiles(a['monto_clp'])} CLP',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF001E42),
                              ),
                            ),
                            if (a['estado'] == 'pendiente') ...[
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _decidir(
                                        a['anticipo_id'],
                                        'rechazado',
                                      ),
                                      icon: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Color(0xFFDC2626),
                                      ),
                                      label: const Text(
                                        'Rechazar',
                                        style: TextStyle(
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _decidir(
                                        a['anticipo_id'],
                                        'aprobado',
                                      ),
                                      icon: const Icon(Icons.check, size: 16),
                                      label: const Text('Aprobar'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFF059669,
                                        ),
                                        foregroundColor: Colors.white,
                                      ),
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
        ),
      ),
    );
  }
}

class _FiltroBtn extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback onTap;
  const _FiltroBtn({
    required this.texto,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: activo
            ? const Color(0xFF1D4ED8)
            : const Color(0xFFF1F5F9),
        foregroundColor: activo ? Colors.white : const Color(0xFF475569),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
