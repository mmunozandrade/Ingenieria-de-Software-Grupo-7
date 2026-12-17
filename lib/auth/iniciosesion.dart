import 'package:aconcagua/config.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'session_service.dart';
import 'registro.dart';
import 'cambiarContrasena.dart';
import 'package:aconcagua/screens/dashboards/admin_dashboard.dart';
import 'package:aconcagua/screens/dashboards/usuario_dashboard.dart';
import 'package:aconcagua/screens/dashboards/jefe_dashboard.dart';

// Compatibilidad: estas clases vivían en este archivo y otras pantallas/pruebas
// las importan desde aquí.
export 'package:aconcagua/auth/session_guard.dart';
export 'package:aconcagua/screens/dashboards/admin_dashboard.dart';
export 'package:aconcagua/screens/dashboards/usuario_dashboard.dart';
export 'package:aconcagua/screens/dashboards/jefe_dashboard.dart';
export 'package:aconcagua/widgets/notificaciones_admin.dart';

const String apiUrl = apiBaseUrl;

// ============================================================
// PANTALLA LOGIN
// ============================================================
class IniciarSesionPage extends StatefulWidget {
  const IniciarSesionPage({super.key});

  @override
  State<IniciarSesionPage> createState() => _IniciarSesionPageState();
}

class _IniciarSesionPageState extends State<IniciarSesionPage> {
  final TextEditingController _correoController = TextEditingController();
  final TextEditingController _contrasenaController = TextEditingController();

  bool _obscureText = true;
  bool _cargando = false;
  String _error = '';
  // Lo informa el backend (/configuracion-publica): si el registro publico
  // esta apagado no se muestra el enlace "Solicitar acceso".
  bool _registroPublico = false;

  @override
  void initState() {
    super.initState();
    _cargarConfiguracionPublica();
  }

  Future<void> _cargarConfiguracionPublica() async {
    try {
      final r = await http.get(Uri.parse('$apiUrl/configuracion-publica'));
      final d = jsonDecode(r.body);
      if (mounted && d is Map) {
        setState(() => _registroPublico = d['registro_publico'] == true);
      }
    } catch (_) {
      // Sin conexion: el login funciona igual, solo se oculta el enlace.
    }
  }

  void _mostrarAyudaClave() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Olvidaste tu contraseña?'),
        content: const Text(
          'Por seguridad, la contraseña se restablece a través del '
          'administrador de Recursos Humanos. Comunícate con él y te entregará '
          'una contraseña temporal; al ingresar deberás elegir una nueva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  bool _cuentaNoVerificada = false;
  // Activacion manual: codigo de 6 digitos de una solicitud aun pendiente
  String _codigoPendiente = '';
  bool _reenviando = false;
  String _mensajeReenvio = '';
  bool _exitoReenvio = false;

  Future<void> _reenviarVerificacion() async {
    final correo = _correoController.text.trim();
    setState(() {
      _reenviando = true;
      _mensajeReenvio = '';
    });
    try {
      final response = await http.post(
        Uri.parse('$apiUrl/reenviar-verificacion'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'correo': correo}),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exitoReenvio = data['success'] == true;
        _mensajeReenvio = data['mensaje'] ?? 'No se pudo reenviar el correo.';
      });
    } catch (e) {
      setState(() {
        _exitoReenvio = false;
        _mensajeReenvio = 'No se pudo conectar al servidor.';
      });
    } finally {
      setState(() => _reenviando = false);
    }
  }

  // Abre el panel segun el rol (admin / usuario / jefe).
  void _abrirDashboard(
    String rol,
    String nombreCompleto,
    String cargo, {
    bool limpiarHistorial = false,
  }) {
    final Widget destino;
    if (rol == 'admin') {
      destino = AdminDashboard(nombreCompleto: nombreCompleto, cargo: cargo);
    } else if (rol == 'usuario') {
      destino = UsuarioDashboard(nombreCompleto: nombreCompleto, cargo: cargo);
    } else if (rol == 'jefe') {
      destino = JefeDashboard(nombreCompleto: nombreCompleto, cargo: cargo);
    } else {
      return;
    }
    final ruta = MaterialPageRoute(builder: (_) => destino);
    if (limpiarHistorial) {
      Navigator.pushAndRemoveUntil(context, ruta, (route) => false);
    } else {
      Navigator.pushReplacement(context, ruta);
    }
  }

  Future<void> _iniciarSesion() async {
    final correo = _correoController.text.trim();
    final contrasena = _contrasenaController.text.trim();

    if (correo.isEmpty || contrasena.isEmpty) {
      setState(() => _error = 'Por favor completa todos los campos.');
      return;
    }
    if (!correo.contains('@')) {
      setState(() => _error = 'Ingresa un correo válido.');
      return;
    }

    setState(() {
      _cargando = true;
      _error = '';
      _cuentaNoVerificada = false;
      _codigoPendiente = '';
      _mensajeReenvio = '';
    });

    try {
      final response = await http
          .post(
            Uri.parse('$apiUrl/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'correo': correo, 'contrasena': contrasena}),
          )
          // Sin esto, un servidor que no responde dejaba el spinner infinito.
          .timeout(const Duration(seconds: 20));

      final dynamic data;
      try {
        data = jsonDecode(response.body);
      } on FormatException {
        // El servidor respondió (p. ej. un 500 con HTML), no es falta de conexión.
        if (!mounted) return;
        setState(
          () => _error =
              'El servidor tuvo un problema (código ${response.statusCode}). '
              'Intenta nuevamente en unos minutos.',
        );
        return;
      }

      if (data['success'] == true) {
        final rol = data['rol'];
        // Rol desconocido: no se guarda sesión ni se deja al usuario sin respuesta.
        if (rol != 'admin' && rol != 'usuario' && rol != 'jefe') {
          if (!mounted) return;
          setState(
            () => _error =
                'Tu cuenta no tiene un rol válido asignado. Contacta al administrador.',
          );
          return;
        }
        final nombreCompleto = data['nombre_completo'] ?? '';
        final cargo = data['cargo'] ?? '';
        final token = data['access_token'] ?? '';
        final personaId = data['persona_id'] ?? 0;

        // Cuenta con contrasena inicial: primero debe cambiarla. La sesion
        // se guarda solo despues de cambiarla (si cierra la pagina, no entra).
        if (data['debe_cambiar_contrasena'] == true) {
          if (!mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CambiarContrasenaPage(
                correo: correo,
                token: token,
                onCambiada: () async {
                  await SessionService.guardarSesion(
                    token: token,
                    rol: rol,
                    nombreCompleto: nombreCompleto,
                    cargo: cargo,
                    personaId: personaId,
                  );
                  if (!mounted) return;
                  _abrirDashboard(
                    rol,
                    nombreCompleto,
                    cargo,
                    limpiarHistorial: true,
                  );
                },
              ),
            ),
          );
          return;
        }

        await SessionService.guardarSesion(
          token: token,
          rol: rol,
          nombreCompleto: nombreCompleto,
          cargo: cargo,
          personaId: personaId,
        );

        if (!mounted) return;

        _abrirDashboard(rol, nombreCompleto, cargo);
      } else {
        setState(() {
          _error = data['mensaje'] ?? 'Credenciales incorrectas.';
          _cuentaNoVerificada = data['cuenta_no_verificada'] == true;
          _codigoPendiente = data['cuenta_pendiente'] == true
              ? (data['codigo_vinculacion'] ?? '').toString()
              : '';
        });
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _error =
              'El servidor tardó demasiado en responder. Intenta nuevamente.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              _error = 'No se pudo conectar al servidor. Verifica tu conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  void dispose() {
    _correoController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bool esAncho = constraints.maxWidth >= 920;
          final panelFormulario = _PanelFormularioLogin(
            correoController: _correoController,
            contrasenaController: _contrasenaController,
            obscureText: _obscureText,
            cargando: _cargando,
            error: _error,
            cuentaNoVerificada: _cuentaNoVerificada,
            codigoPendiente: _codigoPendiente,
            reenviando: _reenviando,
            mensajeReenvio: _mensajeReenvio,
            exitoReenvio: _exitoReenvio,
            onReenviarVerificacion: _reenviarVerificacion,
            onToggleObscure: () => setState(() => _obscureText = !_obscureText),
            onIngresar: _iniciarSesion,
            registroPublico: _registroPublico,
            onOlvideClave: _mostrarAyudaClave,
            onIrARegistro: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegistroPage()),
            ),
          );

          if (esAncho) {
            return Row(
              children: [
                Expanded(flex: 5, child: _PanelMarcaLogin()),
                Expanded(
                  flex: 4,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 40,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: panelFormulario,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                _PanelMarcaLogin(compacto: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
                  child: panelFormulario,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// Panel izquierdo (o superior en movil): marca institucional
// ══════════════════════════════════════════════════════════════
class _PanelMarcaLogin extends StatelessWidget {
  final bool compacto;
  const _PanelMarcaLogin({this.compacto = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: compacto ? 170 : double.infinity,
      color: AppColors.navy,
      child: Stack(
        children: [
          // Isotipo de la clínica como marca de agua.
          Positioned(
            right: compacto ? -50 : -110,
            bottom: compacto ? -80 : -140,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 0.13,
                child: Image.asset(
                  'assets/marca/isotipo_aconcagua.png',
                  width: compacto ? 260 : 560,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compacto ? 28 : 64,
              vertical: compacto ? 28 : 56,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compacto) const Spacer() else const Spacer(flex: 3),
                Text(
                  'Portal de Recursos Humanos',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compacto ? 28 : 46,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 14),
                if (!compacto)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Text(
                      'Tus vacaciones, liquidaciones, documentos y solicitudes '
                      'en un solo lugar, para todo el equipo del centro clínico.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 18,
                        height: 1.5,
                      ),
                    ),
                  ),
                if (!compacto) ...[
                  const Spacer(flex: 4),
                  const Wrap(
                    spacing: 26,
                    runSpacing: 10,
                    children: [
                      _MarcaPunto(texto: 'Seguridad'),
                      _MarcaPunto(texto: 'Confianza'),
                      _MarcaPunto(texto: 'Compromiso'),
                    ],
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

class _MarcaPunto extends StatelessWidget {
  final String texto;
  const _MarcaPunto({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppColors.aqua,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          texto,
          style: const TextStyle(
            color: Color(0xFFDCE8F3),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════
// Panel derecho (o inferior en movil): formulario de acceso
// ══════════════════════════════════════════════════════════════
class _PanelFormularioLogin extends StatelessWidget {
  final TextEditingController correoController;
  final TextEditingController contrasenaController;
  final bool obscureText;
  final bool cargando;
  final String error;
  final bool cuentaNoVerificada;
  final String codigoPendiente;
  final bool reenviando;
  final String mensajeReenvio;
  final bool exitoReenvio;
  final VoidCallback onReenviarVerificacion;
  final VoidCallback onToggleObscure;
  final VoidCallback onIngresar;
  final VoidCallback onIrARegistro;
  final VoidCallback onOlvideClave;
  final bool registroPublico;

  const _PanelFormularioLogin({
    required this.correoController,
    required this.contrasenaController,
    required this.obscureText,
    required this.cargando,
    required this.error,
    required this.cuentaNoVerificada,
    this.codigoPendiente = '',
    required this.reenviando,
    required this.mensajeReenvio,
    required this.exitoReenvio,
    required this.onReenviarVerificacion,
    required this.onToggleObscure,
    required this.onIngresar,
    required this.onIrARegistro,
    required this.onOlvideClave,
    this.registroPublico = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Image.asset(
          'assets/marca/logo_aconcagua.png',
          height: 64,
          semanticLabel: 'Centro Clínico Aconcagua',
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 28),
        const Text(
          'Te damos la bienvenida',
          style: TextStyle(
            color: AppColors.tealTexto,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Iniciar sesión',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ingresa con tu correo institucional para continuar.',
          style: TextStyle(fontSize: 16, color: AppColors.textoSecundario),
        ),
        const SizedBox(height: 36),

        const Text(
          'Correo institucional',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textoEtiqueta,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: correoController,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            hintText: 'usuario@accaconcagua.cl',
            filled: true,
            fillColor: AppColors.campo,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.azul, width: 1.6),
            ),
            prefixIcon: const Icon(
              Icons.mail_outline,
              color: AppColors.placeholder,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 20),

        const Text(
          'Contraseña',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textoEtiqueta,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: contrasenaController,
          obscureText: obscureText,
          decoration: InputDecoration(
            hintText: 'Ingresa tu contraseña',
            filled: true,
            fillColor: AppColors.campo,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.azul, width: 1.6),
            ),
            prefixIcon: const Icon(
              Icons.lock_outline,
              color: AppColors.placeholder,
              size: 20,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscureText
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.placeholder,
                size: 20,
              ),
              tooltip: obscureText
                  ? 'Mostrar contraseña'
                  : 'Ocultar contraseña',
              onPressed: onToggleObscure,
            ),
          ),
        ),

        if (error.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.errorFondo,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.errorBorde),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.error,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    error,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (codigoPendiente.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.fondo,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borde),
              ),
              child: Column(
                children: [
                  const Text(
                    'Tu código de solicitud (infórmalo al administrador)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    codigoPendiente,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 6,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (cuentaNoVerificada) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: reenviando ? null : onReenviarVerificacion,
                icon: reenviando
                    ? const SizedBox(
                        height: 14,
                        width: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.mail_outline, size: 16),
                label: Text(
                  reenviando
                      ? 'Enviando...'
                      : 'Reenviar correo de verificación',
                  style: const TextStyle(fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  side: const BorderSide(color: AppColors.borde),
                ),
              ),
            ),
          ],
          if (mensajeReenvio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              mensajeReenvio,
              style: TextStyle(
                fontSize: 12,
                color: exitoReenvio ? AppColors.exito : AppColors.error,
              ),
            ),
          ],
        ],

        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: cargando ? null : onIngresar,

            child: cargando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.4,
                    ),
                  )
                : const Text(
                    'Ingresar',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
          ),
        ),
        if (modoDemo) ...[
          const SizedBox(height: 20),
          _CuentasDemo(
            habilitado: !cargando,
            onElegir: (correo) {
              correoController.text = correo;
              contrasenaController.text = claveDemo;
              onIngresar();
            },
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: onOlvideClave,
            child: const Text('¿Olvidaste tu contraseña?'),
          ),
        ),
        if (registroPublico) ...[
          const Divider(height: 28),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '¿Aún no tienes cuenta? ',
                style: TextStyle(
                  color: AppColors.textoSecundario,
                  fontSize: 13.5,
                ),
              ),
              TextButton(
                onPressed: onIrARegistro,
                child: const Text('Solicitar acceso'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Accesos rápidos de la versión de demostración (solo con DEMO_CLAVE).
class _CuentasDemo extends StatelessWidget {
  final bool habilitado;
  final ValueChanged<String> onElegir;

  const _CuentasDemo({required this.habilitado, required this.onElegir});

  static const _cuentas = [
    ('Administración RR. HH.', 'demo.admin@accaconcagua.cl', Icons.admin_panel_settings_outlined),
    ('Jefatura', 'demo.jefe@accaconcagua.cl', Icons.groups_outlined),
    ('Trabajador', 'demo.trabajador@accaconcagua.cl', Icons.person_outline),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.azulSuave,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Versión de demostración',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Todas las personas son ficticias. Elige un perfil para entrar:',
            style: TextStyle(fontSize: 13.5, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (titulo, correo, icono) in _cuentas)
                OutlinedButton.icon(
                  onPressed: habilitado ? () => onElegir(correo) : null,
                  icon: Icon(icono, size: 18),
                  label: Text(titulo),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.azul,
                    backgroundColor: AppColors.superficie,
                    side: const BorderSide(color: AppColors.borde),
                    minimumSize: const Size(0, 44),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
