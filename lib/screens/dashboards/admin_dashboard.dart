import 'package:aconcagua/screens/ADMIN/CompensacionesAdmin.dart';
import 'package:aconcagua/screens/ADMIN/aprobarAnticipos.dart';
import 'package:aconcagua/screens/ADMIN/aprobarHorasExtras.dart';
import 'package:aconcagua/screens/ADMIN/aprobarSolicitudesV.dart';
import 'package:aconcagua/screens/ADMIN/auditoriaPlataforma.dart';
import 'package:aconcagua/screens/ADMIN/conceptosYBonos.dart';
import 'package:aconcagua/screens/ADMIN/cuentasPendientes.dart';
import 'package:aconcagua/screens/ADMIN/gestionPersonal.dart';
import 'package:aconcagua/screens/ADMIN/liquidaciones.dart';
import 'package:aconcagua/screens/ADMIN/parametrosSistema.dart';
import 'package:aconcagua/screens/ADMIN/personas.dart';
import 'package:aconcagua/widgets/dashboard_shell.dart';
import 'package:aconcagua/widgets/notificaciones_admin.dart';
import 'package:aconcagua/widgets/resumen_admin.dart';
import 'package:flutter/material.dart';

// Panel del ADMINISTRADOR (RRHH). Muestra primero lo que espera su decisión y
// da acceso directo a las aprobaciones, que antes solo se alcanzaban entrando
// a "Gestión de Personal".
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
    return DashboardShell(
      rol: 'admin',
      tituloPortal: 'Panel de Administración',
      etiquetaRol: 'Administrador',
      nombreCompleto: nombreCompleto,
      cargo: cargo,
      resumen: const ResumenAdmin(),
      acciones: const [
        NotificacionesContratos(),
        NotificacionesVacacionesProgresivas(),
        NotificacionesArticulo70(),
      ],
      modulos: [
        ModuloPanel(
          seccion: 'Personas',
          titulo: 'Personas',
          descripcion:
              'Todo el personal, el estado de sus cuentas, roles y contraseñas',
          icono: Icons.people_alt_outlined,
          destino: (_) => const PersonasScreen(),
        ),
        ModuloPanel(
          seccion: 'Aprobaciones',
          titulo: 'Solicitudes de vacaciones',
          descripcion: 'Aprobar o rechazar solicitudes del personal',
          icono: Icons.beach_access_outlined,
          destino: (_) => const AprobarSolicitudesV(),
        ),
        ModuloPanel(
          seccion: 'Aprobaciones',
          titulo: 'Cuentas pendientes',
          descripcion: 'Habilitar cuentas y crear trabajadores nuevos',
          icono: Icons.person_add_alt_1_outlined,
          destino: (_) => const CuentasPendientes(),
        ),
        ModuloPanel(
          seccion: 'Aprobaciones',
          titulo: 'Anticipos de sueldo',
          descripcion: 'Revisar y decidir anticipos solicitados',
          icono: Icons.attach_money,
          destino: (_) => const AprobarAnticiposScreen(),
        ),
        ModuloPanel(
          seccion: 'Aprobaciones',
          titulo: 'Horas extras',
          descripcion: 'Revisar las solicitudes de horas extras',
          icono: Icons.schedule,
          destino: (_) => const AprobarHorasExtrasScreen(),
        ),
        ModuloPanel(
          seccion: 'Aprobaciones',
          titulo: 'Compensaciones progresivas',
          descripcion: 'Aprobar la compensación de días progresivos',
          icono: Icons.receipt_long_outlined,
          destino: (_) => const CompensacionesAdmin(),
        ),
        ModuloPanel(
          seccion: 'Remuneraciones',
          titulo: 'Liquidaciones',
          descripcion:
              'Calcula liquidaciones (planilla u honorarios) y descarga los informes',
          icono: Icons.payments_outlined,
          destino: (_) => const LiquidacionesScreen(),
        ),
        ModuloPanel(
          seccion: 'Remuneraciones',
          titulo: 'Conceptos y bonos especiales',
          descripcion:
              'Parametrización de conceptos, bonos condicionales y bono excepcional',
          icono: Icons.star_outline,
          destino: (_) => const ConceptosYBonosScreen(),
        ),
        ModuloPanel(
          seccion: 'Personas',
          titulo: 'Gestión de personal',
          descripcion: 'Fichas, búsqueda de empleados, asistencia y finiquitos',
          icono: Icons.groups_outlined,
          destino: (_) => const GestionPersonalScreen(),
        ),
        ModuloPanel(
          seccion: 'Configuración',
          titulo: 'Parámetros del sistema',
          descripcion:
              'UTM, UF, topes, tasas de AFP y salud, aportes e Impuesto Único',
          icono: Icons.settings_outlined,
          destino: (_) => const ParametrosSistemaScreen(),
        ),
        ModuloPanel(
          seccion: 'Configuración',
          titulo: 'Auditoría de la plataforma',
          descripcion:
              'Quién cambió qué dato y cuándo, e inicios de sesión. Solo lectura',
          icono: Icons.manage_search_outlined,
          destino: (_) => const AuditoriaPlataformaScreen(),
        ),
      ],
    );
  }
}
