import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/screens/Fichausuario.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/theme/app_theme.dart';
import 'package:aconcagua/theme/preferencias.dart';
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
    final ancho = MediaQuery.sizeOf(context).width;
    return AppBar(
      backgroundColor: AppColors.superficie,
      foregroundColor: AppColors.navy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 72,
      shape: const Border(bottom: BorderSide(color: AppColors.borde)),
      automaticallyImplyLeading: false,
      titleSpacing: 20,
      title: Row(
        children: [
          Image.asset(
            'assets/marca/logo_aconcagua.png',
            height: ancho < 600 ? 30 : 38,
            semanticLabel: 'Centro Clínico Aconcagua',
            errorBuilder: (_, _, _) => const Icon(
              Icons.local_hospital_outlined,
              color: AppColors.azul,
              size: 26,
            ),
          ),
          if (ancho >= 600) ...[
            Container(
              width: 1,
              height: 30,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              color: AppColors.borde,
            ),
            Flexible(
              child: Text(
                widget.tituloPortal,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        ...widget.acciones,
        const SizedBox(width: 4),
        PopupMenuButton<String>(
          tooltip: 'Menú de usuario',
          offset: const Offset(0, 60),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: (v) {
            if (v == 'ficha') {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FichaUsuario()),
              );
            } else if (v == 'texto') {
              PreferenciasLectura.cambiar(
                !PreferenciasLectura.textoGrande.value,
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
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.texto,
                    ),
                  ),
                  Text(
                    '${widget.cargo}, ${widget.etiquetaRol.toLowerCase()}',
                    style: const TextStyle(
                      fontSize: 14,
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
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.badge_outlined, color: AppColors.navy),
                  title: Text('Mi ficha'),
                ),
              ),
            PopupMenuItem<String>(
              value: 'texto',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.format_size, color: AppColors.navy),
                title: const Text('Texto grande'),
                trailing: ExcludeSemantics(
                  child: IgnorePointer(
                    child: Switch(
                      value: PreferenciasLectura.textoGrande.value,
                      onChanged: (_) {},
                    ),
                  ),
                ),
              ),
            ),
            const PopupMenuItem<String>(
              value: 'salir',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout, color: AppColors.error),
                title: Text(
                  'Cerrar sesión',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.azul,
                      borderRadius: AppTheme.formaMarca(14),
                    ),
                    child: Text(
                      _iniciales,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (ancho >= 900) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        widget.nombreCompleto,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                  const Icon(Icons.keyboard_arrow_down, color: AppColors.navy),
                ],
              ),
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
                detalle: '${widget.cargo}, ${widget.etiquetaRol.toLowerCase()}',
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
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ),
          ),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              // Con "Texto grande" las tarjetas son más anchas (menos columnas).
              maxCrossAxisExtent:
                  420 * MediaQuery.textScalerOf(context).scale(16) / 16,
              // Alto según el tamaño de texto elegido ("Texto grande").
              mainAxisExtent:
                  46 + 86 * MediaQuery.textScalerOf(context).scale(16) / 16,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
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

/// Saludo: el único bloque de color fuerte del panel, con el isotipo de la
/// clínica como marca de agua.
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
    return ClipRRect(
      borderRadius: AppTheme.formaMarca(24),
      child: Container(
        width: double.infinity,
        color: AppColors.navy,
        child: Stack(
          children: [
            Positioned(
              right: -36,
              bottom: -60,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 0.16,
                  child: Image.asset(
                    'assets/marca/isotipo_aconcagua.png',
                    width: 220,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 26, 28, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fecha,
                    style: const TextStyle(
                      color: Color(0xFF9FD8F2),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: Text(
                      saludo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detalle,
                    style: const TextStyle(
                      color: Color(0xFFDCE8F3),
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
      width: 280,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.superficie,
        border: Border(right: BorderSide(color: AppColors.borde)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 26),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 12),
            child: Semantics(
              header: true,
              child: const Text(
                'Secciones',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textoSecundario,
                ),
              ),
            ),
          ),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _ItemMenu(
                texto: s,
                cantidad: cantidad(s),
                activo: s == seleccionada,
                onTap: () => onSeleccion(s),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemMenu extends StatelessWidget {
  final String texto;
  final int cantidad;
  final bool activo;
  final VoidCallback onTap;

  const _ItemMenu({
    required this.texto,
    required this.cantidad,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: activo,
      child: Material(
        color: activo ? AppColors.azulSuave : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: AppColors.fondo,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: _duracion(context),
                  width: 4,
                  height: 24,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: activo ? AppColors.azul : Colors.transparent,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: activo ? FontWeight.w800 : FontWeight.w600,
                      color: activo ? AppColors.navy : AppColors.textoEtiqueta,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: activo ? AppColors.azul : AppColors.fondo,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$cantidad',
                    style: TextStyle(
                      color: activo ? Colors.white : AppColors.textoSecundario,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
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

/// Tarjeta de un módulo. Al pasar el mouse se eleva y se marca en azul; con
/// teclado muestra un borde aqua grueso para que el foco nunca se pierda.
class _TarjetaModulo extends StatefulWidget {
  final ModuloPanel modulo;
  final VoidCallback onTap;
  const _TarjetaModulo({required this.modulo, required this.onTap});

  @override
  State<_TarjetaModulo> createState() => _TarjetaModuloState();
}

class _TarjetaModuloState extends State<_TarjetaModulo> {
  bool _sobre = false;
  bool _foco = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.modulo;
    final activo = _sobre || _foco;
    return Semantics(
      button: true,
      label: '${m.titulo}. ${m.descripcion}',
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _sobre = true),
        onExit: (_) => setState(() => _sobre = false),
        child: AnimatedContainer(
          duration: _duracion(context),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, _sobre ? -2 : 0, 0),
          decoration: BoxDecoration(
            color: AppColors.superficie,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _foco
                  ? AppColors.aqua
                  : (_sobre ? AppColors.azul : AppColors.borde),
              width: _foco ? 3 : (_sobre ? 1.5 : 1),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: _sobre ? 0.10 : 0.04),
                blurRadius: _sobre ? 22 : 8,
                offset: Offset(0, _sobre ? 10 : 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: widget.onTap,
              onFocusChange: (f) => setState(() => _foco = f),
              focusColor: Colors.transparent,
              hoverColor: Colors.transparent,
              splashColor: AppColors.azul.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: _duracion(context),
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: activo ? AppColors.azul : AppColors.azulSuave,
                        borderRadius: AppTheme.formaMarca(16),
                      ),
                      child: Icon(
                        m.icono,
                        size: 26,
                        color: activo ? Colors.white : AppColors.azul,
                      ),
                    ),
                    const SizedBox(width: 16),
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
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.descripcion,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedSlide(
                      duration: _duracion(context),
                      offset: Offset(activo ? 0.15 : 0, 0),
                      child: Icon(
                        Icons.chevron_right,
                        color: activo
                            ? AppColors.azul
                            : AppColors.textoSecundario,
                      ),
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

/// Duración de las animaciones del panel: 220 ms, o ninguna si la persona
/// pidió reducir el movimiento en su sistema.
Duration _duracion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 220);
