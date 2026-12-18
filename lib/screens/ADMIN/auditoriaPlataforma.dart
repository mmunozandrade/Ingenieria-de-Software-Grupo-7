import 'dart:convert';

import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/auth/session_guard.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Auditoría interna de la plataforma, solo para el administrador.
///
/// Dos registros, ambos de solo lectura e inalterables:
/// - Cambios: quién modificó qué dato, cuándo, en qué módulo, y el valor antes
///   y después (log_auditoria).
/// - Accesos: inicios de sesión, intentos fallidos, bloqueos y cambios de
///   contraseña (auditoria_acceso).
class AuditoriaPlataformaScreen extends StatefulWidget {
  const AuditoriaPlataformaScreen({super.key});

  @override
  State<AuditoriaPlataformaScreen> createState() =>
      _AuditoriaPlataformaScreenState();
}

enum _Vista { cambios, accesos }

class _AuditoriaPlataformaScreenState extends State<AuditoriaPlataformaScreen> {
  final _buscarController = TextEditingController();
  _Vista _vista = _Vista.cambios;
  List<Map<String, dynamic>> _registros = [];
  List<(String, String)> _opciones = []; // (valor, nombre) del filtro
  String? _filtro; // módulo (cambios) o evento (accesos)
  DateTime? _desde;
  DateTime? _hasta;
  int _pagina = 1;
  int _total = 0;
  int _porPagina = 50;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _buscarController.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _legible(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _cargar({int pagina = 1}) async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final esCambios = _vista == _Vista.cambios;
    try {
      final token = await SessionService.obtenerToken();
      final buscar = _buscarController.text.trim();
      final params = <String, String>{
        'pagina': '$pagina',
        (esCambios ? 'modulo' : 'evento'): ?_filtro,
        if (_desde != null) 'desde': _iso(_desde!),
        if (_hasta != null) 'hasta': _iso(_hasta!),
        if (buscar.isNotEmpty) 'buscar': buscar,
      };
      final ruta = esCambios ? 'auditoria' : 'auditoria-accesos';
      final res = await http.get(
        Uri.parse('$apiBaseUrl/admin/$ruta').replace(queryParameters: params),
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      if (res.statusCode == 200 && data['success'] == true) {
        setState(() {
          _registros = List<Map<String, dynamic>>.from(data['registros']);
          _opciones = esCambios
              ? [
                  for (final m in List<String>.from(data['modulos'] ?? []))
                    (m, m),
                ]
              : [
                  for (final e in List<Map<String, dynamic>>.from(
                    data['eventos'] ?? [],
                  ))
                    (e['valor'] as String, e['nombre'] as String),
                ];
          _total = data['total'] ?? 0;
          _pagina = data['pagina'] ?? 1;
          _porPagina = data['por_pagina'] ?? 50;
        });
      } else {
        setState(
          () => _error =
              data['mensaje'] ??
              data['detail'] ??
              'No se pudo cargar la auditoría.',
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

  void _cambiarVista(_Vista v) {
    if (v == _vista) return;
    setState(() {
      _vista = v;
      _filtro = null;
      _registros = [];
      _opciones = [];
    });
    _cargar();
  }

  Future<void> _elegirFecha({required bool esDesde}) async {
    final hoy = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: (esDesde ? _desde : _hasta) ?? hoy,
      firstDate: DateTime(2020),
      lastDate: hoy,
      helpText: esDesde ? 'Desde' : 'Hasta',
    );
    if (elegida == null) return;
    setState(() => esDesde ? _desde = elegida : _hasta = elegida);
    _cargar();
  }

  void _limpiarFiltros() {
    setState(() {
      _filtro = null;
      _desde = null;
      _hasta = null;
      _buscarController.clear();
    });
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return SessionGuard(
      child: AuthGuard(
        rolRequerido: 'admin',
        child: Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            title: const Text('Auditoría de la plataforma'),
            actions: [
              IconButton(
                tooltip: 'Actualizar',
                onPressed: _cargando ? null : () => _cargar(pagina: _pagina),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, c) {
              final margen = c.maxWidth >= 760 ? 32.0 : 16.0;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: margen, vertical: 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _encabezado(),
                        const SizedBox(height: 20),
                        _selectorVista(),
                        const SizedBox(height: 16),
                        _filtros(),
                        const SizedBox(height: 16),
                        _contenido(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _encabezado() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: const Text(
            'Registro de auditoría',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Quién hizo qué y cuándo. Solo lo ve el administrador y los '
          'registros no se pueden editar ni borrar.',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
      ],
    );
  }

  Widget _selectorVista() {
    const vistas = [
      (_Vista.cambios, 'Cambios en datos', Icons.edit_note_outlined),
      (_Vista.accesos, 'Inicios de sesión', Icons.login_outlined),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in vistas)
          ChoiceChip(
            avatar: Icon(
              v.$3,
              size: 18,
              color: _vista == v.$1 ? Colors.white : AppColors.textoEtiqueta,
            ),
            label: Text(v.$2),
            selected: _vista == v.$1,
            selectedColor: AppColors.navy,
            showCheckmark: false,
            labelStyle: TextStyle(
              color: _vista == v.$1 ? Colors.white : AppColors.textoEtiqueta,
              fontWeight: FontWeight.w700,
            ),
            onSelected: (_) => _cambiarVista(v.$1),
          ),
      ],
    );
  }

  Widget _filtros() {
    final esCambios = _vista == _Vista.cambios;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 280,
            child: DropdownButtonFormField<String?>(
              key: ValueKey(_vista),
              initialValue: _filtro,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: esCambios ? 'Módulo' : 'Tipo de evento',
              ),
              items: [
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(esCambios ? 'Todos los módulos' : 'Todos'),
                ),
                for (final o in _opciones)
                  DropdownMenuItem<String?>(
                    value: o.$1,
                    child: Text(o.$2, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                setState(() => _filtro = v);
                _cargar();
              },
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _elegirFecha(esDesde: true),
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              _desde == null ? 'Desde' : 'Desde ${_legible(_desde!)}',
            ),
          ),
          OutlinedButton.icon(
            onPressed: () => _elegirFecha(esDesde: false),
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              _hasta == null ? 'Hasta' : 'Hasta ${_legible(_hasta!)}',
            ),
          ),
          SizedBox(
            width: 300,
            child: TextField(
              controller: _buscarController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: esCambios
                    ? 'Buscar persona o campo'
                    : 'Buscar correo o IP',
                suffixIcon: IconButton(
                  tooltip: 'Buscar',
                  icon: const Icon(Icons.search),
                  onPressed: _cargar,
                ),
              ),
              onSubmitted: (_) => _cargar(),
            ),
          ),
          TextButton(
            onPressed: _limpiarFiltros,
            child: const Text('Limpiar filtros'),
          ),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Row(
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
      );
    }
    final totalPaginas = _total == 0 ? 1 : ((_total - 1) ~/ _porPagina) + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _total == 1 ? '1 registro' : '$_total registros',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.textoEtiqueta,
          ),
        ),
        const SizedBox(height: 8),
        if (_registros.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.superficie,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borde),
            ),
            child: const Text(
              'No hay registros con estos filtros.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoSecundario),
            ),
          )
        else
          ..._registros.map(
            _vista == _Vista.cambios ? _tarjetaCambio : _tarjetaAcceso,
          ),
        if (_total > _porPagina)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _pagina > 1
                      ? () => _cargar(pagina: _pagina - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Anterior'),
                ),
                Text('Página $_pagina de $totalPaginas'),
                OutlinedButton.icon(
                  onPressed: _pagina < totalPaginas
                      ? () => _cargar(pagina: _pagina + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Siguiente'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ── Tarjetas ────────────────────────────────────────────────

  Widget _contenedor({required Widget child}) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.superficie,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.borde),
    ),
    child: child,
  );

  Widget _etiqueta(String texto, IconData icono, Color color, Color fondo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: AppTheme.formaMarca(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            texto,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaCambio(Map<String, dynamic> r) {
    final op = (r['operacion'] ?? '').toString().toUpperCase();
    final etiqueta = switch (op) {
      'INSERT' => _etiqueta(
        'Creó',
        Icons.add_circle_outline,
        AppColors.exito,
        AppColors.exitoFondo,
      ),
      'DELETE' => _etiqueta(
        'Eliminó',
        Icons.delete_outline,
        AppColors.error,
        AppColors.errorFondo,
      ),
      _ => _etiqueta(
        'Modificó',
        Icons.edit_outlined,
        AppColors.info,
        AppColors.infoFondo,
      ),
    };
    final trabajador = (r['trabajador_afectado'] ?? '').toString();
    final rutAdmin = (r['rut_administrador'] ?? '').toString();
    final anterior = (r['valor_anterior'] ?? '').toString();
    final nuevo = (r['valor_nuevo'] ?? '').toString();

    return _contenedor(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              etiqueta,
              Text(
                r['modulo'] ?? '—',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              Text(
                r['fecha_hora'] ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textoSecundario,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: AppColors.texto, height: 1.5),
              children: [
                const TextSpan(text: 'Hecho por '),
                TextSpan(
                  text: r['administrador'] ?? '—',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (rutAdmin.isNotEmpty) TextSpan(text: ' ($rutAdmin)'),
                if (trabajador.isNotEmpty) ...[
                  const TextSpan(text: ' · Trabajador: '),
                  TextSpan(
                    text: trabajador,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Campo: ${r['campo'] ?? '—'}',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textoSecundario,
            ),
          ),
          if (anterior.isNotEmpty || nuevo.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Antes: ${anterior.isEmpty ? '—' : anterior}',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textoEtiqueta,
                  ),
                ),
                const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: AppColors.textoSecundario,
                ),
                Text(
                  'Ahora: ${nuevo.isEmpty ? '—' : nuevo}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.texto,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tarjetaAcceso(Map<String, dynamic> r) {
    final evento = (r['evento'] ?? '').toString();
    final nombre = (r['evento_nombre'] ?? evento).toString();
    final etiqueta = switch (evento) {
      'login_ok' => _etiqueta(
        nombre,
        Icons.check_circle_outline,
        AppColors.exito,
        AppColors.exitoFondo,
      ),
      'login_fallido' => _etiqueta(
        nombre,
        Icons.error_outline,
        AppColors.alerta,
        AppColors.alertaFondo,
      ),
      'cuenta_bloqueada' => _etiqueta(
        nombre,
        Icons.lock_outline,
        AppColors.error,
        AppColors.errorFondo,
      ),
      _ => _etiqueta(
        nombre,
        Icons.info_outline,
        AppColors.info,
        AppColors.infoFondo,
      ),
    };
    final ip = (r['ip'] ?? '').toString();
    final detalle = (r['detalle'] ?? '').toString();

    return _contenedor(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              etiqueta,
              Text(
                r['correo'] ?? '—',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              Text(
                r['fecha_hora'] ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textoSecundario,
                ),
              ),
            ],
          ),
          if (ip.isNotEmpty || detalle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (detalle.isNotEmpty) detalle,
                if (ip.isNotEmpty) 'IP $ip',
              ].join(' · '),
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textoSecundario,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
