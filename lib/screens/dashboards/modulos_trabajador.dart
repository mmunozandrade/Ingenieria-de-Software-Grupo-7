import 'package:aconcagua/screens/USUARIO/MisCompensaciones.dart';
import 'package:aconcagua/screens/USUARIO/balanceVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/descargaLiquidacion.dart';
import 'package:aconcagua/screens/USUARIO/historialVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/miDesgloseLiquidacion.dart';
import 'package:aconcagua/screens/USUARIO/misDocumentos.dart';
import 'package:aconcagua/screens/USUARIO/solicitarAnticipo.dart';
import 'package:aconcagua/screens/USUARIO/solicitarHorasExtras.dart';
import 'package:aconcagua/screens/USUARIO/solicitudVacaciones.dart';
import 'package:aconcagua/screens/USUARIO/vacacionesProgresivas.dart';
import 'package:aconcagua/widgets/dashboard_shell.dart';
import 'package:flutter/material.dart';

/// Módulos personales (los mismos para el trabajador y para el jefe cuando
/// actúa como trabajador). Antes estaban copiados en dos paneles.
List<ModuloPanel> modulosTrabajador() => [
  ModuloPanel(
    seccion: 'Mis vacaciones',
    titulo: 'Solicitar vacaciones',
    descripcion: 'Elige las fechas y envía tu solicitud',
    icono: Icons.calendar_today_outlined,
    destino: (_) => const SolicitudVacaciones(),
  ),
  ModuloPanel(
    seccion: 'Mis vacaciones',
    titulo: 'Historial de vacaciones',
    descripcion: 'Estado de mis solicitudes; cancelar una pendiente',
    icono: Icons.history_outlined,
    destino: (_) => const HistorialVacaciones(),
  ),
  ModuloPanel(
    seccion: 'Mis vacaciones',
    titulo: 'Balance de vacaciones',
    descripcion: 'Días acumulados, utilizados y disponibles',
    icono: Icons.account_balance_wallet_outlined,
    destino: (_) => const BalanceVacaciones(),
  ),
  ModuloPanel(
    seccion: 'Mis vacaciones',
    titulo: 'Vacaciones progresivas',
    descripcion: 'Mis días adicionales según antigüedad',
    icono: Icons.trending_up,
    destino: (_) => const VacacionesProgresivas(),
  ),
  ModuloPanel(
    seccion: 'Mis vacaciones',
    titulo: 'Mis compensaciones',
    descripcion: 'Historial y comprobantes de días progresivos compensados',
    icono: Icons.receipt_long_outlined,
    destino: (_) => const MisCompensaciones(),
  ),
  ModuloPanel(
    seccion: 'Mis remuneraciones',
    titulo: 'Mis liquidaciones',
    descripcion: 'Descargar mis liquidaciones de sueldo',
    icono: Icons.download_outlined,
    destino: (_) => const DescargaLiquidacion(),
  ),
  ModuloPanel(
    seccion: 'Mis remuneraciones',
    titulo: 'Mi desglose de sueldo',
    descripcion: 'Detalle de haberes y descuentos de mi liquidación mensual',
    icono: Icons.receipt_long,
    destino: (_) => const MiDesgloseLiquidacionScreen(),
  ),
  ModuloPanel(
    seccion: 'Mis remuneraciones',
    titulo: 'Anticipo de sueldo',
    descripcion: 'Solicitar un anticipo excepcional',
    icono: Icons.attach_money_outlined,
    destino: (_) => const SolicitarAnticipoScreen(),
  ),
  ModuloPanel(
    seccion: 'Mis remuneraciones',
    titulo: 'Horas extras',
    descripcion: 'Registrar una solicitud de referencia de horas trabajadas',
    icono: Icons.schedule_outlined,
    destino: (_) => const SolicitarHorasExtrasScreen(),
  ),
  ModuloPanel(
    seccion: 'Mis documentos',
    titulo: 'Mis documentos',
    descripcion: 'Certificado de antigüedad y documentos guardados',
    icono: Icons.verified_outlined,
    destino: (_) => const MisDocumentosScreen(),
  ),
];
