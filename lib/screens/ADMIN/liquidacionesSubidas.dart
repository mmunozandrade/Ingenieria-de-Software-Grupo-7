import 'dart:convert';

import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../auth/session_service.dart';

/// Liquidaciones ya cargadas con el .zip, con opción de eliminar las que se
/// subieron por error. Solo para el administrador; cada eliminación queda en
/// la auditoría de la plataforma.
///
/// Cuando cambia [recargar] se vuelve a pedir la lista, para que aparezca lo
/// recién subido sin salir de la pantalla.
class LiquidacionesSubidasPanel extends StatefulWidget {
  final int recargar;

  const LiquidacionesSubidasPanel({super.key, this.recargar = 0});

  @override
  State<LiquidacionesSubidasPanel> createState() =>
      _LiquidacionesSubidasPanelState();
}

class _LiquidacionesSubidasPanelState extends State<LiquidacionesSubidasPanel> {
  final _buscarController = TextEditingController();
  List<Map<String, dynamic>> _liquidaciones = [];
  List<String> _periodos = [];
  String? _periodo;
  final Set<int> _seleccionadas = {};
  bool _cargando = true;
  bool _eliminando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(covariant LiquidacionesSubidasPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recargar != widget.recargar) _cargar();
  }

  @override
  void dispose() {
    _buscarController.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final token = await SessionService.obtenerToken();
      final buscar = _buscarController.text.trim();
      final params = <String, String>{
        'periodo': ?_periodo,
        if (buscar.isNotEmpty) 'buscar': buscar,
      };
      final uri = Uri.parse(
        '$apiBaseUrl/admin/liquidaciones-subidas',
      ).replace(queryParameters: params.isEmpty ? null : params);
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200 && data['success'] == true) {
        final lista = List<Map<String, dynamic>>.from(
          data['liquidaciones'] ?? [],
        );
        setState(() {
          _liquidaciones = lista;
          _periodos = List<String>.from(data['periodos'] ?? []);
          _seleccionadas.retainAll(lista.map((l) => l['id'] as int));
        });
      } else {
        setState(
          () => _error =
              data['mensaje'] ??
              data['detail'] ??
              'No se pudo cargar la lista de liquidaciones.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo conectar al servidor. Revisa tu conexión e '
              'inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  static const _meses = [
    '',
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

  String _periodoLegible(String p) {
    if (p.length != 6) return p;
    final mes = int.tryParse(p.substring(4)) ?? 0;
    if (mes < 1 || mes > 12) return p;
    return '${_meses[mes]} ${p.substring(0, 4)}';
  }

  Future<void> _confirmarYEliminar(List<int> ids) async {
    if (ids.isEmpty) return;
    final elegidas = _liquidaciones
        .where((l) => ids.contains(l['id']))
        .toList();
    final cantidad = ids.length;
    final textoBoton = cantidad == 1
        ? 'Eliminar liquidación'
        : 'Eliminar $cantidad liquidaciones';

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.delete_outline,
          color: AppColors.error,
          size: 36,
        ),
        title: Text(
          cantidad == 1
              ? '¿Eliminar esta liquidación?'
              : '¿Eliminar $cantidad liquidaciones?',
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'El trabajador dejará de ver el documento y su código de '
                'verificación ya no será válido. No se puede deshacer, pero '
                'quedará registrado en la auditoría.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 12),
              ...elegidas
                  .take(5)
                  .map(
                    (l) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${l['trabajador']}, ${_periodoLegible(l['periodo'])}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.texto,
                        ),
                      ),
                    ),
                  ),
              if (elegidas.length > 5)
                Text(
                  'y ${elegidas.length - 5} más',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textoSecundario,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_outline),
            label: Text(textoBoton),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    setState(() => _eliminando = true);
    try {
      final token = await SessionService.obtenerToken();
      final res = await http.post(
        Uri.parse('$apiBaseUrl/admin/liquidaciones-subidas/eliminar'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'ids': ids}),
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      final ok = res.statusCode == 200 && data['success'] == true;
      _avisar(
        data['mensaje'] ??
            data['detail'] ??
            (ok ? 'Listo.' : 'No se pudo eliminar.'),
        ok: ok,
      );
      if (ok) {
        _seleccionadas.removeAll(ids);
        await _cargar();
      }
    } catch (_) {
      if (mounted) {
        _avisar(
          'No se pudo conectar al servidor. Revisa tu conexión e inténtalo '
          'de nuevo.',
          ok: false,
        );
      }
    } finally {
      if (mounted) setState(() => _eliminando = false);
    }
  }

  void _avisar(String texto, {required bool ok}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              ok ? Icons.check_circle_outline : Icons.error_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(texto)),
          ],
        ),
        backgroundColor: ok ? AppColors.exito : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todasMarcadas =
        _liquidaciones.isNotEmpty &&
        _seleccionadas.length == _liquidaciones.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Liquidaciones subidas',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Si subiste un archivo por error, márcalo y elimínalo.',
            style: TextStyle(fontSize: 15, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 16),

          // Filtros
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String?>(
                  initialValue: _periodo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Periodo'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todos los periodos'),
                    ),
                    ..._periodos.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p,
                        child: Text(_periodoLegible(p)),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _periodo = v);
                    _cargar();
                  },
                ),
              ),
              SizedBox(
                width: 300,
                child: TextField(
                  controller: _buscarController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Buscar por RUT o nombre',
                    suffixIcon: IconButton(
                      tooltip: 'Buscar',
                      icon: const Icon(Icons.search),
                      onPressed: _cargar,
                    ),
                  ),
                  onSubmitted: (_) => _cargar(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Barra de acciones
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: todasMarcadas,
                    onChanged: _liquidaciones.isEmpty || _eliminando
                        ? null
                        : (v) => setState(() {
                            if (v == true) {
                              _seleccionadas.addAll(
                                _liquidaciones.map((l) => l['id'] as int),
                              );
                            } else {
                              _seleccionadas.clear();
                            }
                          }),
                  ),
                  Text(
                    _seleccionadas.isEmpty
                        ? 'Marcar todas (${_liquidaciones.length})'
                        : _seleccionadas.length == 1
                        ? '1 seleccionada'
                        : '${_seleccionadas.length} seleccionadas',
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textoEtiqueta,
                    ),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _seleccionadas.isEmpty || _eliminando
                    ? null
                    : () => _confirmarYEliminar(_seleccionadas.toList()),
                icon: _eliminando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline),
                label: const Text('Eliminar seleccionadas'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: _seleccionadas.isEmpty
                        ? AppColors.borde
                        : AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: AppColors.borde),

          if (_cargando)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                ],
              ),
            )
          else if (_liquidaciones.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No hay liquidaciones subidas con estos filtros.',
                  style: TextStyle(color: AppColors.textoSecundario),
                ),
              ),
            )
          else
            ..._liquidaciones.map(_fila),
        ],
      ),
    );
  }

  Widget _fila(Map<String, dynamic> l) {
    final id = l['id'] as int;
    final marcada = _seleccionadas.contains(id);
    return Container(
      decoration: BoxDecoration(
        color: marcada ? AppColors.errorFondo : null,
        border: const Border(bottom: BorderSide(color: AppColors.borde)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Checkbox(
          value: marcada,
          onChanged: _eliminando
              ? null
              : (v) => setState(() {
                  if (v == true) {
                    _seleccionadas.add(id);
                  } else {
                    _seleccionadas.remove(id);
                  }
                }),
        ),
        title: Text(
          '${l['trabajador']} · ${_periodoLegible(l['periodo'])}',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.texto,
          ),
        ),
        subtitle: Text(
          '${l['rut']} · ${l['nombre_archivo']} · subida el ${l['fecha_subida']}',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textoSecundario,
          ),
        ),
        trailing: IconButton(
          tooltip: 'Eliminar esta liquidación',
          icon: const Icon(Icons.delete_outline, color: AppColors.error),
          onPressed: _eliminando ? null : () => _confirmarYEliminar([id]),
        ),
      ),
    );
  }
}
