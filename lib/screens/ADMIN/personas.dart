import 'dart:convert';

import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/auth/session_guard.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/ADMIN/cuentasPendientes.dart';
import 'package:aconcagua/screens/ADMIN/fichaEmpleadoAdmin.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Directorio del personal para el administrador.
///
/// Antes, para encontrar a alguien había que escribir al menos 3 letras del
/// apellido o el RUT exacto, y no había forma de ver quién tenía la cuenta
/// bloqueada o seguía con la clave temporal. Aquí se ve a todo el personal de
/// una vez, con el estado de su cuenta, y desde cada fila se abre su ficha
/// (donde se cambia el rol) o se restablece su contraseña.
class PersonasScreen extends StatefulWidget {
  const PersonasScreen({super.key});

  @override
  State<PersonasScreen> createState() => _PersonasScreenState();
}

enum _Filtro { todas, porHabilitar, bloqueadas, claveTemporal }

class _PersonasScreenState extends State<PersonasScreen> {
  List<Map<String, dynamic>> _personas = [];
  bool _cargando = true;
  String? _error;
  String _busqueda = '';
  String _rol = 'todos';
  _Filtro _filtro = _Filtro.todas;
  dynamic _idSeleccionado;
  final _busquedaCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final token = await SessionService.obtenerToken();
      final headers = {'Authorization': 'Bearer $token'};
      final respuestas = await Future.wait([
        http
            .get(
              Uri.parse('$apiBaseUrl/buscar-empleados?todos=true'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 20)),
        http
            .get(
              Uri.parse('$apiBaseUrl/admin/personas-estado'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 20)),
      ]);
      final empleados = jsonDecode(utf8.decode(respuestas[0].bodyBytes));
      final estados = jsonDecode(utf8.decode(respuestas[1].bodyBytes));
      if (empleados['success'] != true) {
        throw Exception(empleados['mensaje'] ?? 'No se pudo cargar');
      }
      final porId = <dynamic, Map<String, dynamic>>{
        if (estados['success'] == true)
          for (final e in List<Map<String, dynamic>>.from(
            estados['personas'] ?? [],
          ))
            e['persona_id']: e,
      };
      final lista = <Map<String, dynamic>>[
        for (final e in List<Map<String, dynamic>>.from(
          empleados['empleados'] ?? [],
        ))
          {...e, 'estado': porId[e['id_empleado']] ?? const {}},
      ];
      if (!mounted) return;
      setState(() => _personas = lista);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error =
            'No se pudo cargar el personal. Revisa tu conexión e inténtalo de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  // ── Filtros ────────────────────────────────────────────────────
  static bool _porHabilitar(Map p) =>
      (p['estado']['estado_cuenta'] ?? 'activa') != 'activa';
  static bool _bloqueada(Map p) => p['estado']['bloqueada'] == true;
  static bool _claveTemporal(Map p) => p['estado']['clave_temporal'] == true;

  String _rolDe(Map p) =>
      (p['rol'] ?? p['estado']['rol'] ?? 'usuario').toString();

  List<Map<String, dynamic>> get _visibles {
    final q = _normalizar(_busqueda);
    return _personas.where((p) {
      if (_rol != 'todos' && _rolDe(p) != _rol) return false;
      switch (_filtro) {
        case _Filtro.porHabilitar:
          if (!_porHabilitar(p)) return false;
        case _Filtro.bloqueadas:
          if (!_bloqueada(p)) return false;
        case _Filtro.claveTemporal:
          if (!_claveTemporal(p)) return false;
        case _Filtro.todas:
          break;
      }
      if (q.isEmpty) return true;
      final texto = _normalizar(
        '${p['nombres']} ${p['apellidos']} ${p['cargo']} '
        '${p['estado']['departamento'] ?? ''}',
      );
      final rut = (p['rut'] ?? '').toString().replaceAll(
        RegExp(r'[.\-\s]'),
        '',
      );
      final qRut = q.replaceAll(RegExp(r'[.\-\s]'), '');
      return texto.contains(q) || (qRut.isNotEmpty && rut.contains(qRut));
    }).toList();
  }

  static String _normalizar(String s) {
    const desde = 'áéíóúüñ';
    const hacia = 'aeiouun';
    var r = s.toLowerCase().trim();
    for (var i = 0; i < desde.length; i++) {
      r = r.replaceAll(desde[i], hacia[i]);
    }
    return r;
  }

  // ── Acciones ───────────────────────────────────────────────────
  Future<void> _abrirFicha(Map<String, dynamic> p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FichaEmpleadoAdmin(empleado: p)),
    );
    if (mounted) _cargar();
  }

  Future<void> _crearTrabajador() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CuentasPendientes()),
    );
    if (mounted) _cargar();
  }

  Future<void> _restablecerClave(Map<String, dynamic> p) async {
    final nombre = '${p['nombres']} ${p['apellidos']}'.trim();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer contraseña'),
        content: Text(
          'Se generará una contraseña temporal para $nombre y se desbloqueará '
          'su cuenta. La contraseña actual dejará de funcionar y deberá '
          'elegir una nueva al ingresar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restablecer contraseña'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .post(
            Uri.parse('$apiBaseUrl/admin/restablecer-contrasena'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'persona_id': p['id_empleado']}),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(utf8.decode(r.bodyBytes));
      if (!mounted) return;
      if (data['success'] == true) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Contraseña temporal generada'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Correo: ${data['correo']}'),
                const SizedBox(height: 14),
                const Text('Contraseña temporal:'),
                const SizedBox(height: 4),
                SelectableText(
                  '${data['contrasena_temporal']}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Entrégasela a la persona ahora: no volverá a mostrarse.',
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
        if (mounted) _cargar();
      } else {
        _aviso(data['mensaje'] ?? 'No se pudo restablecer la contraseña');
      }
    } catch (_) {
      _aviso('No se pudo conectar al servidor');
    }
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), backgroundColor: AppColors.error),
    );
  }

  // ── Interfaz ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return SessionGuard(
      child: AuthGuard(
        rolRequerido: 'admin',
        child: Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            title: const Text('Personas'),
            actions: [
              IconButton(
                tooltip: 'Actualizar',
                onPressed: _cargando ? null : _cargar,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: _cuerpo(),
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (_cargando && _personas.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _personas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    final visibles = _visibles;
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth >= 760;
        // Pantallas anchas: lista + panel de detalle (patrón de herramienta
        // interna). En pantallas angostas, tocar una persona abre su ficha.
        final conPanel = c.maxWidth >= 1200;
        Map<String, dynamic>? seleccionada;
        if (conPanel) {
          for (final p in _personas) {
            if (p['id_empleado'] == _idSeleccionado) seleccionada = p;
          }
        }
        final lista = ListView(
          padding: EdgeInsets.fromLTRB(
            ancho ? 32 : 16,
            24,
            ancho ? 32 : 16,
            40,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _encabezado(ancho),
                    const SizedBox(height: 20),
                    _indicadores(ancho),
                    const SizedBox(height: 20),
                    _buscador(),
                    const SizedBox(height: 12),
                    _chipsRol(),
                    const SizedBox(height: 16),
                    Text(
                      visibles.length == 1
                          ? '1 persona'
                          : '${visibles.length} personas',
                      style: const TextStyle(
                        color: AppColors.textoSecundario,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (visibles.isEmpty)
                      _sinResultados()
                    else
                      for (final p in visibles)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _FilaPersona(
                            persona: p,
                            rol: _rolDe(p),
                            ancho: ancho,
                            seleccionada:
                                conPanel && p['id_empleado'] == _idSeleccionado,
                            onSeleccionar: conPanel
                                ? () => setState(
                                    () => _idSeleccionado = p['id_empleado'],
                                  )
                                : () => _abrirFicha(p),
                            onFicha: () => _abrirFicha(p),
                            onRestablecer: () => _restablecerClave(p),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        );
        if (!conPanel) return lista;
        final animar = !MediaQuery.disableAnimationsOf(context);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: lista),
            Container(
              width: 400,
              decoration: const BoxDecoration(
                color: AppColors.superficie,
                border: Border(left: BorderSide(color: AppColors.borde)),
              ),
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: animar ? 220 : 0),
                child: seleccionada == null
                    ? const _PanelVacio()
                    : _PanelPersona(
                        key: ValueKey(seleccionada['id_empleado']),
                        persona: seleccionada,
                        rol: _rolDe(seleccionada),
                        onFicha: () => _abrirFicha(seleccionada!),
                        onRestablecer: () => _restablecerClave(seleccionada!),
                        onCerrar: () => setState(() => _idSeleccionado = null),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _encabezado(bool ancho) {
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: const Text(
            'Personal de la clínica',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Busca a cualquier persona, revisa el estado de su cuenta y abre su ficha.',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
      ],
    );
    final boton = FilledButton.icon(
      onPressed: _crearTrabajador,
      icon: const Icon(Icons.person_add_alt_1_outlined),
      label: const Text('Crear trabajador'),
    );
    if (!ancho) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [titulo, const SizedBox(height: 14), boton],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: titulo),
        const SizedBox(width: 16),
        boton,
      ],
    );
  }

  Widget _indicadores(bool ancho) {
    final datos = [
      (
        _Filtro.todas,
        'En total',
        _personas.length,
        Icons.groups_outlined,
        AppColors.azul,
      ),
      (
        _Filtro.porHabilitar,
        'Por habilitar',
        _personas.where(_porHabilitar).length,
        Icons.hourglass_empty,
        AppColors.info,
      ),
      (
        _Filtro.bloqueadas,
        'Bloqueadas',
        _personas.where(_bloqueada).length,
        Icons.lock_outline,
        AppColors.error,
      ),
      (
        _Filtro.claveTemporal,
        'Con clave temporal',
        _personas.where(_claveTemporal).length,
        Icons.key_outlined,
        AppColors.alerta,
      ),
    ];
    return GridView.count(
      crossAxisCount: ancho ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: ancho ? 2.2 : 1.6,
      children: [
        for (final d in datos)
          _Indicador(
            etiqueta: d.$2,
            valor: d.$3,
            icono: d.$4,
            color: d.$5,
            activo: _filtro == d.$1,
            onTap: () => setState(
              () => _filtro = _filtro == d.$1 ? _Filtro.todas : d.$1,
            ),
          ),
      ],
    );
  }

  Widget _buscador() {
    return TextField(
      controller: _busquedaCtrl,
      onChanged: (v) => setState(() => _busqueda = v),
      decoration: InputDecoration(
        hintText: 'Buscar por nombre, RUT, cargo o área',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _busqueda.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpiar búsqueda',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _busquedaCtrl.clear();
                  setState(() => _busqueda = '');
                },
              ),
      ),
    );
  }

  Widget _chipsRol() {
    const roles = [
      ('todos', 'Todos'),
      ('usuario', 'Trabajadores'),
      ('jefe', 'Jefaturas'),
      ('admin', 'Administración'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in roles)
          ChoiceChip(
            label: Text(r.$2),
            selected: _rol == r.$1,
            selectedColor: AppColors.navy,
            showCheckmark: false,
            labelStyle: TextStyle(
              color: _rol == r.$1 ? Colors.white : AppColors.textoEtiqueta,
              fontWeight: FontWeight.w700,
            ),
            onSelected: (_) => setState(() => _rol = r.$1),
          ),
      ],
    );
  }

  Widget _sinResultados() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.person_search_outlined,
            size: 40,
            color: AppColors.textoSecundario,
          ),
          const SizedBox(height: 10),
          const Text(
            'Nadie coincide con la búsqueda y los filtros elegidos.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () {
              _busquedaCtrl.clear();
              setState(() {
                _busqueda = '';
                _rol = 'todos';
                _filtro = _Filtro.todas;
              });
            },
            child: const Text('Quitar filtros'),
          ),
        ],
      ),
    );
  }
}

/// Indicador que además funciona como filtro: al tocarlo se muestra solo ese
/// grupo; al tocarlo otra vez se vuelve a ver a todos.
class _Indicador extends StatelessWidget {
  final String etiqueta;
  final int valor;
  final IconData icono;
  final Color color;
  final bool activo;
  final VoidCallback onTap;

  const _Indicador({
    required this.etiqueta,
    required this.valor,
    required this.icono,
    required this.color,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: activo,
      label: '$etiqueta: $valor. ${activo ? 'Filtro activo' : 'Filtrar'}',
      excludeSemantics: true,
      child: Material(
        color: activo ? color.withValues(alpha: 0.08) : AppColors.superficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: activo ? color : AppColors.borde,
            width: activo ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: AppTheme.formaMarca(14),
                  ),
                  child: Icon(icono, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$valor',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                            height: 1.1,
                          ),
                        ),
                      ),
                      Text(
                        etiqueta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textoSecundario,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaPersona extends StatefulWidget {
  final Map<String, dynamic> persona;
  final String rol;
  final bool ancho;
  final bool seleccionada;
  final VoidCallback onSeleccionar;
  final VoidCallback onFicha;
  final VoidCallback onRestablecer;

  const _FilaPersona({
    required this.persona,
    required this.rol,
    required this.ancho,
    required this.seleccionada,
    required this.onSeleccionar,
    required this.onFicha,
    required this.onRestablecer,
  });

  @override
  State<_FilaPersona> createState() => _FilaPersonaState();
}

class _FilaPersonaState extends State<_FilaPersona> {
  bool _sobre = false;

  String get _iniciales => _inicialesDe(widget.persona);

  @override
  Widget build(BuildContext context) {
    final p = widget.persona;
    final estado = Map<String, dynamic>.from(p['estado'] ?? const {});
    final nombre = '${p['nombres'] ?? ''} ${p['apellidos'] ?? ''}'.trim();
    final departamento = estado['departamento'];
    final ultimo = estado['ultimo_acceso'];

    final insignias = _insigniasDe(estado, widget.rol);

    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          nombre,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          [
            p['cargo'],
            ?departamento,
          ].where((x) => x != null && '$x'.isNotEmpty && x != '—').join(', '),
          style: const TextStyle(color: AppColors.textoEtiqueta),
        ),
        const SizedBox(height: 2),
        Text(
          'RUT ${p['rut'] ?? '—'}   Último ingreso: ${ultimo ?? 'nunca'}',
          style: const TextStyle(
            color: AppColors.textoSecundario,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: insignias),
      ],
    );

    final acciones = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: widget.onFicha,
          icon: const Icon(Icons.badge_outlined, size: 20),
          label: const Text('Ver ficha'),
        ),
        const SizedBox(width: 4),
        PopupMenuButton<String>(
          tooltip: 'Más acciones para $nombre',
          icon: const Icon(Icons.more_vert, color: AppColors.navy),
          onSelected: (v) {
            if (v == 'clave') widget.onRestablecer();
            if (v == 'rol') widget.onFicha();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'rol',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.manage_accounts_outlined),
                title: Text('Cambiar rol o equipo'),
              ),
            ),
            PopupMenuItem(
              value: 'clave',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.lock_reset),
                title: Text('Restablecer contraseña'),
              ),
            ),
          ],
        ),
      ],
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _sobre = true),
      onExit: (_) => setState(() => _sobre = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: widget.seleccionada
              ? AppColors.azulSuave
              : AppColors.superficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.seleccionada || _sobre
                ? AppColors.azul
                : AppColors.borde,
            width: widget.seleccionada ? 2 : (_sobre ? 1.5 : 1),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: _sobre ? 0.08 : 0.03),
              blurRadius: _sobre ? 18 : 6,
              offset: Offset(0, _sobre ? 6 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onSeleccionar,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: widget.ancho
                  ? Row(
                      children: [
                        _avatar(),
                        const SizedBox(width: 16),
                        Expanded(child: datos),
                        const SizedBox(width: 12),
                        acciones,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _avatar(),
                            const SizedBox(width: 12),
                            Expanded(child: datos),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: acciones,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar() {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _sobre || widget.seleccionada
            ? AppColors.azul
            : AppColors.azulSuave,
        borderRadius: AppTheme.formaMarca(16),
      ),
      child: Text(
        _iniciales,
        style: TextStyle(
          color: _sobre || widget.seleccionada ? Colors.white : AppColors.azul,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
    );
  }
}

class _Insignia extends StatelessWidget {
  final String texto;
  final Color color;
  final Color fondo;
  final IconData? icono;

  const _Insignia({
    required this.texto,
    required this.color,
    required this.fondo,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 15, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            texto,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}

const _etiquetasRol = {
  'usuario': 'Trabajador',
  'jefe': 'Jefatura',
  'admin': 'Administración',
};

String _inicialesDe(Map<String, dynamic> p) {
  final a = (p['primer_nombre'] ?? p['nombres'] ?? '').toString().trim();
  final b = (p['apellido_paterno'] ?? p['apellidos'] ?? '').toString().trim();
  return '${a.isNotEmpty ? a[0] : ''}${b.isNotEmpty ? b[0] : ''}'.toUpperCase();
}

List<Widget> _insigniasDe(Map<String, dynamic> estado, String rol) => [
  _Insignia(
    texto: _etiquetasRol[rol] ?? rol,
    color: AppColors.navy,
    fondo: AppColors.azulSuave,
  ),
  if ((estado['estado_cuenta'] ?? 'activa') != 'activa')
    const _Insignia(
      texto: 'Por habilitar',
      color: AppColors.info,
      fondo: AppColors.infoFondo,
      icono: Icons.hourglass_empty,
    ),
  if (estado['bloqueada'] == true)
    const _Insignia(
      texto: 'Bloqueada',
      color: AppColors.error,
      fondo: AppColors.errorFondo,
      icono: Icons.lock_outline,
    ),
  if (estado['clave_temporal'] == true)
    const _Insignia(
      texto: 'Clave temporal',
      color: AppColors.alerta,
      fondo: AppColors.alertaFondo,
      icono: Icons.key_outlined,
    ),
];

class _PanelVacio extends StatelessWidget {
  const _PanelVacio();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 44,
              color: AppColors.textoSecundario,
            ),
            SizedBox(height: 12),
            Text(
              'Selecciona a una persona para ver su detalle',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Aquí verás sus datos, el estado de su cuenta y las acciones disponibles.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panel de detalle de la persona seleccionada (pantallas anchas).
class _PanelPersona extends StatelessWidget {
  final Map<String, dynamic> persona;
  final String rol;
  final VoidCallback onFicha;
  final VoidCallback onRestablecer;
  final VoidCallback onCerrar;

  const _PanelPersona({
    super.key,
    required this.persona,
    required this.rol,
    required this.onFicha,
    required this.onRestablecer,
    required this.onCerrar,
  });

  @override
  Widget build(BuildContext context) {
    final p = persona;
    final estado = Map<String, dynamic>.from(p['estado'] ?? const {});
    final nombre = '${p['nombres'] ?? ''} ${p['apellidos'] ?? ''}'.trim();
    String texto(dynamic v) =>
        (v == null || '$v'.trim().isEmpty || v == '—') ? 'Sin dato' : '$v';

    final avisos = <Widget>[
      if (estado['bloqueada'] == true)
        const _AvisoCuenta(
          icono: Icons.lock_outline,
          color: AppColors.error,
          fondo: AppColors.errorFondo,
          texto:
              'La cuenta está bloqueada por intentos fallidos. Restablecer la contraseña la desbloquea.',
        ),
      if (estado['clave_temporal'] == true)
        const _AvisoCuenta(
          icono: Icons.key_outlined,
          color: AppColors.alerta,
          fondo: AppColors.alertaFondo,
          texto:
              'Todavía usa la contraseña temporal; deberá cambiarla al ingresar.',
        ),
      if ((estado['estado_cuenta'] ?? 'activa') != 'activa')
        const _AvisoCuenta(
          icono: Icons.hourglass_empty,
          color: AppColors.info,
          fondo: AppColors.infoFondo,
          texto: 'La cuenta aún no está habilitada.',
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            tooltip: 'Cerrar detalle',
            onPressed: onCerrar,
            icon: const Icon(Icons.close),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.azul,
              borderRadius: AppTheme.formaMarca(22),
            ),
            child: Text(
              _inicialesDe(p),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            nombre,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          texto(p['cargo']),
          style: const TextStyle(color: AppColors.textoEtiqueta),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: _insigniasDe(estado, rol)),
        if (avisos.isNotEmpty) ...[const SizedBox(height: 16), ...avisos],
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 8),
        _Dato('Área', texto(estado['departamento'])),
        _Dato('RUT', texto(p['rut'])),
        _Dato('Correo', texto(p['correo'])),
        _Dato('Ingreso', texto(p['fecha_ingreso'])),
        _Dato('Contrato', texto(p['tipo_contrato'])),
        _Dato('Turno', texto(p['turno'])),
        _Dato(
          'Último ingreso',
          estado['ultimo_acceso'] ?? 'Nunca ha ingresado',
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onFicha,
          icon: const Icon(Icons.badge_outlined),
          label: const Text('Abrir ficha completa'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onFicha,
          icon: const Icon(Icons.manage_accounts_outlined),
          label: const Text('Cambiar rol o equipo'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onRestablecer,
          icon: const Icon(Icons.lock_reset),
          label: const Text('Restablecer contraseña'),
        ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  const _Dato(this.etiqueta, this.valor);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              etiqueta,
              style: const TextStyle(
                color: AppColors.textoSecundario,
                fontSize: 15,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(
                color: AppColors.texto,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoCuenta extends StatelessWidget {
  final IconData icono;
  final Color color;
  final Color fondo;
  final String texto;
  const _AvisoCuenta({
    required this.icono,
    required this.color,
    required this.fondo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: TextStyle(color: color, fontSize: 15)),
          ),
        ],
      ),
    );
  }
}
