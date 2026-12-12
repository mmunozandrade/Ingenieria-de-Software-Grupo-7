import 'package:aconcagua/screens/dashboards/modulos_trabajador.dart';
import 'package:aconcagua/widgets/dashboard_shell.dart';
import 'package:aconcagua/widgets/resumen_trabajador.dart';
import 'package:flutter/material.dart';

// Panel del TRABAJADOR. La estructura (barra, menú lateral, búsqueda, saludo,
// cierre de sesión) vive en DashboardShell; aquí solo se declara qué muestra.
class UsuarioDashboard extends StatelessWidget {
  final String nombreCompleto;
  final String cargo;

  const UsuarioDashboard({
    super.key,
    required this.nombreCompleto,
    required this.cargo,
  });

  @override
  Widget build(BuildContext context) {
    return DashboardShell(
      rol: 'usuario',
      tituloPortal: 'Mi Portal',
      etiquetaRol: 'Trabajador',
      nombreCompleto: nombreCompleto,
      cargo: cargo,
      resumen: const ResumenTrabajador(),
      modulos: modulosTrabajador(),
    );
  }
}
