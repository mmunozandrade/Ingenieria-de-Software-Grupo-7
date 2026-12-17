import 'package:aconcagua/theme/app_colors.dart';
import 'package:flutter/material.dart';

class RegistrarBonos extends StatefulWidget {
  const RegistrarBonos({super.key});

  @override
  State<RegistrarBonos> createState() => _RegistrarBonosState();
}

class _RegistrarBonosState extends State<RegistrarBonos> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Registro de Bonos Imponibles',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      // 3. CONTENIDO PRINCIPAL (Tu código original)
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            //logo
            Image.asset('assets/marca/logo_aconcagua.png', height: 80),
            const SizedBox(height: 20),
            //titulo
            const Text(
              "Registro de Bonos Imponibles",
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),

            const Text(
              "Administracion de bonificaciones que se suman a la base imponible",
              style: TextStyle(fontSize: 14, color: AppColors.textoEtiqueta),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            //Informacion del trabajador
            _InfoTrabajadorCard(),
            const SizedBox(height: 22),
            //Informacion importante
            _InfoImportanteCard(),
            const SizedBox(height: 24),
            //Bonos
            _RegistrarBonoCard(),
            const SizedBox(height: 24),
            //Acciones
            _BonosRegistradosCard(),
          ],
        ),
      ),
    );
  }
}

class _InfoTrabajadorCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Información del Trabajador',
            style: TextStyle(
              fontSize: 16,
              color: AppColors.textoEtiqueta,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: const [
              Expanded(
                child: _DatoTrabajador(titulo: 'RUT', valor: '12345678-9'),
              ),
              Expanded(
                child: _DatoTrabajador(
                  titulo: 'Nombre',
                  valor: 'Nombre ApellidoPaterno ApellidoMaterno',
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          Row(
            children: const [
              Expanded(
                child: _DatoTrabajador(
                  titulo: 'Cargo',
                  valor: 'Jefe de Servicios Generales',
                ),
              ),
              Expanded(
                child: _DatoTrabajador(
                  titulo: 'Departamento',
                  valor: 'Servicios Generales',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DatoTrabajador extends StatelessWidget {
  final String titulo;
  final String valor;

  const _DatoTrabajador({required this.titulo, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textoSecundario,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.texto,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _InfoImportanteCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.azulSuave,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE), width: 1.4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.azul, size: 22),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Información Importante',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.azul,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Los bonos imponibles se suman a la base imponible de la liquidación y están sujetos a cotizaciones previsionales. Solo puede registrar bonos para el período actual: Mayo 2026',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.azul,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RegistrarBonoCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.campo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Registrar Nuevo Bono',
            style: TextStyle(
              fontSize: 18,
              color: AppColors.texto,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 22),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CampoSelect(label: 'Tipo de Bono', requerido: true),
              ),

              const SizedBox(width: 18),

              Expanded(
                child: _CampoTexto(
                  label: 'Monto (CLP)',
                  hint: 'Ej: 150000',
                  requerido: true,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CampoTexto(
                  label: 'Período de Liquidación',
                  hint: '---------- de ----',
                  requerido: true,
                  textoAyuda: 'Periodo actual: Mayo 2026',
                  suffixIcon: Icons.calendar_today_outlined,
                ),
              ),

              const SizedBox(width: 18),

              Expanded(
                child: _CampoTexto(
                  label: 'Descripción',
                  hint: 'Detalle del bono',
                  requerido: true,
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.tealTexto,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Guardar Bono',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CampoTexto extends StatelessWidget {
  final String label;
  final String hint;
  final bool requerido;
  final String? textoAyuda;
  final IconData? suffixIcon;

  const _CampoTexto({
    required this.label,
    required this.hint,
    this.requerido = false,
    this.textoAyuda,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabelCampo(texto: label, requerido: requerido),

        const SizedBox(height: 8),

        TextField(
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: AppColors.placeholder,
            ),
            suffixIcon: suffixIcon == null
                ? null
                : Icon(suffixIcon, size: 16, color: AppColors.borde),
            filled: true,
            fillColor: AppColors.campo,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.borde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFF38BDF8),
                width: 1.5,
              ),
            ),
          ),
        ),

        if (textoAyuda != null) ...[
          const SizedBox(height: 6),
          Text(
            textoAyuda!,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textoEtiqueta,
            ),
          ),
        ],
      ],
    );
  }
}

class _CampoSelect extends StatelessWidget {
  final String label;
  final bool requerido;

  const _CampoSelect({required this.label, this.requerido = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabelCampo(texto: label, requerido: requerido),

        const SizedBox(height: 8),

        DropdownButtonFormField<String>(
          initialValue: null,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.campo,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.borde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: Color(0xFF38BDF8),
                width: 1.5,
              ),
            ),
          ),
          hint: const Text(
            '-- Seleccione tipo --',
            style: TextStyle(fontSize: 13, color: AppColors.texto),
          ),
          items: const [
            DropdownMenuItem(
              value: 'gratificacion',
              child: Text('Gratificación'),
            ),
            DropdownMenuItem(
              value: 'bono_produccion',
              child: Text('Bono de producción'),
            ),
            DropdownMenuItem(value: 'bono_turno', child: Text('Bono de turno')),
          ],
          onChanged: (value) {},
        ),
      ],
    );
  }
}

class _LabelCampo extends StatelessWidget {
  final String texto;
  final bool requerido;

  const _LabelCampo({required this.texto, this.requerido = false});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: texto,
        style: const TextStyle(
          fontSize: 13,
          color: AppColors.textoEtiqueta,
          fontWeight: FontWeight.w500,
        ),
        children: [
          if (requerido)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: Colors.red),
            ),
        ],
      ),
    );
  }
}

class _BonosRegistradosCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.campo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          // Encabezado
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Bonos Registrados (1)',
                style: TextStyle(
                  fontSize: 18,
                  color: AppColors.texto,
                  fontWeight: FontWeight.bold,
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: const [
                  Text(
                    'Total Bonos',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '\$150.000',
                    style: TextStyle(
                      fontSize: 24,
                      color: Color(0xFF00897B),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Tarjeta de bono
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borde),
            ),
            child: Row(
              children: [
                // Información del bono
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        children: const [
                          Text(
                            'Gratificación',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.texto,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          _EtiquetaPeriodo(texto: 'Abril 2026'),
                        ],
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Gratificación mensual',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textoEtiqueta,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Row(
                        children: const [
                          Icon(
                            Icons.attach_money,
                            size: 15,
                            color: AppColors.textoEtiqueta,
                          ),
                          Text(
                            '\$150.000',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textoEtiqueta,
                            ),
                          ),

                          SizedBox(width: 16),

                          Icon(
                            Icons.calendar_month_outlined,
                            size: 15,
                            color: AppColors.textoEtiqueta,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Registrado: 29-04-2026',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textoEtiqueta,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Botón eliminar
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EtiquetaPeriodo extends StatelessWidget {
  final String texto;

  const _EtiquetaPeriodo({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.azul,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
