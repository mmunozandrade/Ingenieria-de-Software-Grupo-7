import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/screens/Fichausuario.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Un módulo (tarjeta) de un panel.
class ModuloPanel {
  final String titulo;
  final String descripcion;
  final String seccion;
  final IconData icono;
  final WidgetBuilder destino;

  const ModuloPanel({
    required this.titulo,
    required this.descripcion,
    required this.seccion,
    required this.icono,
    required this.destino,
  });
}

/// Estructura común de los paneles de administrador, jefe y trabajador.
///
/// Antes cada rol tenía su propio panel (~400 líneas casi idénticas). Ahora
/// cada rol solo declara sus módulos y este componente se encarga de la barra
/// superior, el menú lateral por secciones, la búsqueda, el saludo, el cierre de
/// sesión y de ser accesible (etiquetas, foco visible, áreas táctiles >= 48 px).
class DashboardShell extends StatefulWidget {
  final String rol; // 'admin' | 'jefe' | 'usuario'
  final String tituloPortal;
  final String etiquetaRol;
  final String nombreCompleto;
  final String cargo;
  final List<ModuloPanel> modulos;

  /// Bloque opcional bajo el saludo (resumen de saldo, pendientes, etc.).
  final Widget? resumen;

  /// Acciones extra de la barra superior (p. ej. alertas del administrador).
  final List<Widget> acciones;

  const DashboardShell({
    super.key,
    required this.rol,
    required this.tituloPortal,
    required this.etiquetaRol,
    required this.nombreCompleto,
    required this.cargo,
    required this.modulos,
    this.resumen,
    this.acciones = const [],
  });

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  static const String _todas = 'Todos los módulos';
  String _seccion = _todas;
  String _busqueda = '';
  final TextEditingController _busquedaCtrl = TextEditingController();

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  List<String> get _secciones {
    final vistas = <String>[];
    for (final m in widget.modulos) {
      if (!vistas.contains(m.seccion)) vistas.add(m.seccion);
    }
    return vistas;
  }

  List<ModuloPanel> get _visibles {
    final q = _busqueda.trim().toLowerCase();
    return widget.modulos.where((m) {
      final enSeccion = _seccion == _todas || m.seccion == _seccion;
      final coincide =
          q.isEmpty ||
          m.titulo.toLowerCase().contains(q) ||
          m.descripcion.toLowerCase().contains(q);
      return enSeccion && coincide;
    }).toList();
  }

  String get _iniciales {
    final partes = widget.nombreCompleto
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    final a = partes.first[0];
    final b = partes.length > 1 ? partes[1][0] : '';
    return (a + b).toUpperCase();
  }

  String get _saludo {
    final h = DateTime.now().hour;
    final base = h < 12
        ? 'Buenos días'
        : (h < 20 ? 'Buenas tardes' : 'Buenas noches');
    final nombre = widget.nombreCompleto.trim().split(RegExp(r'\s+')).first;
    return '$base, $nombre';
  }

  String get _fechaHoy {
    const dias = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    const meses = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final n = DateTime.now();
    return '${dias[n.weekday - 1]} ${n.day} de ${meses[n.month - 1]} de ${n.year}';
  }

  Future<void> _cerrarSesion() async {
    await SessionService.cerrarSesion();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const IniciarSesionPage()),
      (route) => false,
    );
  }

  void _abrir(ModuloPanel m) {
    Navigator.push(context, MaterialPageRoute(builder: m.destino));
  }

  @override
  Widget build(BuildContext context) {
    return SessionGuard(
      child: AuthGuard(
        rolRequerido: widget.rol,
        child: Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: _barraSuperior(),
          body: LayoutBuilder(
            builder: (context, c) {
              final ancho = c.maxWidth >= 1000;
              final contenido = _contenido(ancho);
              if (!ancho) return contenido;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MenuLateral(
                    secciones: _secciones,
                    seleccionada: _seccion,
                    todas: _todas,
                    cantidad: (s) => s == _todas
                        ? widget.modulos.length
                        : widget.modulos.where((m) => m.seccion == s).length,
                    onSeleccion: (s) => setState(() => _seccion = s),
                  ),
                  Expanded(child: contenido),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _barraSuperior() {
    return AppBar(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Image.asset(
              'assets/Logo.png',
              height: 26,
              semanticLabel: 'Clínica Aconcagua',
              errorBuilder: (_, _, _) => const Icon(
                Icons.local_hospital_outlined,
                color: AppColors.navy,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              widget.tituloPortal,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      actions: [
        ...widget.acciones,
        PopupMenuButton<String>(
          tooltip: 'Menú de usuario',
          offset: const Offset(0, 48),
          onSelected: (v) {
            if (v == 'ficha') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FichaUsuario()),
              );
            } else if (v == 'salir') {
              _cerrarSesion();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              enabled: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.nombreCompleto,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.texto,
                    ),
                  ),
                  Text(
                    '${widget.cargo} · ${widget.etiquetaRol}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            if (widget.rol != 'admin')
              const PopupMenuItem<String>(
                value: 'ficha',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.person_outline),
                  title: Text('Mi ficha'),
                ),
              ),
            const PopupMenuItem<String>(
              value: 'salir',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout),
                title: Text('Cerrar sesión'),
              ),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.teal,
                  child: Text(
                    _iniciales,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: Colors.white),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _contenido(bool conMenuLateral) {
    final visibles = _visibles;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        conMenuLateral ? 32 : 16,
        24,
        conMenuLateral ? 32 : 16,
        40,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Saludo(
                saludo: _saludo,
                detalle: '${widget.cargo} · ${widget.etiquetaRol}',
                fecha: _fechaHoy,
              ),
              if (widget.resumen != null) ...[
                const SizedBox(height: 20),
                widget.resumen!,
              ],
              const SizedBox(height: 28),
              if (!conMenuLateral) ...[
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final s in [_todas, ..._secciones])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(s),
                            selected: _seccion == s,
                            selectedColor: AppColors.navy,
                            labelStyle: TextStyle(
                              color: _seccion == s
                                  ? Colors.white
                                  : AppColors.textoEtiqueta,
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) => setState(() => _seccion = s),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _busquedaCtrl,
                onChanged: (v) => setState(() => _busqueda = v),
                decoration: InputDecoration(
                  hintText: 'Buscar un módulo…',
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
              ),
              const SizedBox(height: 20),
              if (visibles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No hay módulos que coincidan con tu búsqueda.',
                      style: TextStyle(color: AppColors.textoSecundario),
                    ),
                  ),
                )
              else
                _grupos(visibles),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grupos(List<ModuloPanel> visibles) {
    final orden = <String>[];
    for (final m in visibles) {
      if (!orden.contains(m.seccion)) orden.add(m.seccion);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in orden) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            child: Semantics(
              header: true,
              child: Text(
                s,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textoEtiqueta,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 340,
              mainAxisExtent: 112,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
            ),
            children: [
              for (final m in visibles.where((x) => x.seccion == s))
                _TarjetaModulo(modulo: m, onTap: () => _abrir(m)),
            ],
          ),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}

class _Saludo extends StatelessWidget {
  final String saludo;
  final String detalle;
  final String fecha;
  const _Saludo({
    required this.saludo,
    required this.detalle,
    required this.fecha,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyClaro],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              saludo,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detalle,
            style: const TextStyle(color: Color(0xFFD6E2F0), fontSize: 14),
          ),
          const SizedBox(height: 2),
          Text(
            fecha,
            style: const TextStyle(color: Color(0xFFB4C6DC), fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _MenuLateral extends StatelessWidget {
  final List<String> secciones;
  final String seleccionada;
  final String todas;
  final int Function(String) cantidad;
  final ValueChanged<String> onSeleccion;

  const _MenuLateral({
    required this.secciones,
    required this.seleccionada,
    required this.todas,
    required this.cantidad,
    required this.onSeleccion,
  });

  @override
  Widget build(BuildContext context) {
    final items = [todas, ...secciones];
    return Container(
      width: 270,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.superficie,
        border: Border(right: BorderSide(color: AppColors.borde)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 22, 14, 22),
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 10, bottom: 10),
            child: Text(
              'SECCIONES',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: AppColors.textoSecundario,
              ),
            ),
          ),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: s == seleccionada
                    ? AppColors.navy.withValues(alpha: 0.08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSeleccion(s),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s,
                              style: TextStyle(
                                fontWeight: s == seleccionada
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: s == seleccionada
                                    ? AppColors.navy
                                    : AppColors.textoEtiqueta,
                              ),
                            ),
                          ),
                          Text(
                            '${cantidad(s)}',
                            style: const TextStyle(
                              color: AppColors.textoSecundario,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaModulo extends StatefulWidget {
  final ModuloPanel modulo;
  final VoidCallback onTap;
  const _TarjetaModulo({required this.modulo, required this.onTap});

  @override
  State<_TarjetaModulo> createState() => _TarjetaModuloState();
}

class _TarjetaModuloState extends State<_TarjetaModulo> {
  bool _sobre = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.modulo;
    return Semantics(
      button: true,
      label: '${m.titulo}. ${m.descripcion}',
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _sobre = true),
        onExit: (_) => setState(() => _sobre = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: AppColors.superficie,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _sobre ? AppColors.teal : AppColors.borde,
              width: _sobre ? 1.6 : 1,
            ),
            boxShadow: _sobre
                ? [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(m.icono, color: AppColors.tealTexto),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.titulo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppColors.texto,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.descripcion,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.textoSecundario,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
