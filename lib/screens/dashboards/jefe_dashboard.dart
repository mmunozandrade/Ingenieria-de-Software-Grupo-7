import 'package:aconcagua/screens/JEFE/panelResumenJefe.dart';
import 'package:aconcagua/screens/JEFE/vacacionesAreaJefe.dart';
import 'package:aconcagua/screens/dashboards/modulos_trabajador.dart';
import 'package:aconcagua/widgets/dashboard_shell.dart';
import 'package:aconcagua/widgets/resumen_trabajador.dart';
import 'package:flutter/material.dart';

// Panel del JEFE DE ÁREA: sus herramientas de equipo + sus propios módulos de
// trabajador (comparte la lista con el panel del trabajador).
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
    return DashboardShell(
      rol: 'jefe',
      tituloPortal: 'Portal de Jefatura',
      etiquetaRol: 'Jefe de área',
      nombreCompleto: nombreCompleto,
      cargo: cargo,
      resumen: const ResumenTrabajador(),
      modulos: [
        ModuloPanel(
          seccion: 'Mi área',
          titulo: 'Panel resumen del área',
          descripcion: 'Equipo, solicitudes y contratos por vencer',
          icono: Icons.dashboard_outlined,
          destino: (_) => const PanelResumenJefe(),
        ),
        ModuloPanel(
          seccion: 'Mi área',
          titulo: 'Vacaciones del área',
          descripcion: 'Saldos e historial de solicitudes del equipo',
          icono: Icons.calendar_month_outlined,
          destino: (_) => const VacacionesAreaJefe(),
        ),
        ...modulosTrabajador(),
      ],
    );
  }
}
