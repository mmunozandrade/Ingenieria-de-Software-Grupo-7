import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/auth.guard.dart';
import 'package:flutter/material.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/screens/ADMIN/parametrosSistema.dart';
import 'package:aconcagua/screens/ADMIN/liquidaciones.dart';
import 'package:aconcagua/screens/ADMIN/gestionPersonal.dart';
import 'package:aconcagua/screens/ADMIN/conceptosYBonos.dart';

// ============================================================
// DASHBOARD ADMIN
// ============================================================
class AdminDashboard extends StatelessWidget {
  final String nombreCompleto;
  final String cargo;

  const AdminDashboard({
    super.key,
    required this.nombreCompleto,
    required this.cargo,
  });

  @override
  Widget build(BuildContext context) {
    return SessionGuard(
      //////junta los tres paneles de admin - jefe - usuario
      child: AuthGuard(
        rolRequerido: 'admin',
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F7FB),
          appBar: AppBar(
            backgroundColor: const Color(0xFF001E42),
            automaticallyImplyLeading: false,
            title: const Text(
              'Panel Administrador',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              const NotificacionesContratos(),
              const NotificacionesVacacionesProgresivas(),
              const NotificacionesArticulo70(),
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.white),
                tooltip: 'Cerrar sesión',
                onPressed: () => _cerrarSesion(context),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final ancho = constraints.maxWidth;
              final bool esEscritorio = ancho >= 1280;
              final bool esTablet = ancho >= 768 && ancho < 1280;
              final double paddingHorizontal = esEscritorio
                  ? 40
                  : (esTablet ? 28 : 16);
              final double maxWidthContenido = esEscritorio
                  ? 560
                  : (esTablet ? 480 : double.infinity);

              return SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: paddingHorizontal,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidthContenido),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF001E42),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bienvenido/a, $nombreCompleto',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                cargo,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Rol: Administrador',
                                style: TextStyle(
                                  color: Color(0xFF00897B),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Módulos de Administración',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),

                        GridView.count(
                          crossAxisCount: esEscritorio ? 2 : (esTablet ? 2 : 1),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 32,
                          mainAxisSpacing: 32,
                          childAspectRatio: esEscritorio || esTablet
                              ? 2.2
                              : 2.6,
                          children: [
                            _buildCard(
                              context,
                              icon: Icons.payments_outlined,
                              color: const Color(0xFF7C3AED),
                              title: 'Liquidaciones',
                              descripcion:
                                  'Calcula liquidaciones (planilla u honorarios) y descarga los informes de remuneraciones, todo en un solo lugar',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LiquidacionesScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.settings_outlined,
                              color: const Color(0xFFD97706),
                              title: 'Parámetros del Sistema',
                              descripcion:
                                  'UTM, UF y topes, tasas de AFP y Salud, aportes del empleador, y tabla del Impuesto Único — revisa todo antes de empezar a liquidar',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ParametrosSistemaScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.groups_outlined,
                              color: const Color(0xFF0D9488),
                              title: 'Gestión de Personal',
                              descripcion:
                                  'Ficha personal, búsqueda de empleados, cuentas pendientes, solicitudes de vacaciones y compensaciones progresivas',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const GestionPersonalScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.star_outline,
                              color: const Color(0xFF7C3AED),
                              title: 'Conceptos y Bonos Especiales',
                              descripcion:
                                  'Parametrización de conceptos, bonos condicionales y bono excepcional',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ConceptosYBonosScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String descripcion,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  descripcion,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Ingresar',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward, size: 15, color: color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _cerrarSesion(BuildContext context) {
    SessionService.cerrarSesion();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const IniciarSesionPage(),
      ), //Se muestra el formulario de inicio de sesión paso 13
      (route) => false,
    );
  }
}
