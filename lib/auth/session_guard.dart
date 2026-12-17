import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:aconcagua/auth/session_service.dart';

// ============================================================
// SESSION GUARD — Cierre automático por inactividad/////////////////////////////////////
// ============================================================
class SessionGuard extends StatefulWidget {
  final Widget child;
  const SessionGuard({super.key, required this.child});

  @override
  State<SessionGuard> createState() => _SessionGuardState();
}

class _SessionGuardState extends State<SessionGuard> {
  // 15 minutos de inactividad → advertencia
  // 2 minutos más → cierre automático
  static const int _minutosInactividad = 15;
  static const int _minutosAdvertencia = 3;

  Timer? _timerInactividad;
  Timer? _timerAdvertencia;
  Timer? _timerContador;
  bool _mostrandoAdvertencia = false;
  int _segundosRestantes = 120;

  @override
  void initState() {
    super.initState();
    _resetTimer();
  }

  @override
  void dispose() {
    _timerInactividad?.cancel();
    _timerAdvertencia?.cancel();
    _timerContador?.cancel();
    super.dispose();
  }

  void _resetTimer() {
    //////////Cancela los temporizadores y arranca uno nuevo de 15 minutos
    _timerInactividad?.cancel();
    _timerAdvertencia?.cancel();
    _timerContador?.cancel();

    if (_mostrandoAdvertencia && mounted) {
      _mostrandoAdvertencia = false;
      Navigator.of(context, rootNavigator: true).popUntil((route) {
        return route.settings.name != 'session_warning';
      });
    }

    _timerInactividad = Timer(
      /////////////Mostrar advertencia paso 3
      Duration(minutes: _minutosInactividad),
      _mostrarAdvertencia,
    );
  }

  void _mostrarAdvertencia() {
    // inicio del paso 4
    if (!mounted || _mostrandoAdvertencia) return;
    _mostrandoAdvertencia = true;
    _segundosRestantes = _minutosAdvertencia * 60;

    ///Si no se interactúa, un temporizador descuenta 1 segundo cada vez paso 5 y 6
    _timerContador = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _segundosRestantes--);
      if (_segundosRestantes <= 0) {
        t.cancel();
        _cerrarSesionAutomatico();
      }
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      routeSettings: const RouteSettings(name: 'session_warning'),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          _timerContador?.cancel();
          _timerContador = Timer.periodic(const Duration(seconds: 1), (t) {
            if (!mounted) {
              t.cancel();
              return;
            } //Al llegar a 00:00 se cierra el aviso y se llama a _cerrarSesionAutomatico() paso 7 y 8
            if (_segundosRestantes <= 0) {
              t.cancel();
              Navigator.of(ctx).pop();
              _cerrarSesionAutomatico();
              return;
            }
            setDialogState(() => _segundosRestantes--);
          });

          final int minutos = _segundosRestantes ~/ 60;
          final int segundos = _segundosRestantes % 60;
          final String tiempo =
              '${minutos.toString().padLeft(2, '0')}:${segundos.toString().padLeft(2, '0')}';

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                const Icon(
                  Icons.access_time_outlined,
                  color: AppColors.alerta,
                  size: 24,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Sesión por expirar',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Su sesión se cerrará en los próximos 2 minutos',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textoEtiqueta,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _segundosRestantes <= 30
                        ? const Color(0xFFFEE2E2)
                        : AppColors.alertaFondo,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _segundosRestantes <= 30
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Text(
                    tiempo,
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      color: _segundosRestantes <= 30
                          ? Colors.red
                          : AppColors.alerta,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _timerContador?.cancel();
                  Navigator.of(ctx).pop();
                  _cerrarSesionManual(ctx);
                },
                child: const Text(
                  'Cerrar Sesión',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  _timerContador?.cancel();
                  Navigator.of(ctx).pop();
                  setState(() {
                    _mostrandoAdvertencia = false;
                  });
                  _resetTimer();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Extender Sesión',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _cerrarSesionAutomatico() async {
    if (!mounted) return;
    await SessionService.cerrarSesion();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      // Redirige al inicio de sesión y borra las pantallas anteriores del historial paso 12
      context,
      MaterialPageRoute(builder: (_) => const IniciarSesionPage()),
      (route) => false,
    );
  }

  Future<void> _cerrarSesionManual(BuildContext ctx) async {
    await SessionService.cerrarSesion(); // elimina el token y los datos guardados en el navegador paso 9 a 11
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const IniciarSesionPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    /////Cada clic, movimiento del puntero o scroll reinicia el temporizador paso 1
    return Listener(
      onPointerDown: (_) => _resetTimer(),
      onPointerMove: (_) => _resetTimer(),
      onPointerSignal: (_) => _resetTimer(),
      child: widget.child,
    );
  }
}
