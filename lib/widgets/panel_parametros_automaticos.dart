import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Estado de la actualización automática de parámetros (SII y Previred):
/// qué valores del periodo están cargados, de dónde salieron, alertas y el
/// botón "Actualizar ahora". Se muestra arriba en Parámetros del sistema.
class PanelParametrosAutomaticos extends StatefulWidget {
  const PanelParametrosAutomaticos({super.key});

  @override
  State<PanelParametrosAutomaticos> createState() =>
      _PanelParametrosAutomaticosState();
}

class _PanelParametrosAutomaticosState
    extends State<PanelParametrosAutomaticos> {
  Map<String, dynamic>? _estado;
  String? _periodo; // MM/AAAA elegido
  bool _cargando = true;
  bool _actualizando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final token = await SessionService.obtenerToken();
      final uri = Uri.parse('$apiBaseUrl/admin/parametros/estado').replace(
        queryParameters: _periodo == null ? null : {'periodo': _periodo!},
      );
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200 && data['success'] == true) {
        setState(() {
          _estado = Map<String, dynamic>.from(data);
          _periodo ??= data['periodo'];
        });
      } else {
        setState(
          () => _error =
              data['mensaje'] ??
              data['detail'] ??
              'No se pudo revisar el estado de los parámetros.',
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

  Future<void> _actualizarAhora() async {
    setState(() => _actualizando = true);
    Map<String, dynamic>? resultado;
    String? error;
    try {
      final token = await SessionService.obtenerToken();
      final res = await http.post(
        Uri.parse('$apiBaseUrl/admin/parametros/actualizar-ahora'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'periodo': _periodo}),
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['success'] == true) {
        resultado = Map<String, dynamic>.from(data);
      } else {
        error = data['mensaje'] ?? data['detail'] ?? 'No se pudo actualizar.';
      }
    } catch (_) {
      error =
          'No se pudo conectar al servidor. Revisa tu conexión e inténtalo '
          'de nuevo.';
    }
    if (!mounted) return;
    setState(() => _actualizando = false);
    await _mostrarResultado(resultado, error);
    _cargar();
  }

  Future<void> _mostrarResultado(Map<String, dynamic>? r, String? error) async {
    List<String> lista(String k) => List<String>.from(r?[k] ?? []);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          error != null
              ? Icons.error_outline
              : (lista('pendientes').isEmpty && lista('alertas').isEmpty)
              ? Icons.check_circle_outline
              : Icons.info_outline,
          color: error != null
              ? AppColors.error
              : (lista('pendientes').isEmpty && lista('alertas').isEmpty)
              ? AppColors.exito
              : AppColors.alerta,
          size: 36,
        ),
        title: Text(error != null ? 'No se pudo actualizar' : 'Resultado'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error ?? (r?['mensaje'] ?? ''),
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
                if (r != null) ...[
                  _grupoResultado(
                    'Actualizados',
                    lista('actualizados'),
                    Icons.check_circle_outline,
                    AppColors.exito,
                  ),
                  _grupoResultado(
                    'Alertas para revisar',
                    lista('alertas'),
                    Icons.warning_amber_outlined,
                    AppColors.alerta,
                  ),
                  _grupoResultado(
                    'Pendientes (se reintentará solo)',
                    lista('pendientes'),
                    Icons.schedule,
                    AppColors.info,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Widget _grupoResultado(
    String titulo,
    List<String> filas,
    IconData icono,
    Color color,
  ) {
    if (filas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          for (final f in filas)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 28),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: _cargando && _estado == null
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null && _estado == null
          ? _mensajeError()
          : _contenido(),
    );
  }

  Widget _mensajeError() {
    return Row(
      children: [
        const Icon(Icons.cloud_off, color: AppColors.error),
        const SizedBox(width: 10),
        Expanded(child: Text(_error!)),
        TextButton(onPressed: _cargar, child: const Text('Reintentar')),
      ],
    );
  }

  Widget _contenido() {
    final e = _estado!;
    final items = List<Map<String, dynamic>>.from(e['items'] ?? []);
    final alertas = List<Map<String, dynamic>>.from(e['alertas'] ?? []);
    final periodos = List<Map<String, dynamic>>.from(
      e['periodos_disponibles'] ?? [],
    );
    final ultima = e['ultima_revision'] as Map<String, dynamic>?;
    final faltan = items.where((i) => i['origen'] == 'Falta').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.azulSuave,
                borderRadius: AppTheme.formaMarca(14),
              ),
              child: const Icon(Icons.autorenew, color: AppColors.azul),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Actualización automática',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Los valores se cargan solos el día 1 de cada mes a las '
                    '00:00 con los datos del mes anterior, desde el SII y '
                    'Previred. Próxima actualización: '
                    '${e['proxima_actualizacion'] ?? '—'}.',
                    style: const TextStyle(
                      color: AppColors.textoSecundario,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Periodo y acción principal
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Periodo:',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textoEtiqueta,
              ),
            ),
            for (final p in periodos)
              ChoiceChip(
                label: Text(_capitalizar(p['nombre'] as String)),
                selected: _periodo == p['valor'],
                selectedColor: AppColors.navy,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: _periodo == p['valor']
                      ? Colors.white
                      : AppColors.textoEtiqueta,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_actualizando || _cargando)
                    ? null
                    : (_) {
                        setState(() => _periodo = p['valor'] as String);
                        _cargar();
                      },
              ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _actualizando ? null : _actualizarAhora,
              icon: _actualizando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync),
              label: Text(
                _actualizando ? 'Consultando fuentes…' : 'Actualizar ahora',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Estado por parámetro
        LayoutBuilder(
          builder: (context, c) {
            final columnas = c.maxWidth >= 900
                ? 3
                : (c.maxWidth >= 560 ? 2 : 1);
            final ancho = (c.maxWidth - (columnas - 1) * 12) / columnas;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final i in items)
                  SizedBox(width: ancho, child: _itemEstado(i)),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Text(
          ultima == null
              ? 'Aún no se ha hecho ninguna actualización automática.'
              : 'Última revisión: ${ultima['fecha']} · ${ultima['por']} · '
                    '${ultima['resultado']}',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textoSecundario,
          ),
        ),
        if (faltan > 0) ...[
          const SizedBox(height: 12),
          _aviso(
            Icons.error_outline,
            AppColors.error,
            AppColors.errorFondo,
            faltan == 1
                ? 'Falta 1 valor de este periodo. Usa "Actualizar ahora" o '
                      'ingrésalo a mano en su tarjeta.'
                : 'Faltan $faltan valores de este periodo. Usa "Actualizar '
                      'ahora" o ingrésalos a mano en sus tarjetas.',
          ),
        ],
        if (alertas.isNotEmpty) ...[
          const SizedBox(height: 12),
          _aviso(
            Icons.warning_amber_outlined,
            AppColors.alerta,
            AppColors.alertaFondo,
            null,
            filas: [
              for (final a in alertas)
                '${a['fecha']} · ${a['campo']}: '
                    '${(a['detalle'] as String).split(' · fuente:').first}',
            ],
          ),
        ],
      ],
    );
  }

  String _capitalizar(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Widget _itemEstado(Map<String, dynamic> i) {
    final origen = i['origen'] as String;
    final (icono, color) = switch (origen) {
      'Falta' => (Icons.error_outline, AppColors.error),
      'Manual' => (Icons.edit_outlined, AppColors.info),
      _ => (Icons.check_circle_outline, AppColors.exito),
    };
    final detalle = origen == 'Falta'
        ? 'Sin valor'
        : [
            origen == 'Vigente' ? 'Vigente' : origen,
            if (i['fecha'] != null) i['fecha'],
          ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.campo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borde),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i['nombre'] ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.texto,
                  ),
                ),
                Text(
                  i['valor'] ?? '—',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  detalle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textoSecundario,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aviso(
    IconData icono,
    Color color,
    Color fondo,
    String? texto, {
    List<String> filas = const [],
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (texto != null)
                  Text(texto, style: const TextStyle(height: 1.5)),
                if (filas.isNotEmpty) ...[
                  const Text(
                    'Alertas para revisar',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.texto,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final f in filas)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        f,
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
