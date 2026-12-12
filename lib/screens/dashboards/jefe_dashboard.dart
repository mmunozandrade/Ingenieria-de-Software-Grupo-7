import 'package:aconcagua/auth/iniciosesion.dart';
import 'package:aconcagua/auth/auth.guard.dart';
import 'package:aconcagua/screens/USUARIO/MisCompensaciones.dart';
import 'package:flutter/material.dart';
import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/screens/Fichausuario.dart';
import 'package:aconcagua/screens/USUARIO/miDesgloseLiquidacion.dart';
import 'package:aconcagua/screens/JEFE/panelResumenJefe.dart';
import 'package:aconcagua/screens/JEFE/vacacionesAreaJefe.dart';
import 'package:aconcagua/screens/USUARIO/descargaLiquidacion.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/vacacionesProgresivas.dart';
import 'package:aconcagua/screens/USUARIO/historialVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/balanceVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/solicitarAnticipo.dart';
import 'package:aconcagua/screens/USUARIO/solicitarHorasExtras.dart';
import 'package:aconcagua/screens/USUARIO/misDocumentos.dart';

// ============================================================
// DASHBOARD JEFE
// ============================================================
class JefeDashboard extends StatelessWidget {
  final String nombreCompleto;
  final String cargo;

  const JefeDashboard({
    super.key,
    required this.nombreCompleto,
    required this.cargo,
  });

  @override
  Widget build(BuildContext context) {
    return SessionGuard(
      child: AuthGuard(
        rolRequerido: 'jefe',
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F7FB),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1D4ED8),
            automaticallyImplyLeading: false,
            title: const Text(
              'Portal Jefe',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FichaUsuario()),
                ),
                icon: const Icon(
                  Icons.person_outline,
                  color: Colors.white,
                  size: 20,
                ),
                label: const Text(
                  'Mi Ficha',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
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
                  ? 900
                  : (esTablet ? 720 : double.infinity);
              final int columnas = esEscritorio ? 3 : (esTablet ? 2 : 1);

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
                            color: const Color(0xFF1D4ED8),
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
                                'Rol: Jefe de Area',
                                style: TextStyle(
                                  color: Color(0xFF93C5FD),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Mis Modulos',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),

                        GridView.count(
                          crossAxisCount: columnas,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 24,
                          mainAxisSpacing: 24,
                          childAspectRatio: esEscritorio || esTablet
                              ? 1.5
                              : 2.6,
                          children: [
                            _buildCard(
                              context,
                              icon: Icons.dashboard_outlined,
                              color: const Color(0xFF1D4ED8),
                              title: 'Panel Resumen del Area',
                              descripcion:
                                  'Ver equipo, solicitudes y contratos por vencer',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PanelResumenJefe(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.calendar_month_outlined,
                              color: const Color(0xFF0D9488),
                              title: 'Vacaciones del Area',
                              descripcion:
                                  'Ver saldos e historial de solicitudes',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const VacacionesAreaJefe(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.calendar_today_outlined,
                              color: Colors.blue,
                              title: 'Solicitud de Vacaciones',
                              descripcion: 'Solicitar y revisar mis vacaciones',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const SolicitudVacaciones(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.download_outlined,
                              color: Colors.red,
                              title: 'Mis Liquidaciones',
                              descripcion:
                                  'Descargar mis liquidaciones de sueldo',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const DescargaLiquidacion(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.trending_up,
                              color: Colors.purple,
                              title: 'Vacaciones Progresivas',
                              descripcion:
                                  'Ver mis dias de vacaciones segun antiguedad',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const VacacionesProgresivas(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.history_outlined,
                              color: Colors.indigo,
                              title: 'Historial de Vacaciones',
                              descripcion:
                                  'Ver todas mis solicitudes de vacaciones',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const HistorialVacaciones(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.account_balance_wallet_outlined,
                              color: Colors.teal,
                              title: 'Balance de Vacaciones',
                              descripcion:
                                  'Ver mis dias acumulados, utilizados y disponibles',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const BalanceVacaciones(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.receipt_long_outlined,
                              color: Colors.purple,
                              title: 'Mis Compensaciones',
                              descripcion:
                                  'Ver historial y comprobantes de compensaciones progresivas',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const MisCompensaciones(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.receipt_long,
                              color: Colors.green,
                              title: 'Mi Desglose de Sueldo',
                              descripcion:
                                  'Ver el detalle de haberes y descuentos de mi liquidación mensual',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const MiDesgloseLiquidacionScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.attach_money_outlined,
                              color: Colors.orange,
                              title: 'Anticipo de Sueldo',
                              descripcion:
                                  'Solicitar un anticipo excepcional de sueldo desde mi perfil',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const SolicitarAnticipoScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.schedule_outlined,
                              color: Colors.deepPurple,
                              title: 'Horas Extras',
                              descripcion:
                                  'Registrar una solicitud de referencia de horas extras trabajadas',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const SolicitarHorasExtrasScreen(),
                                ),
                              ),
                            ),
                            _buildCard(
                              context,
                              icon: Icons.verified_outlined,
                              color: const Color(0xFF009A8D),
                              title: 'Mis Documentos',
                              descripcion:
                                  'Generar certificado de antigüedad y ver mis documentos guardados',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const MisDocumentosScreen(),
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
      MaterialPageRoute(builder: (_) => const IniciarSesionPage()),
      (route) => false,
    );
  }
}
