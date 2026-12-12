import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';

const List<String> _meses = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];
const List<String> _diasSemana = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

/// 'aaaa-mm-dd' de una fecha (clave para feriados y días ocupados).
String claveFecha(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Calendario mensual para elegir un rango de vacaciones.
///
/// Muestra fines de semana, feriados (con su nombre), días ya ocupados por otra
/// solicitud (pendiente/aprobada) y el rango elegido. El estado nunca se indica
/// solo con color: cada marca lleva además un símbolo y una etiqueta para
/// lectores de pantalla (WCAG 1.4.1).
class CalendarioVacaciones extends StatefulWidget {
  final DateTime? inicio;
  final DateTime? fin;

  /// 'aaaa-mm-dd' -> nombre del feriado.
  final Map<String, String> feriados;

  /// 'aaaa-mm-dd' -> 'Pendiente' | 'Aprobada'.
  final Map<String, String> ocupados;
  final DateTime primerDia;
  final DateTime ultimoDia;
  final ValueChanged<DateTime> onDia;

  const CalendarioVacaciones({
    super.key,
    required this.inicio,
    required this.fin,
    required this.feriados,
    required this.ocupados,
    required this.primerDia,
    required this.ultimoDia,
    required this.onDia,
  });

  @override
  State<CalendarioVacaciones> createState() => _CalendarioVacacionesState();
}

class _CalendarioVacacionesState extends State<CalendarioVacaciones> {
  late DateTime _mes;

  @override
  void initState() {
    super.initState();
    final base = widget.inicio ?? widget.primerDia;
    _mes = DateTime(base.year, base.month);
  }

  bool get _puedeAtras => DateTime(
    _mes.year,
    _mes.month,
  ).isAfter(DateTime(widget.primerDia.year, widget.primerDia.month));
  bool get _puedeAdelante => DateTime(
    _mes.year,
    _mes.month,
  ).isBefore(DateTime(widget.ultimoDia.year, widget.ultimoDia.month));

  void _cambiarMes(int delta) =>
      setState(() => _mes = DateTime(_mes.year, _mes.month + delta));

  bool _enRango(DateTime d) {
    if (widget.inicio == null) return false;
    final fin = widget.fin ?? widget.inicio!;
    return !d.isBefore(widget.inicio!) && !d.isAfter(fin);
  }

  @override
  Widget build(BuildContext context) {
    final primero = DateTime(_mes.year, _mes.month, 1);
    final diasMes = DateUtils.getDaysInMonth(_mes.year, _mes.month);
    final huecos = primero.weekday - 1; // lunes = 0
    final celdas = <Widget>[
      for (var i = 0; i < huecos; i++) const SizedBox.shrink(),
      for (var d = 1; d <= diasMes; d++)
        _celda(DateTime(_mes.year, _mes.month, d)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mes anterior',
              onPressed: _puedeAtras ? () => _cambiarMes(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  '${_meses[_mes.month - 1]} ${_mes.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.texto,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Mes siguiente',
              onPressed: _puedeAdelante ? () => _cambiarMes(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final d in ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: ExcludeSemantics(
                  child: Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textoSecundario,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 2,
          crossAxisSpacing: 0,
          childAspectRatio: 1.0,
          children: celdas,
        ),
        const SizedBox(height: 12),
        const _Leyenda(),
      ],
    );
  }

  Widget _celda(DateTime d) {
    final k = claveFecha(d);
    final hoy = DateUtils.dateOnly(DateTime.now());
    final esFinDeSemana = d.weekday >= 6;
    final feriado = widget.feriados[k];
    final ocupado = widget.ocupados[k];
    final fueraDeRango =
        d.isBefore(DateUtils.dateOnly(widget.primerDia)) ||
        d.isAfter(DateUtils.dateOnly(widget.ultimoDia));
    final noElegible = fueraDeRango || esFinDeSemana || feriado != null;
    final bloqueado = fueraDeRango || ocupado != null;
    final esInicio =
        widget.inicio != null && DateUtils.isSameDay(d, widget.inicio);
    final esFin = widget.fin != null && DateUtils.isSameDay(d, widget.fin);
    final enRango = _enRango(d);
    final extremo = esInicio || esFin;

    Color fondo = Colors.transparent;
    Color texto = AppColors.texto;
    if (enRango) {
      fondo = extremo ? AppColors.navy : AppColors.navy.withValues(alpha: 0.12);
      texto = extremo ? Colors.white : AppColors.navy;
    } else if (ocupado == 'Aprobada') {
      fondo = AppColors.exitoFondo;
      texto = AppColors.exito;
    } else if (ocupado != null) {
      fondo = AppColors.alertaFondo;
      texto = AppColors.alerta;
    } else if (feriado != null) {
      fondo = AppColors.infoFondo;
      texto = AppColors.info;
    } else if (esFinDeSemana || fueraDeRango) {
      texto = AppColors.placeholder;
    }

    final etiqueta = StringBuffer(
      '${_diasSemana[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1].toLowerCase()}',
    );
    if (feriado != null) etiqueta.write(', feriado: $feriado');
    if (esFinDeSemana) etiqueta.write(', fin de semana');
    if (ocupado != null) {
      etiqueta.write(', ya tienes una solicitud ${ocupado.toLowerCase()}');
    }
    if (esInicio) etiqueta.write(', inicio de tus vacaciones');
    if (esFin && !esInicio) etiqueta.write(', fin de tus vacaciones');
    if (DateUtils.isSameDay(d, hoy)) etiqueta.write(', hoy');

    final celda = Container(
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(10),
        border: DateUtils.isSameDay(d, hoy)
            ? Border.all(color: AppColors.teal, width: 2)
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            '${d.day}',
            style: TextStyle(
              color: texto,
              fontWeight: enRango || ocupado != null || feriado != null
                  ? FontWeight.w800
                  : FontWeight.w500,
              fontSize: 14.5,
              decoration: fueraDeRango ? TextDecoration.lineThrough : null,
            ),
          ),
          // Símbolo además del color
          if (ocupado != null && !enRango)
            Positioned(
              top: 3,
              right: 4,
              child: Icon(
                ocupado == 'Aprobada' ? Icons.check : Icons.schedule,
                size: 11,
                color: texto,
              ),
            ),
          if (feriado != null && !enRango)
            Positioned(
              bottom: 3,
              child: Icon(Icons.flag, size: 10, color: texto),
            ),
        ],
      ),
    );

    return Semantics(
      button: !bloqueado,
      enabled: !bloqueado,
      selected: enRango,
      label: etiqueta.toString(),
      excludeSemantics: true,
      child: Tooltip(
        message: feriado ?? '',
        triggerMode: feriado == null
            ? TooltipTriggerMode.manual
            : TooltipTriggerMode.longPress,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          // Los no hábiles se pueden tocar como FIN del rango; el padre decide.
          onTap: bloqueado ? null : () => widget.onDia(d),
          mouseCursor: noElegible && widget.inicio == null
              ? SystemMouseCursors.forbidden
              : SystemMouseCursors.click,
          child: celda,
        ),
      ),
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  Widget _item(Color fondo, Color borde, IconData? icono, String texto) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: borde),
          ),
          child: icono == null ? null : Icon(icono, size: 12, color: borde),
        ),
        const SizedBox(width: 6),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textoSecundario,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        _item(AppColors.navy, AppColors.navy, null, 'Tu selección'),
        _item(AppColors.infoFondo, AppColors.info, Icons.flag, 'Feriado'),
        _item(AppColors.exitoFondo, AppColors.exito, Icons.check, 'Aprobada'),
        _item(
          AppColors.alertaFondo,
          AppColors.alerta,
          Icons.schedule,
          'Pendiente',
        ),
      ],
    );
  }
}
