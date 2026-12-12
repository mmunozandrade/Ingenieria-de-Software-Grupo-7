import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/utils/descargas.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrlAprob = apiBaseUrl;

/// Bandeja del administrador para aprobar o rechazar solicitudes de vacaciones.
///
/// Muestra por cada solicitud el saldo actual y el que quedaría al aprobar
/// (con aviso si se excede), exige un motivo de al menos 10 caracteres al
/// rechazar y pide confirmación antes de aprobar. El servidor valida de nuevo
/// y descuenta el saldo; esta pantalla solo presenta y envía la decisión.
class AprobarSolicitudesV extends StatefulWidget {
  const AprobarSolicitudesV({super.key});

  @override
  State<AprobarSolicitudesV> createState() => _AprobarSolicitudesVState();
}

class _AprobarSolicitudesVState extends State<AprobarSolicitudesV> {
  String _estado = 'Pendiente';
  int? _anio;
  String _busqueda = '';
  bool _cargando = true;
  String _error = '';
  List<Map<String, dynamic>> _solicitudes = [];
  final Map<int, TextEditingController> _obs = {};
  final Set<int> _procesando = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in _obs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final params = <String, String>{'estado': _estado};
      if (_anio != null) params['anio'] = '$_anio';
      final r = await http
          .get(
            Uri.parse(
              '$_apiUrlAprob/admin/solicitudes-vacaciones',
            ).replace(queryParameters: params),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        final lista = List<Map<String, dynamic>>.from(
          data['solicitudes'] ?? [],
        );
        for (final s in lista) {
          _obs[s['id_solicitud'] as int] ??= TextEditingController();
        }
        setState(() => _solicitudes = lista);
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

  void _aviso(String texto, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: ok ? AppColors.exito : AppColors.error,
      ),
    );
  }

  Future<void> _decidir(Map<String, dynamic> s, String decision) async {
    final id = s['id_solicitud'] as int;
    final observacion = _obs[id]?.text.trim() ?? '';

    if (decision == 'Rechazada') {
      if (observacion.length < 10) {
        _aviso('El motivo es obligatorio al rechazar (mínimo 10 caracteres).');
        return;
      }
      if (observacion.length > 500) {
        _aviso('El motivo no puede superar 500 caracteres.');
        return;
      }
    } else {
      final excede = (s['dias_habiles'] as int) > (s['saldo_actual'] as int);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Aprobar solicitud'),
          content: Text(
            '${s['nombre']} tendrá ${s['fecha_inicio']} a ${s['fecha_fin']} de vacaciones '
            '(${s['dias_habiles']} días hábiles).'
            '${excede ? '\n\nAtención: supera el saldo disponible (${s['saldo_actual']}). El saldo quedará en 0.' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Aprobar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() => _procesando.add(id));
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .put(
            Uri.parse('$_apiUrlAprob/admin/solicitudes-vacaciones/$id'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'estado': decision, 'observacion': observacion}),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        _aviso(
          decision == 'Aprobada'
              ? 'Solicitud aprobada correctamente'
              : 'Solicitud rechazada',
          ok: true,
        );
        if (decision == 'Aprobada' && data['pdf_disponible'] == true) {
          await _descargarPDF(id, (s['nombre'] ?? 'trabajador').toString());
        }
        _obs[id]?.clear();
        await _cargar();
      } else {
        _aviso((data['mensaje'] ?? 'Error al procesar').toString());
      }
    } catch (_) {
      _aviso('No se pudo conectar al servidor.');
    } finally {
      if (mounted) setState(() => _procesando.remove(id));
    }
  }

  Future<void> _descargarPDF(int idSolicitud, String nombre) async {
    try {
      final token = await SessionService.obtenerToken();
      final r = await http.get(
        Uri.parse('$_apiUrlAprob/vacaciones/recibo/$idSolicitud'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final esPdf = (r.headers['content-type'] ?? '').contains(
        'application/pdf',
      );
      if (r.statusCode == 200 && esPdf) {
        descargarArchivo(
          r.bodyBytes,
          'recibo_vacaciones_$idSolicitud.pdf',
          tipo: 'application/pdf',
        );
        _aviso('Recibo de $nombre descargado', ok: true);
      } else {
        _aviso('No se pudo generar el recibo');
      }
    } catch (_) {
      _aviso('No se pudo conectar al servidor.');
    }
  }

  // ── Interfaz ───────────────────────────────────────────────
  List<Map<String, dynamic>> get _visibles {
    final q = _busqueda.trim().toLowerCase();
    if (q.isEmpty) return _solicitudes;
    return _solicitudes
        .where(
          (s) =>
              '${s['nombre']}'.toLowerCase().contains(q) ||
              '${s['cargo']}'.toLowerCase().contains(q) ||
              '${s['rut']}'.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibles = _visibles;
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Solicitudes de vacaciones',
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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final e in [
                    'Pendiente',
                    'Aprobada',
                    'Rechazada',
                    'Cancelada',
                    'Todas',
                  ])
                    ChoiceChip(
                      selected: _estado == e,
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                        color: _estado == e
                            ? Colors.white
                            : AppColors.textoEtiqueta,
                        fontWeight: FontWeight.w600,
                      ),
                      label: Text(
                        e == 'Todas'
                            ? 'Todas'
                            : (e == 'Pendiente' ? 'Pendientes' : '${e}s'),
                      ),
                      onSelected: (_) {
                        setState(() => _estado = e);
                        _cargar();
                      },
                    ),
                  SizedBox(
                    width: 160,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _anio,
                      isDense: true,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Año'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        for (final a in List.generate(
                          5,
                          (i) => DateTime.now().year + 1 - i,
                        ))
                          DropdownMenuItem<int?>(value: a, child: Text('$a')),
                      ],
                      onChanged: (v) {
                        setState(() => _anio = v);
                        _cargar();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _busqueda = v),
                decoration: const InputDecoration(
                  hintText: 'Buscar por nombre, cargo o RUT…',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 16),
              if (_cargando)
                const Padding(
                  padding: EdgeInsets.all(40),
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
              else if (visibles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(
                        _estado == 'Pendiente'
                            ? Icons.check_circle_outline
                            : Icons.inbox_outlined,
                        size: 52,
                        color: _estado == 'Pendiente'
                            ? AppColors.exito
                            : AppColors.placeholder,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _estado == 'Pendiente' && _busqueda.isEmpty
                            ? 'No hay solicitudes pendientes. ¡Estás al día!'
                            : 'No hay solicitudes con este filtro.',
                        style: const TextStyle(
                          color: AppColors.textoSecundario,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${visibles.length} solicitud${visibles.length == 1 ? '' : 'es'}',
                    style: const TextStyle(
                      color: AppColors.textoSecundario,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                for (final s in visibles) _tarjeta(s),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipEstado(String estado) {
    final (icono, color, fondo) = switch (estado) {
      'Aprobada' => (
        Icons.check_circle_outline,
        AppColors.exito,
        AppColors.exitoFondo,
      ),
      'Rechazada' => (
        Icons.cancel_outlined,
        AppColors.error,
        AppColors.errorFondo,
      ),
      'Cancelada' => (
        Icons.block,
        AppColors.textoSecundario,
        const Color(0xFFF1F5F9),
      ),
      _ => (Icons.hourglass_bottom, AppColors.alerta, AppColors.alertaFondo),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            estado,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dato(IconData icono, String texto, {Color? color}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icono, size: 16, color: color ?? AppColors.textoSecundario),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 13,
            color: color ?? AppColors.textoSecundario,
          ),
        ),
      ),
    ],
  );

  Widget _tarjeta(Map<String, dynamic> s) {
    final id = s['id_solicitud'] as int;
    final estado = (s['estado'] ?? 'Pendiente').toString();
    final pendiente = estado == 'Pendiente';
    final progresivo = s['tipo_dias'] == 'progresivo';
    final dias = s['dias_habiles'] as int;
    final saldo = s['saldo_actual'] as int;
    final excede = dias > saldo;
    final procesando = _procesando.contains(id);
    final obs = (s['observacion'] ?? '').toString();

    return Semantics(
      container: true,
      label:
          '${s['nombre']}, ${s['fecha_inicio']} al ${s['fecha_fin']}, $dias días hábiles, estado $estado',
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.navy.withValues(alpha: 0.1),
                  child: Text(
                    '${s['nombre']}'.trim().isEmpty
                        ? '?'
                        : '${s['nombre']}'.trim()[0].toUpperCase(),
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
                        '${s['nombre']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: AppColors.texto,
                        ),
                      ),
                      Text(
                        '${s['cargo']}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                _chipEstado(estado),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                _dato(
                  Icons.date_range_outlined,
                  '${s['fecha_inicio']} → ${s['fecha_fin']}',
                ),
                _dato(Icons.event_note_outlined, '$dias días hábiles'),
                _dato(
                  progresivo ? Icons.trending_up : Icons.beach_access_outlined,
                  progresivo ? 'Días progresivos' : 'Días normales',
                ),
                _dato(
                  Icons.send_outlined,
                  'Solicitada el ${s['fecha_solicitud']}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: excede ? AppColors.alertaFondo : AppColors.campo,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: excede
                      ? AppColors.alerta.withValues(alpha: 0.4)
                      : AppColors.borde,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    excede
                        ? Icons.warning_amber_rounded
                        : Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: excede
                        ? AppColors.alerta
                        : AppColors.textoSecundario,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      excede
                          ? 'Saldo actual: $saldo. Esta solicitud ($dias) lo supera.'
                          : 'Saldo actual: $saldo  →  si se aprueba: ${s['saldo_despues']}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: excede
                            ? AppColors.alerta
                            : AppColors.textoEtiqueta,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!pendiente && obs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Observación: $obs',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textoEtiqueta,
                ),
              ),
            ],
            if (!pendiente && '${s['nombre_admin']}'.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Resuelta por ${s['nombre_admin']}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textoSecundario,
                ),
              ),
            ],
            if (pendiente) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _obs[id],
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Observación',
                  helperText: 'Obligatoria al rechazar (mínimo 10 caracteres).',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: procesando
                        ? null
                        : () => _decidir(s, 'Aprobada'),
                    icon: procesando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: const Text('Aprobar'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.exito,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: procesando
                        ? null
                        : () => _decidir(s, 'Rechazada'),
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ],
            if (estado == 'Aprobada') ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _descargarPDF(id, '${s['nombre']}'),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Descargar recibo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
