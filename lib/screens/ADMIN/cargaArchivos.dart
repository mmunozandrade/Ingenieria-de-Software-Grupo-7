import 'dart:typed_data';
import 'package:aconcagua/config.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'liquidacionesSubidas.dart';

const String _apiUrl = apiBaseUrl;

class CargaMasivaArchivosPage extends StatefulWidget {
  const CargaMasivaArchivosPage({super.key});

  @override
  State<CargaMasivaArchivosPage> createState() =>
      _CargaMasivaArchivosPageState();
}

class _CargaMasivaArchivosPageState extends State<CargaMasivaArchivosPage> {
  String? _nombreArchivo;
  Uint8List? _archivoBytes;
  bool _subiendo = false;

  // Resultado del proceso
  int? _procesados;
  int? _errores;
  List<String> _detalleProcessados = [];
  List<String> _detalleErrores = [];
  bool? _exito;
  String _mensaje = '';
  int _versionLista = 0; // sube tras cada carga para refrescar la lista

  // ── Seleccionar archivo ZIP ─────────────────────────────── // ── Seleccionar archivo ZIP ───────────────────────────────// ── Seleccionar archivo ZIP ───────────────────────────────
  Future<void> _seleccionarArchivoZip() async {
    final resultado = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'zip',
        'pdf',
        'docx',
        'xlsx',
      ], //Filepicker abre la ventana para escoger un archivo
      withData: true, //alowExten limita que tipos aparecen como seleccionables
    ); // hace que el contenido del archivo quede cargado en la memoria de la pantalla para enviarse
    if (resultado == null) return;

    final archivo = resultado.files.single;
    // Validar que el archivo sea .zip

    // Validar que el archivo sea .zip
    if (!archivo.name.toLowerCase().endsWith('.zip')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.white),
                SizedBox(width: 10),
                Expanded(
                  // se toma el archivo elegido y se mira su nombre, si no termina en .zip error
                  child: Text(
                    'Formato incorrecto. Solo se permiten archivos .zip',
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return;
    }
    // Si el archivo es zip, entonces se guarda y se avisa
    setState(() {
      _nombreArchivo = archivo.name; //guarda el nombre
      _archivoBytes = archivo
          .bytes; // y archivo bytes guarda el contenido, en la memoria de la pantalla
      _procesados = null;
      _errores = null;
      _detalleProcessados = [];
      _detalleErrores = [];
      _exito = null;
      _mensaje = '';
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white),
              const SizedBox(width: 10),
              Text('Archivo seleccionado: ${archivo.name}'),
            ],
          ),
          backgroundColor: AppColors.teal,
        ),
      );
    }
  }

  // ── Subir ZIP al backend ──────────────────────────────────BACKEND------------------------------------------------------------
  Future<void> _subirArchivo() async {
    if (_nombreArchivo == null || _archivoBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Primero debes seleccionar un archivo .zip'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      // se marca subiendo = true y se borran los resultados anteriores
      _subiendo = true;
      _procesados = null;
      _errores = null;
      _exito = null;
      _mensaje = '';
    });

    try {
      final token =
          await SessionService.obtenerToken(); //obtener token de session service

      final request = http.MultipartRequest(
        //Aqui se arma la peticion de tipo POST porque se esta enviando algo para guardar
        'POST', // multipart es el formato para enviar archivos
        Uri.parse('$_apiUrl/subir-liquidaciones'),
      );
      request.headers['Authorization'] =
          'Bearer $token'; // token en el encabezado
      request.files.add(
        // request.files.add pone el archivo dentro de un paquete para enviarlo
        http.MultipartFile.fromBytes(
          //prepara la pieza del archivo
          'archivo', // este nombre "archivo" o etiqueta es lo q el servidor va a estar esperando exactamente con este nombre
          _archivoBytes!, //contenido
          filename: _nombreArchivo!, //nombre real del zip
        ),
      );

      final streamed = await request
          .send(); // AQUI LA PETICION SALE HACIA EL SERVIDOR //////////////////////////////////////////////
      final response = await http.Response.fromStream(streamed);
      final data = jsonDecode(
        response.body,
      ); //En esta recibe el texto backend y lo convierte en json

      setState(() {
        //En esta parte recibe la respuesta del backend
        _exito = data['success'] == true;
        _mensaje = data['mensaje'] ?? '';
        _procesados = data['procesados'] ?? 0;
        _errores = data['errores'] ?? 0;
        _detalleProcessados = List<String>.from(
          data['detalle_procesados'] ?? [],
        );
        _detalleErrores = List<String>.from(data['detalle_errores'] ?? []);
        _versionLista++;
      });
    } catch (e) {
      setState(() {
        _exito = false;
        _mensaje = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _subiendo = false); //boton listo para funcionar nuevamente
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          'Clinica Aconcagua',
          style: TextStyle(
            color: AppColors.navy,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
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
              : (esTablet ? 700 : double.infinity);

          return SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: paddingHorizontal,
                vertical: 32,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidthContenido),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Titulo
                    const Text(
                      'Carga Masiva de Archivos',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: AppColors.texto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sube un archivo comprimido (.zip) con las liquidaciones de sueldo de los trabajadores.',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.textoSecundario,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Requisitos
                    const _RequisitosArchivoCard(),
                    const SizedBox(height: 32),

                    // Zona de carga ////////////////////////////////////////////////////////////////////////////////////////
                    _ZonaCargaArchivo(
                      nombreArchivo: _nombreArchivo,
                      onSeleccionar: _seleccionarArchivoZip,
                    ),
                    const SizedBox(height: 32),

                    // Boton subir //////////////////////////////////////////////////////////////////////////////////////////////////
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _subiendo ? null : _subirArchivo,
                        icon: _subiendo
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Icon(Icons.cloud_upload),
                        label: Text(
                          _subiendo
                              ? 'Procesando...'
                              : 'Subir Archivo al Sistema',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.azul,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    ///////////////////////////////////////////////////////////// Resultado
                    if (_exito != null)
                      _ResultadoCarga(
                        exito: _exito!,
                        mensaje: _mensaje,
                        procesados: _procesados ?? 0,
                        errores: _errores ?? 0,
                        detalleProcessados: _detalleProcessados,
                        detalleErrores: _detalleErrores,
                      ),
                    const SizedBox(height: 32),

                    // Liquidaciones ya subidas (permite eliminar)
                    LiquidacionesSubidasPanel(recargar: _versionLista),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Tarjeta de requisitos ─────────────────────────────────────
class _RequisitosArchivoCard extends StatelessWidget {
  const _RequisitosArchivoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.infoFondo,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE), width: 1.4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.azul, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Requisitos del archivo',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
                SizedBox(height: 8),
                _BulletText(texto: 'Formato: Archivo .zip'),
                _BulletText(texto: 'Maximo: 50 liquidaciones'),
                _BulletTextConEtiqueta(
                  texto: 'Nomenclatura: ',
                  etiqueta: 'RUT-AAAAMM.pdf',
                ),
                _BulletText(texto: 'Tamano maximo por PDF: 5 MB'),
                _BulletText(texto: 'Ejemplo: 12345678-9-202604.pdf'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Zona de carga ─────────────────────────────────────────────
class _ZonaCargaArchivo extends StatelessWidget {
  final String? nombreArchivo;
  final VoidCallback onSeleccionar;

  const _ZonaCargaArchivo({
    required this.nombreArchivo,
    required this.onSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final bool seleccionado = nombreArchivo != null;
    return InkWell(
      onTap: onSeleccionar,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        height: 260,
        decoration: BoxDecoration(
          color: const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: seleccionado ? AppColors.teal : AppColors.borde,
            width: seleccionado ? 1.8 : 1.4,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: const BoxDecoration(
                  color: Color(0xFFCCFBF1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  seleccionado
                      ? Icons.check_circle_outline
                      : Icons.cloud_upload_outlined,
                  size: 38,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                seleccionado
                    ? 'Archivo seleccionado'
                    : 'Arrastra tu archivo .zip aqui',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.texto,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                seleccionado ? nombreArchivo! : 'o haz clic para seleccionar',
                style: TextStyle(
                  fontSize: 13,
                  color: seleccionado
                      ? const Color(0xFF0F766E)
                      : AppColors.textoSecundario,
                  fontWeight: seleccionado
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onSeleccionar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.azul,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  seleccionado ? 'Cambiar Archivo' : 'Seleccionar Archivo',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Resultado de la carga ─────────────────────────────────────
class _ResultadoCarga extends StatelessWidget {
  final bool exito;
  final String mensaje;
  final int procesados;
  final int errores;
  final List<String> detalleProcessados;
  final List<String> detalleErrores;

  const _ResultadoCarga({
    required this.exito,
    required this.mensaje,
    required this.procesados,
    required this.errores,
    required this.detalleProcessados,
    required this.detalleErrores,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Banner principal
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: exito ? Colors.green[50] : Colors.red[50],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: exito ? Colors.green[200]! : Colors.red[200]!,
            ),
          ),
          child: Row(
            children: [
              Icon(
                exito ? Icons.check_circle_outline : Icons.error_outline,
                color: exito ? Colors.green : Colors.red,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mensaje,
                  style: TextStyle(
                    color: exito ? Colors.green[800] : Colors.red[800],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Contadores
        Row(
          children: [
            _ContadorChip(
              label: 'Procesados',
              valor: procesados,
              color: Colors.green,
            ),
            const SizedBox(width: 12),
            _ContadorChip(
              label: 'Con error',
              valor: errores,
              color: errores > 0 ? Colors.red : Colors.grey,
            ),
          ],
        ),

        ////////////////////////////////////////////////////////////////////////////////////////// Detalle errores
        if (detalleErrores.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Archivos con error:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...detalleErrores.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.close, color: Colors.red, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      e,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textoSecundario,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        /////////////////////////////////////////////////// Detalle procesados
        if (detalleProcessados.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Archivos procesados:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...detalleProcessados.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.check, color: Colors.green, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    e,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ContadorChip extends StatelessWidget {
  final String label;
  final int valor;
  final Color color;

  const _ContadorChip({
    required this.label,
    required this.valor,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            '$valor',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

// ── Bullet helpers ────────────────────────────────────────────
class _BulletText extends StatelessWidget {
  final String texto;
  const _BulletText({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(fontSize: 14, color: AppColors.info),
          ),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(
                fontSize: 13,
                height: 1.3,
                color: AppColors.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletTextConEtiqueta extends StatelessWidget {
  final String texto;
  final String etiqueta;
  const _BulletTextConEtiqueta({required this.texto, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(fontSize: 14, color: AppColors.info),
          ),
          Expanded(
            child: RichText(
              text: TextSpan(
                text: texto,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  color: AppColors.navy,
                ),
                children: [
                  TextSpan(
                    text: etiqueta,
                    style: const TextStyle(
                      backgroundColor: Color(0xFFDBEAFE),
                      color: AppColors.info,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
