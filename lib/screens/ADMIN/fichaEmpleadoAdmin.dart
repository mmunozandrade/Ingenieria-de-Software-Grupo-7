import 'package:aconcagua/utils/formato.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'dart:convert';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/utils/descargas.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';

const String _apiUrlFichaAdmin = apiBaseUrl;

const List<String> _afpListAdmin = [
  'AFP Capital',
  'AFP Cuprum',
  'AFP Habitat',
  'AFP PlanVital',
  'AFP ProVida',
  'AFP Modelo',
  'AFP Uno',
];

const List<String> _tiposContrato = [
  'Indefinido',
  'Plazo Fijo',
  'Por obra',
  'Honorario',
];
const List<String> _institucionesSalud = ['Fonasa', 'Isapre'];
const int _salarioMinimo = 553553;

class FichaEmpleadoAdmin extends StatefulWidget {
  final Map<String, dynamic> empleado;
  const FichaEmpleadoAdmin({super.key, required this.empleado});

  @override
  State<FichaEmpleadoAdmin> createState() => _FichaEmpleadoAdminState();
}

String? _periodoDesdeFechaCarga(dynamic fechaCarga) {
  final texto = fechaCarga?.toString() ?? '';
  final partes = texto.split(' ').first.split('/');
  if (partes.length != 3) return null;
  return '${partes[1]}/${partes[2]}'; // MM/AAAA
}

class _FichaEmpleadoAdminState extends State<FichaEmpleadoAdmin> {
  // Copia local mutable de los datos del empleado. La vista de solo
  // lectura (previsualizacion) lee de aqui, NO de widget.empleado
  // directo, ya que este ultimo es inmutable durante toda la vida
  // de la pantalla y nunca reflejaria un guardado exitoso.
  late Map<String, dynamic> _empleadoActual;

  // ── Cotizaciones / AFP ────────────────────────────────────
  final _mesesCtrl = TextEditingController();
  String? _afpSeleccionada;
  String? _rolSeleccionado;
  String? _nombreCertificado;
  Uint8List? _certificadoBytes;
  // Certificado AFP ya guardado en el servidor (null = aún no tiene uno)
  Map<String, dynamic>? _certificadoActual;
  bool _cargandoCertificado = false;
  bool _abriendoCertificado = false;
  DateTime? _fechaCertificadoOriginal; // fecha al abrir/guardar la ficha
  bool _guardando = false;
  bool _guardandoRol = false;
  String _mensaje = '';
  bool _exito = false;
  String _mensajeRol = '';
  bool _exitoRol = false;
  int _mesesClinica = 0;
  int _totalMeses = 0;
  bool _cumpleProgresivos = false;

  // ── Equipo (solo cuando el rol seleccionado es Jefe) ──────
  List<dynamic> _todosLosTrabajadores = [];
  bool _cargandoTrabajadores = false;
  Set<int> _equipoSeleccionado = {};

  // ── Vigencia del Contrato (Plazo Fijo) ────────────────────
  DateTime? _fechaVencimientoActual;
  DateTime? _fechaCertificado; // fecha de presentación del certificado AFP
  DateTime? _fechaVencimientoNueva;
  bool _guardandoVencimiento = false;
  String _mensajeVencimiento = '';
  bool _exitoVencimiento = false;

  // ── Documentos del perfil ──────────────────────────────────
  List<dynamic> _documentos = [];
  bool _cargandoDocumentos = false;
  String? _filtroTipoDocumento; // null = "Todos"
  String?
  _filtroPeriodoDocumento; // null = "Todos" (MM/AAAA, segun fecha_carga)
  int? _descargandoDocumentoId;

  // ── Turno ──────────────────────────────────────────────────
  List<dynamic> _turnosDisponibles = [];
  String? _turnoSeleccionado;
  bool _guardandoTurno = false;
  String _mensajeTurno = '';
  bool _exitoTurno = false;

  // ── Formulario edicion desplegable ────────────────────────
  bool _formularioVisible = false;
  bool _guardandoEdicion = false;
  String _mensajeEdicion = '';
  bool _exitoEdicion = false;

  final _primerNombreCtrl = TextEditingController();
  final _segundoNombreCtrl = TextEditingController();
  final _apPaternoCtrl = TextEditingController();
  final _apMaternoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _cargoCtrl = TextEditingController();
  final _sueldoCtrl = TextEditingController();
  final _jornadaSemanalCtrl = TextEditingController();
  final _discapacidadCtrl = TextEditingController();
  String? _saludEdicion;
  String? _tipoContratoEdicion;
  DateTime? _fechaIngresoEdicion;
  DateTime? _fechaNacimientoEdicion;

  @override
  void initState() {
    super.initState();
    _empleadoActual = Map<String, dynamic>.from(widget.empleado);
    final previos = widget.empleado['meses_cotizados_previos'] ?? 0;
    _mesesCtrl.text = previos.toString();
    final fc = widget.empleado['fecha_presentacion_certificado'];
    if (fc is String && fc.length >= 10) {
      _fechaCertificado = DateTime.tryParse(fc.substring(0, 10));
    }
    _fechaCertificadoOriginal = _fechaCertificado;
    _afpSeleccionada = widget.empleado['afp'];
    if (_afpSeleccionada != null && !_afpListAdmin.contains(_afpSeleccionada)) {
      _afpSeleccionada = null;
    }
    _rolSeleccionado = null; // Inicia vacío — Excepción 1
    _equipoSeleccionado = {};
    _todosLosTrabajadores = [];
    _calcularMeses();
    _cargarFechaVencimientoInicial();
    _cargarDocumentos();
    _cargarCertificadoActual();
    _turnoSeleccionado = widget.empleado['turno'] ?? 'Turno Fijo';
    _cargarTurnos();
  }

  void _cargarFechaVencimientoInicial() {
    final fv = widget.empleado['fecha_vencimiento'];
    if (fv != null && fv is String) {
      final p = fv.split('/');
      if (p.length == 3) {
        _fechaVencimientoActual = DateTime(
          int.parse(p[2]),
          int.parse(p[1]),
          int.parse(p[0]),
        );
      }
    }
  }

  // ── Cargar documentos guardados del perfil ────────────────
  Future<void> _cargarDocumentos() async {
    setState(() => _cargandoDocumentos = true);
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      final response = await http.get(
        Uri.parse('$_apiUrlFichaAdmin/admin/documentos?persona_id=$idEmple'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() => _documentos = data['documentos'] ?? []);
      }
    } catch (_) {
      // silencioso: si falla, simplemente se muestra la lista vacia
    } finally {
      setState(() => _cargandoDocumentos = false);
    }
  }

  // ── Turnos: lista cerrada (viene del backend) y asignacion ──
  Future<void> _cargarTurnos() async {
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlFichaAdmin/admin/turnos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true && mounted) {
        setState(() => _turnosDisponibles = data['turnos'] ?? []);
      }
    } catch (_) {
      // silencioso: sin la lista, el selector queda vacio
    }
  }

  Future<void> _guardarTurno() async {
    if (_turnoSeleccionado == null) {
      setState(() {
        _exitoTurno = false;
        _mensajeTurno = 'Selecciona un turno';
      });
      return;
    }
    setState(() {
      _guardandoTurno = true;
      _mensajeTurno = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.put(
        Uri.parse('$_apiUrlFichaAdmin/admin/turnos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'persona_id': widget.empleado['id_empleado'],
          'turno': _turnoSeleccionado,
        }),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exitoTurno = data['success'] == true;
        _mensajeTurno =
            data['mensaje'] ??
            (_exitoTurno
                ? 'Turno asignado correctamente'
                : 'Error al asignar el turno');
        if (_exitoTurno) {
          _empleadoActual = {
            ..._empleadoActual,
            'turno': _turnoSeleccionado,
            'turno_horario': data['horario'] ?? '',
          };
        }
      });
    } catch (_) {
      setState(() {
        _exitoTurno = false;
        _mensajeTurno = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _guardandoTurno = false);
    }
  }

  void _descargarBytes(Uint8List bytes, String nombreArchivo) {
    descargarArchivo(bytes, nombreArchivo);
  }

  Future<void> _descargarDocumento(
    int documentoId,
    String tipoDocumento,
  ) async {
    setState(() => _descargandoDocumentoId = documentoId);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlFichaAdmin/admin/documentos/$documentoId/descargar'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200 &&
          response.headers['content-type']?.contains('json') != true) {
        // ignore: undefined_prefixed_name
        // ignore: avoid_web_libraries_in_flutter
        // Descarga via blob (misma logica usada en el resto de la app)
        // se hace mediante dart:html, importado abajo del archivo
        _descargarBytes(
          response.bodyBytes,
          '${tipoDocumento.toLowerCase()}_$documentoId.pdf',
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo descargar el documento'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo conectar al servidor'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _descargandoDocumentoId = null);
    }
  }

  @override
  void dispose() {
    _mesesCtrl.dispose();
    _primerNombreCtrl.dispose();
    _segundoNombreCtrl.dispose();
    _apPaternoCtrl.dispose();
    _apMaternoCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    _cargoCtrl.dispose();
    _sueldoCtrl.dispose();
    _jornadaSemanalCtrl.dispose();
    _discapacidadCtrl.dispose();
    super.dispose();
  }

  void _calcularMeses() {
    final fechaIngresoStr = widget.empleado['fecha_ingreso'];
    if (fechaIngresoStr != null) {
      try {
        final partes = fechaIngresoStr.split('/');
        DateTime fechaIngreso;
        if (partes.length == 3) {
          fechaIngreso = DateTime(
            int.parse(partes[2]),
            int.parse(partes[1]),
            int.parse(partes[0]),
          );
        } else {
          fechaIngreso = DateTime.parse(fechaIngresoStr);
        }
        final hoy = DateTime.now();
        int meses =
            (hoy.year - fechaIngreso.year) * 12 +
            (hoy.month - fechaIngreso.month);
        if (hoy.day < fechaIngreso.day) meses--;
        _mesesClinica = meses < 0 ? 0 : meses;
      } catch (_) {
        _mesesClinica = 0;
      }
    }
    final previos = int.tryParse(_mesesCtrl.text) ?? 0;
    final limitados = previos.clamp(0, 120);
    _totalMeses = limitados + _mesesClinica;
    _cumpleProgresivos = _totalMeses >= 120;
  }

  // ── Prellenar formulario edicion ──────────────────────────
  void _abrirFormulario() {
    final e = _empleadoActual;
    final salud = (e['tipo_salud'] ?? e['institucion_salud'] ?? '')
        .toString()
        .trim();
    final contrato = e['tipo_contrato'] ?? '';
    _primerNombreCtrl.text = e['primer_nombre'] ?? '';
    _segundoNombreCtrl.text = e['segundo_nombre'] ?? '';
    _apPaternoCtrl.text = e['apellido_paterno'] ?? '';
    _apMaternoCtrl.text = e['apellido_materno'] ?? '';
    _telefonoCtrl.text = e['telefono'] ?? '';
    _direccionCtrl.text = e['direccion'] ?? '';
    _cargoCtrl.text = e['cargo'] ?? '';
    _sueldoCtrl.text = _formatearMiles(e['sueldo_base']?.toString() ?? '');
    _jornadaSemanalCtrl.text = e['jornada_semanal_horas']?.toString() ?? '';
    _discapacidadCtrl.text = e['discapacidad'] ?? '';
    _saludEdicion = _institucionesSalud.contains(salud) ? salud : null;
    _tipoContratoEdicion = _tiposContrato.contains(contrato) ? contrato : null;
    if (e['fecha_ingreso'] != null) {
      final p = (e['fecha_ingreso'] as String).split('/');
      if (p.length == 3) {
        _fechaIngresoEdicion = DateTime(
          int.parse(p[2]),
          int.parse(p[1]),
          int.parse(p[0]),
        );
      }
    }
    if (e['fecha_nacimiento'] != null) {
      _fechaNacimientoEdicion = DateTime.tryParse(e['fecha_nacimiento']);
    }
    setState(() {
      _formularioVisible = true;
      _mensajeEdicion = '';
    });
  }

  void _cerrarFormulario() => setState(() {
    _formularioVisible = false;
    _mensajeEdicion = '';
  });

  String _fmtFecha(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  int? _calcularEdad() {
    if (_fechaNacimientoEdicion == null) return null;
    final hoy = DateTime.now();
    int edad = hoy.year - _fechaNacimientoEdicion!.year;
    if (hoy.month < _fechaNacimientoEdicion!.month ||
        (hoy.month == _fechaNacimientoEdicion!.month &&
            hoy.day < _fechaNacimientoEdicion!.day)) {
      edad--;
    }
    return edad;
  }

  // ── Certificado AFP guardado: consultar, ver y descargar ──
  Future<void> _cargarCertificadoActual() async {
    setState(() => _cargandoCertificado = true);
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      final response = await http.get(
        Uri.parse('$_apiUrlFichaAdmin/empleados/$idEmple/certificado-afp'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final data = jsonDecode(response.body);
      if (!mounted) return;
      setState(() {
        _certificadoActual = (data['success'] == true && data['existe'] == true)
            ? Map<String, dynamic>.from(data)
            : null;
      });
    } catch (_) {
      // silencioso: si falla, se muestra como "sin certificado"
    } finally {
      if (mounted) setState(() => _cargandoCertificado = false);
    }
  }

  String _fmtFechaCertificado(dynamic iso) {
    if (iso is! String) return '—';
    final f = DateTime.tryParse(iso)?.toLocal();
    if (f == null) return '—';
    return '${f.day.toString().padLeft(2, '0')}/'
        '${f.month.toString().padLeft(2, '0')}/${f.year}';
  }

  Future<Uint8List?> _obtenerPdfCertificado() async {
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      final response = await http.get(
        Uri.parse(
          '$_apiUrlFichaAdmin/empleados/$idEmple/certificado-afp/archivo',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200 &&
          response.headers['content-type']?.contains('pdf') == true) {
        return response.bodyBytes;
      }
    } catch (_) {}
    if (!mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No se pudo obtener el certificado AFP'),
        backgroundColor: Colors.red,
      ),
    );
    return null;
  }

  Future<void> _verCertificado() async {
    setState(() => _abriendoCertificado = true);
    try {
      final bytes = await _obtenerPdfCertificado();
      if (bytes == null) return;
      try {
        abrirEnNuevaPestana(bytes, liberarDespues: const Duration(minutes: 1));
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'El navegador bloqueó la ventana. Usa el botón Descargar.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _abriendoCertificado = false);
    }
  }

  Future<void> _descargarCertificado() async {
    setState(() => _abriendoCertificado = true);
    try {
      final bytes = await _obtenerPdfCertificado();
      if (bytes == null) return;
      final nombre =
          (_certificadoActual?['nombre_archivo'] as String?) ??
          'certificado_afp.pdf';
      _descargarBytes(bytes, nombre);
    } finally {
      if (mounted) setState(() => _abriendoCertificado = false);
    }
  }

  bool _mismaFecha(DateTime? a, DateTime? b) =>
      a != null &&
      b != null &&
      a.year == b.year &&
      a.month == b.month &&
      a.day == b.day;

  // Al reemplazar un certificado, confirma que la fecha de presentación
  // (que define los días progresivos) siga siendo la correcta.
  Future<bool> _confirmarFechaAlReemplazar() async {
    final f = _fechaCertificado!;
    final texto =
        '${f.day.toString().padLeft(2, '0')}/'
        '${f.month.toString().padLeft(2, '0')}/${f.year}';
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fecha de presentación'),
        content: Text(
          'Estás reemplazando el certificado AFP y la fecha de presentación '
          'sigue siendo $texto. Esta fecha define desde qué aniversario se '
          'devengan los días progresivos. ¿Es la fecha correcta?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cambiar fecha'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Mantener fecha'),
          ),
        ],
      ),
    );
    return r == true;
  }

  Widget _buildBloqueCertificado() {
    const azul = AppColors.navy;
    // Archivo nuevo elegido, pendiente de guardar
    if (_certificadoBytes != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFE6FFFB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF5EEAD4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.picture_as_pdf, color: AppColors.tealTexto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nombreCertificado ?? 'certificado_afp.pdf',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.tealTexto,
                    ),
                  ),
                  Text(
                    _certificadoActual != null
                        ? 'Reemplazará al certificado actual al presionar Guardar'
                        : 'Se guardará al presionar Guardar',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Quitar archivo seleccionado',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => setState(() {
                _certificadoBytes = null;
                _nombreCertificado = null;
              }),
            ),
          ],
        ),
      );
    }
    // Ya existe un certificado guardado
    if (_certificadoActual != null) {
      final c = _certificadoActual!;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.campo,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.picture_as_pdf, color: AppColors.error),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${c['nombre_archivo'] ?? 'certificado_afp.pdf'}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Subido el ${_fmtFechaCertificado(c['fecha_subida'])} · por ${c['subido_por'] ?? '—'}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_abriendoCertificado)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _abriendoCertificado ? null : _verCertificado,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Ver'),
                  style: OutlinedButton.styleFrom(foregroundColor: azul),
                ),
                OutlinedButton.icon(
                  onPressed: _abriendoCertificado
                      ? null
                      : _descargarCertificado,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Descargar'),
                  style: OutlinedButton.styleFrom(foregroundColor: azul),
                ),
                OutlinedButton.icon(
                  onPressed: _seleccionarCertificado,
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: const Text('Reemplazar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    // Sin certificado: invitación a subir
    return InkWell(
      onTap: _cargandoCertificado ? null : _seleccionarCertificado,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.campo,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borde),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.upload_file_outlined,
              color: AppColors.textoSecundario,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _cargandoCertificado
                    ? 'Buscando certificado guardado…'
                    : 'Subir documento (certificado AFP en PDF)',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.placeholder,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _seleccionarCertificado() async {
    final resultado = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (resultado == null || !mounted) return;
    final archivo = resultado.files.single;
    if ((archivo.size) > 5 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El certificado no puede superar 5 MB'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    setState(() {
      _nombreCertificado = archivo.name;
      _certificadoBytes = archivo.bytes;
    });
  }

  // ── Guardar AFP/Cotizaciones ──────────────────────────────
  Future<void> _guardar() async {
    final meses = int.tryParse(_mesesCtrl.text.trim());
    if (meses == null || meses < 0 || meses > 600) {
      setState(() {
        _exito = false;
        _mensaje = 'Los meses deben ser un número entre 0 y 600';
      });
      return;
    }
    if (_afpSeleccionada == null) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes seleccionar la AFP del trabajador';
      });
      return;
    }
    if (_certificadoBytes == null && _certificadoActual == null) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes adjuntar el certificado AFP en formato PDF';
      });
      return;
    }
    if (meses > 0 && _fechaCertificado == null) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes indicar la fecha de presentación del certificado';
      });
      return;
    }
    if (_certificadoBytes != null &&
        _certificadoActual != null &&
        meses > 0 &&
        _mismaFecha(_fechaCertificado, _fechaCertificadoOriginal)) {
      final mantener = await _confirmarFechaAlReemplazar();
      if (!mantener) return;
    }
    setState(() {
      _guardando = true;
      _mensaje = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      if (_certificadoBytes != null) {
        final reqPdf = http.MultipartRequest(
          'POST',
          Uri.parse('$_apiUrlFichaAdmin/empleados/$idEmple/certificado-afp'),
        );
        reqPdf.headers['Authorization'] = 'Bearer $token';
        reqPdf.files.add(
          http.MultipartFile.fromBytes(
            'certificado',
            _certificadoBytes!,
            filename: _nombreCertificado ?? 'certificado_afp.pdf',
          ),
        );
        final respPdf = await http.Response.fromStream(await reqPdf.send());
        Map<String, dynamic>? dataPdf;
        try {
          dataPdf = jsonDecode(respPdf.body) as Map<String, dynamic>;
        } catch (_) {}
        if (dataPdf == null || dataPdf['success'] != true) {
          setState(() {
            _exito = false;
            _mensaje =
                (dataPdf?['mensaje'] as String?) ??
                'No se pudo guardar el certificado AFP';
          });
          return;
        }
        setState(() {
          _certificadoBytes = null;
          _nombreCertificado = null;
        });
        await _cargarCertificadoActual();
      }
      final response = await http.put(
        Uri.parse('$_apiUrlFichaAdmin/empleados/$idEmple/cotizaciones'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'meses_cotizados_previos': meses,
          'afp': _afpSeleccionada,
          if (meses > 0 && _fechaCertificado != null)
            'fecha_presentacion_certificado':
                '${_fechaCertificado!.year.toString().padLeft(4, '0')}-'
                '${_fechaCertificado!.month.toString().padLeft(2, '0')}-'
                '${_fechaCertificado!.day.toString().padLeft(2, '0')}',
        }),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exito = data['success'] == true;
        _mensaje = _exito
            ? 'Datos actualizados correctamente'
            : data['mensaje'] ?? 'Error al guardar';
      });
      if (_exito) {
        _fechaCertificadoOriginal = _fechaCertificado;
        _calcularMeses();
      }
    } catch (_) {
      setState(() {
        _exito = false;
        _mensaje = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _guardando = false);
    }
  }

  // ── Cargar lista de trabajadores para el checklist de equipo ──
  Future<void> _cargarTodosLosTrabajadores() async {
    setState(() => _cargandoTrabajadores = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlFichaAdmin/admin/listar-trabajadores-simple'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        setState(() => _todosLosTrabajadores = data['trabajadores'] ?? []);
      }
    } catch (_) {
      // silencioso
    } finally {
      setState(() => _cargandoTrabajadores = false);
    }
  }

  // ── Guardar Rol ───────────────────────────────────────────
  Future<void> _guardarRol() async {
    if (_rolSeleccionado == null) {
      setState(() {
        _exitoRol = false;
        _mensajeRol = 'Debes seleccionar un rol';
      });
      return;
    }
    setState(() {
      _guardandoRol = true;
      _mensajeRol = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      final Map<String, dynamic> body = {'rol': _rolSeleccionado};
      if (_rolSeleccionado == 'jefe' && _equipoSeleccionado.isNotEmpty) {
        body['trabajadores_equipo'] = _equipoSeleccionado.toList();
      }
      final response = await http.put(
        Uri.parse('$_apiUrlFichaAdmin/empleados/$idEmple/rol'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exitoRol = data['success'] == true;
        _mensajeRol = _exitoRol
            ? (_rolSeleccionado == 'jefe' && _equipoSeleccionado.isNotEmpty
                  ? 'Rol actualizado a "Jefe" y equipo asignado correctamente (${_equipoSeleccionado.length} trabajador(es))'
                  : 'Rol actualizado correctamente a "$_rolSeleccionado"')
            : data['mensaje'] ?? 'Error al actualizar rol';
      });
    } catch (_) {
      setState(() {
        _exitoRol = false;
        _mensajeRol = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _guardandoRol = false);
    }
  }

  // ── Guardar Fecha de Vencimiento del Contrato (Plazo Fijo) ──
  Future<void> _guardarFechaVencimiento() async {
    if (_fechaVencimientoNueva == null) {
      setState(() {
        _exitoVencimiento = false;
        _mensajeVencimiento = 'Selecciona la fecha de vencimiento';
      });
      return;
    }
    final contratoId = _empleadoActual['contrato_id'];
    if (contratoId == null) {
      setState(() {
        _exitoVencimiento = false;
        _mensajeVencimiento =
            'No se encontró el contrato activo de este trabajador';
      });
      return;
    }
    setState(() {
      _guardandoVencimiento = true;
      _mensajeVencimiento = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.put(
        Uri.parse('$_apiUrlFichaAdmin/admin/contrato/fecha-vencimiento'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'contrato_id': contratoId,
          'fecha_vencimiento': _fmtFecha(_fechaVencimientoNueva!),
        }),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exitoVencimiento = data['success'] == true;
        _mensajeVencimiento = _exitoVencimiento
            ? 'Fecha de vencimiento registrada correctamente'
            : data['mensaje'] ?? 'Error al guardar';
        if (_exitoVencimiento) {
          _fechaVencimientoActual = _fechaVencimientoNueva;
          _fechaVencimientoNueva = null;
        }
      });
    } catch (_) {
      setState(() {
        _exitoVencimiento = false;
        _mensajeVencimiento = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _guardandoVencimiento = false);
    }
  }

  // ── Guardar edicion datos personales ─────────────────────
  Future<void> _guardarEdicion() async {
    final camposObligatorios = <String, TextEditingController>{
      'Primer nombre': _primerNombreCtrl,
      'Apellido paterno': _apPaternoCtrl,
      'Apellido materno': _apMaternoCtrl,
      'Cargo': _cargoCtrl,
    };
    for (final entry in camposObligatorios.entries) {
      if (entry.value.text.trim().isEmpty) {
        setState(() {
          _exitoEdicion = false;
          _mensajeEdicion =
              '${entry.key}: El campo es obligatorio, por favor ingrese valor.';
        });
        return;
      }
    }
    final sueldoTexto = _sueldoCtrl.text.replaceAll('.', '').trim();
    if (sueldoTexto.isEmpty) {
      setState(() {
        _exitoEdicion = false;
        _mensajeEdicion =
            'Sueldo base: El campo es obligatorio, por favor ingrese valor.';
      });
      return;
    }
    final sueldo = int.tryParse(sueldoTexto);
    if (sueldo == null || sueldo < _salarioMinimo) {
      setState(() {
        _exitoEdicion = false;
        _mensajeEdicion =
            'El sueldo no puede ser menor al salario mínimo (\$$_salarioMinimo)';
      });
      return;
    }
    final jornadaTexto = _jornadaSemanalCtrl.text.trim();
    if (jornadaTexto.isEmpty) {
      setState(() {
        _exitoEdicion = false;
        _mensajeEdicion =
            'Horas semanales: El campo es obligatorio, por favor ingrese valor.';
      });
      return;
    }
    final jornadaSemanal = double.tryParse(jornadaTexto.replaceAll(',', '.'));
    if (jornadaSemanal == null || jornadaSemanal <= 0 || jornadaSemanal > 66) {
      setState(() {
        _exitoEdicion = false;
        _mensajeEdicion =
            'Las horas semanales deben ser un número entre 1 y 66 (Art. 22, jornada ordinaria + tope legal de horas extra).';
      });
      return;
    }
    setState(() {
      _guardandoEdicion = true;
      _mensajeEdicion = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final idEmple = widget.empleado['id_empleado'];
      final body = {
        'rut': _empleadoActual['rut'] ?? '',
        'primer_nombre': _primerNombreCtrl.text.trim(),
        'segundo_nombre': _segundoNombreCtrl.text.trim(),
        'apellido_paterno': _apPaternoCtrl.text.trim(),
        'apellido_materno': _apMaternoCtrl.text.trim(),
        'correo': _empleadoActual['correo'] ?? '',
        'telefono': _telefonoCtrl.text.trim(),
        'direccion': _direccionCtrl.text.trim(),
        'tipo_salud':
            _saludEdicion ?? _empleadoActual['tipo_salud'] ?? 'Fonasa',
        'afp': _afpSeleccionada ?? _empleadoActual['afp'] ?? 'AFP Capital',
        'cargo': _cargoCtrl.text.trim(),
        'tipo_contrato':
            _tipoContratoEdicion ??
            _empleadoActual['tipo_contrato'] ??
            'Indefinido',
        'fecha_ingreso': _fechaIngresoEdicion != null
            ? _fechaIngresoEdicion!.toIso8601String().split('T')[0]
            : _empleadoActual['fecha_ingreso'] ?? '',
        'sueldo_base':
            int.tryParse(_sueldoCtrl.text.replaceAll('.', '').trim()) ??
            _empleadoActual['sueldo_base'] ??
            _salarioMinimo,
        'jornada_semanal_horas':
            double.tryParse(
              _jornadaSemanalCtrl.text.trim().replaceAll(',', '.'),
            ) ??
            _empleadoActual['jornada_semanal_horas'] ??
            44.0,
        'discapacidad': _discapacidadCtrl.text.trim(),
        if (_fechaNacimientoEdicion != null)
          'fecha_nacimiento': _fechaNacimientoEdicion!.toIso8601String().split(
            'T',
          )[0],
      };
      final response = await http.put(
        Uri.parse('$_apiUrlFichaAdmin/empleados/$idEmple'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exitoEdicion = data['success'] == true;
        _mensajeEdicion = _exitoEdicion
            ? 'Datos actualizados correctamente'
            : data['mensaje'] ?? 'Error';
        if (_exitoEdicion) {
          // Refleja de inmediato en la previsualizacion lo que se
          // acaba de guardar, sin esperar a recargar toda la pantalla.
          _empleadoActual = {
            ..._empleadoActual,
            ...body,
            'nombres': [
              body['primer_nombre'],
              body['segundo_nombre'],
            ].where((s) => (s ?? '').toString().trim().isNotEmpty).join(' '),
            'apellidos': [
              body['apellido_paterno'],
              body['apellido_materno'],
            ].where((s) => (s ?? '').toString().trim().isNotEmpty).join(' '),
          };
        }
      });
      if (_exitoEdicion) {
        await Future.delayed(const Duration(seconds: 1));
        _cerrarFormulario();
      }
    } catch (_) {
      setState(() {
        _exitoEdicion = false;
        _mensajeEdicion = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _guardandoEdicion = false);
    }
  }

  // ── Restablecer contraseña (reemplaza "olvidé mi contraseña" sin correo) ──
  Future<void> _restablecerContrasena() async {
    final nombre =
        '${_empleadoActual['nombres'] ?? ''} ${_empleadoActual['apellidos'] ?? ''}'
            .trim();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restablecer contraseña'),
        content: Text(
          'Se generará una contraseña temporal para $nombre y se desbloqueará '
          'su cuenta. La contraseña actual dejará de funcionar y el trabajador '
          'deberá elegir una nueva al ingresar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .post(
            Uri.parse('$_apiUrlFichaAdmin/admin/restablecer-contrasena'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'persona_id': _empleadoActual['id_empleado']}),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(r.body);
      if (!mounted) return;
      if (data['success'] == true) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Contraseña temporal generada'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Correo: ${data['correo']}'),
                const SizedBox(height: 12),
                const Text('Contraseña temporal:'),
                SelectableText(
                  '${data['contrasena_temporal']}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Entrégasela al trabajador ahora: no volverá a mostrarse.',
                  style: TextStyle(fontSize: 12.5),
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['mensaje'] ?? 'No se pudo restablecer'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo conectar al servidor'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _empleadoActual;
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: Text(
          '${e['nombres'] ?? ''} ${e['apellidos'] ?? ''}',
          style: const TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Restablecer contraseña',
            icon: const Icon(Icons.lock_reset),
            onPressed: _restablecerContrasena,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Datos del empleado (solo lectura) ──────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Datos del Trabajador',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                        ),
                      ),
                      const Divider(height: 20),
                      _FilaDato(
                        label: 'Nombre',
                        valor: '${e['nombres'] ?? ''} ${e['apellidos'] ?? ''}',
                      ),
                      _FilaDato(label: 'RUT', valor: e['rut'] ?? '—'),
                      _FilaDato(label: 'Cargo', valor: e['cargo'] ?? '—'),
                      _FilaDato(label: 'Correo', valor: e['correo'] ?? '—'),
                      _FilaDato(label: 'Teléfono', valor: e['telefono'] ?? '—'),
                      _FilaDato(
                        label: 'Dirección',
                        valor: e['direccion'] ?? '—',
                      ),
                      _FilaDato(label: 'Salud', valor: e['tipo_salud'] ?? '—'),
                      _FilaDato(
                        label: 'Contrato',
                        valor: e['tipo_contrato'] ?? '—',
                      ),
                      _FilaDato(
                        label: 'Turno',
                        valor:
                            '${e['turno'] ?? 'Turno Fijo'} · ${e['turno_horario'] ?? 'Horario a definir contractualmente'}',
                      ),
                      _FilaDato(
                        label: 'Sueldo base',
                        valor: e['sueldo_base'] != null
                            ? '\$${formatearMiles(e['sueldo_base'])}'
                            : '—',
                      ),
                      _FilaDato(
                        label: 'Ingreso',
                        valor: e['fecha_ingreso'] ?? '—',
                      ),
                      _FilaDato(
                        label: 'Meses en la clínica',
                        valor:
                            '$_mesesClinica meses (${_mesesClinica ~/ 12} años)',
                      ),
                      const SizedBox(height: 16),

                      // Boton ingresar informacion
                      if (!_formularioVisible)
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            onPressed: _abrirFormulario,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text(
                              'Ingresar información al usuario',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              side: const BorderSide(color: AppColors.navy),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),

                      // Formulario desplegable
                      if (_formularioVisible) ...[
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Editar Información',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.keyboard_arrow_up,
                                color: AppColors.textoSecundario,
                              ),
                              onPressed: _cerrarFormulario,
                              tooltip: 'Cerrar formulario',
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Nombres
                        Row(
                          children: [
                            Expanded(
                              child: _CampoEdicion(
                                label: 'Primer nombre *',
                                controller: _primerNombreCtrl,
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Obligatorio';
                                  }
                                  if (v.length < 2 || v.length > 30) {
                                    return 'Entre 2 y 30 caracteres';
                                  }
                                  if (!RegExp(
                                    r"^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ]+$",
                                  ).hasMatch(v)) {
                                    return 'Solo letras';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _CampoEdicion(
                                label: 'Segundo nombre',
                                controller: _segundoNombreCtrl,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _CampoEdicion(
                                label: 'Apellido paterno *',
                                controller: _apPaternoCtrl,
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Obligatorio';
                                  }
                                  if (v.length < 2 || v.length > 30) {
                                    return 'Entre 2 y 30 caracteres';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _CampoEdicion(
                                label: 'Apellido materno *',
                                controller: _apMaternoCtrl,
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Obligatorio';
                                  }
                                  if (v.length < 2 || v.length > 30) {
                                    return 'Entre 2 y 30 caracteres';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Contacto
                        _CampoEdicion(
                          label: 'Teléfono (+56 9 XXXX XXXX)',
                          controller: _telefonoCtrl,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 12),
                        _CampoEdicion(
                          label: 'Dirección',
                          controller: _direccionCtrl,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),

                        // Cargo y sueldo
                        _CampoEdicion(label: 'Cargo *', controller: _cargoCtrl),
                        const SizedBox(height: 12),
                        _CampoEdicion(
                          label: 'Sueldo base (CLP) *',
                          controller: _sueldoCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [_MilesFormatter()],
                        ),
                        const SizedBox(height: 12),
                        _CampoEdicion(
                          label: 'Horas semanales (jornada) *',
                          controller: _jornadaSemanalCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Salud
                        DropdownButtonFormField<String>(
                          initialValue: _saludEdicion,
                          decoration: _dropDeco('Institución de salud'),
                          items: _institucionesSalud
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _saludEdicion = v),
                        ),
                        const SizedBox(height: 12),

                        // Tipo contrato
                        DropdownButtonFormField<String>(
                          initialValue: _tipoContratoEdicion,
                          decoration: _dropDeco('Tipo de contrato'),
                          items: _tiposContrato
                              .map(
                                (t) =>
                                    DropdownMenuItem(value: t, child: Text(t)),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _tipoContratoEdicion = v),
                        ),
                        const SizedBox(height: 12),

                        // Fecha ingreso
                        _SelectorFechaEdicion(
                          label: 'Fecha de ingreso',
                          fecha: _fechaIngresoEdicion,
                          onTap: () async {
                            final f = await showDatePicker(
                              context: context,
                              initialDate:
                                  _fechaIngresoEdicion ?? DateTime.now(),
                              firstDate: DateTime(1990),
                              lastDate: DateTime.now(),
                              builder: (ctx, child) => Theme(
                                data: Theme.of(ctx).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppColors.navy,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (f != null) {
                              setState(() => _fechaIngresoEdicion = f);
                            }
                          },
                        ),
                        const SizedBox(height: 12),

                        // Fecha nacimiento
                        _SelectorFechaEdicion(
                          label: 'Fecha de nacimiento (opcional)',
                          fecha: _fechaNacimientoEdicion,
                          onTap: () async {
                            final hoy = DateTime.now();
                            final limite = DateTime(
                              hoy.year - 18,
                              hoy.month,
                              hoy.day,
                            );
                            final f = await showDatePicker(
                              context: context,
                              initialDate: _fechaNacimientoEdicion ?? limite,
                              firstDate: DateTime(hoy.year - 70),
                              lastDate: limite,
                              builder: (ctx, child) => Theme(
                                data: Theme.of(ctx).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppColors.navy,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (f != null) {
                              setState(() => _fechaNacimientoEdicion = f);
                            }
                          },
                        ),
                        if (_fechaNacimientoEdicion != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Edad: ${_calcularEdad()} años',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.tealTexto,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),

                        // Discapacidad
                        _CampoEdicion(
                          label:
                              'Información discapacidad (Ley 20.422) — opcional',
                          controller: _discapacidadCtrl,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 20),

                        // Mensaje edicion
                        if (_mensajeEdicion.isNotEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: _exitoEdicion
                                  ? Colors.green[50]
                                  : Colors.red[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _exitoEdicion
                                    ? Colors.green[200]!
                                    : Colors.red[200]!,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _exitoEdicion
                                      ? Icons.check_circle_outline
                                      : Icons.error_outline,
                                  color: _exitoEdicion
                                      ? Colors.green
                                      : Colors.red,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _mensajeEdicion,
                                    style: TextStyle(
                                      color: _exitoEdicion
                                          ? Colors.green
                                          : Colors.red,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Botones
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: _guardandoEdicion
                                      ? null
                                      : _guardarEdicion,
                                  icon: _guardandoEdicion
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.save_outlined),
                                  label: Text(
                                    _guardandoEdicion
                                        ? 'Guardando...'
                                        : 'Guardar Cambios',
                                    style: const TextStyle(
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
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              height: 48,
                              child: OutlinedButton(
                                onPressed: _cerrarFormulario,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textoSecundario,
                                  side: const BorderSide(
                                    color: AppColors.borde,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text('Cancelar'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Documentos del perfil ───────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Documentos',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      if (!_cargandoDocumentos && _documentos.isNotEmpty) ...[
                        Builder(
                          builder: (context) {
                            final tipos =
                                _documentos
                                    .map(
                                      (d) =>
                                          d['tipo_documento'] as String? ??
                                          'Otro',
                                    )
                                    .toSet()
                                    .toList()
                                  ..sort();
                            if (tipos.length <= 1) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    label: const Text('Todos'),
                                    selected: _filtroTipoDocumento == null,
                                    onSelected: (_) => setState(
                                      () => _filtroTipoDocumento = null,
                                    ),
                                    selectedColor: AppColors.navy,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _filtroTipoDocumento == null
                                          ? Colors.white
                                          : AppColors.textoEtiqueta,
                                    ),
                                  ),
                                  ...tipos.map(
                                    (t) => ChoiceChip(
                                      label: Text(t),
                                      selected: _filtroTipoDocumento == t,
                                      onSelected: (_) => setState(
                                        () => _filtroTipoDocumento = t,
                                      ),
                                      selectedColor: AppColors.navy,
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _filtroTipoDocumento == t
                                            ? Colors.white
                                            : AppColors.textoEtiqueta,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        Builder(
                          builder: (context) {
                            final periodos =
                                _documentos
                                    .map(
                                      (d) => _periodoDesdeFechaCarga(
                                        d['fecha_carga'],
                                      ),
                                    )
                                    .whereType<String>()
                                    .toSet()
                                    .toList()
                                  ..sort((a, b) {
                                    final pa = a.split('/');
                                    final pb = b.split('/');
                                    final da = DateTime(
                                      int.parse(pa[1]),
                                      int.parse(pa[0]),
                                    );
                                    final db = DateTime(
                                      int.parse(pb[1]),
                                      int.parse(pb[0]),
                                    );
                                    return db.compareTo(da);
                                  });
                            if (periodos.length <= 1) return const SizedBox();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    label: const Text('Todos los períodos'),
                                    selected: _filtroPeriodoDocumento == null,
                                    onSelected: (_) => setState(
                                      () => _filtroPeriodoDocumento = null,
                                    ),
                                    selectedColor: AppColors.tealTexto,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _filtroPeriodoDocumento == null
                                          ? Colors.white
                                          : AppColors.textoEtiqueta,
                                    ),
                                  ),
                                  ...periodos.map(
                                    (pe) => ChoiceChip(
                                      label: Text(pe),
                                      selected: _filtroPeriodoDocumento == pe,
                                      onSelected: (_) => setState(
                                        () => _filtroPeriodoDocumento = pe,
                                      ),
                                      selectedColor: AppColors.tealTexto,
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _filtroPeriodoDocumento == pe
                                            ? Colors.white
                                            : AppColors.textoEtiqueta,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                      if (_cargandoDocumentos)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_documentos.isEmpty)
                        const Text(
                          'Este trabajador aún no tiene documentos guardados.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.placeholder,
                          ),
                        )
                      else if (_documentos
                          .where(
                            (d) =>
                                (_filtroTipoDocumento == null ||
                                    d['tipo_documento'] ==
                                        _filtroTipoDocumento) &&
                                (_filtroPeriodoDocumento == null ||
                                    _periodoDesdeFechaCarga(d['fecha_carga']) ==
                                        _filtroPeriodoDocumento),
                          )
                          .isEmpty)
                        const Text(
                          'No hay documentos de este tipo para este trabajador.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.placeholder,
                          ),
                        )
                      else
                        ..._documentos
                            .where(
                              (d) =>
                                  (_filtroTipoDocumento == null ||
                                      d['tipo_documento'] ==
                                          _filtroTipoDocumento) &&
                                  (_filtroPeriodoDocumento == null ||
                                      _periodoDesdeFechaCarga(
                                            d['fecha_carga'],
                                          ) ==
                                          _filtroPeriodoDocumento),
                            )
                            .map((d) {
                              final documentoId = d['documento_id'] as int;
                              final descargando =
                                  _descargandoDocumentoId == documentoId;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.campo,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.borde),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.picture_as_pdf_outlined,
                                      color: AppColors.error,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d['tipo_documento'] ?? '—',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          Text(
                                            'Cargado el ${d['fecha_carga']} · por ${d['cargado_por']}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textoSecundario,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: descargando
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.download_outlined,
                                              color: AppColors.navy,
                                            ),
                                      onPressed: descargando
                                          ? null
                                          : () => _descargarDocumento(
                                              documentoId,
                                              d['tipo_documento'] ??
                                                  'documento',
                                            ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Turno del trabajador ────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.schedule_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Turno',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      const Text(
                        'Asigna el turno de este trabajador. Si no tiene un turno rotativo, queda como Turno Fijo.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textoSecundario,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue:
                            _turnosDisponibles.any(
                              (t) => t['turno'] == _turnoSeleccionado,
                            )
                            ? _turnoSeleccionado
                            : null,
                        decoration: _dropDeco('Turno'),
                        items: _turnosDisponibles
                            .map<DropdownMenuItem<String>>(
                              (t) => DropdownMenuItem<String>(
                                value: t['turno'] as String,
                                child: Text(
                                  '${t['turno']} · ${t['horario']}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() {
                          _turnoSeleccionado = v;
                          _mensajeTurno = '';
                        }),
                      ),
                      const SizedBox(height: 14),
                      if (_mensajeTurno.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: _exitoTurno
                                ? Colors.green[50]
                                : Colors.red[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _exitoTurno
                                  ? Colors.green[200]!
                                  : Colors.red[200]!,
                            ),
                          ),
                          child: Text(
                            _mensajeTurno,
                            style: TextStyle(
                              color: _exitoTurno ? Colors.green : Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _guardandoTurno ? null : _guardarTurno,
                          icon: _guardandoTurno
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined, size: 18),
                          label: Text(
                            _guardandoTurno ? 'Guardando...' : 'Guardar Turno',
                            style: const TextStyle(fontWeight: FontWeight.bold),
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
                    ],
                  ),
                ),

                // ── Vigencia del Contrato (solo Plazo Fijo) ──
                if ((e['tipo_contrato'] ?? '') == 'Plazo Fijo')
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.event_busy_outlined,
                              color: AppColors.alerta,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Vigencia del Contrato',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        const Text(
                          'Este trabajador tiene contrato a Plazo Fijo. Registra la fecha de vencimiento para que el sistema genere alertas automáticas a 30 y 15 días del vencimiento.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textoSecundario,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (_fechaVencimientoActual != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: AppColors.alertaFondo,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Fecha de vencimiento actual: ${_fmtFecha(_fechaVencimientoActual!)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        _SelectorFechaEdicion(
                          label: 'Nueva fecha de vencimiento',
                          fecha: _fechaVencimientoNueva,
                          onTap: () async {
                            DateTime? fechaIngresoContrato;
                            final fi = e['fecha_ingreso'];
                            if (fi != null) {
                              final p = (fi as String).split('/');
                              if (p.length == 3) {
                                fechaIngresoContrato = DateTime(
                                  int.parse(p[2]),
                                  int.parse(p[1]),
                                  int.parse(p[0]),
                                );
                              }
                            }
                            final primerDiaValido =
                                (fechaIngresoContrato ?? DateTime(2015)).add(
                                  const Duration(days: 1),
                                );
                            final f = await showDatePicker(
                              context: context,
                              initialDate:
                                  _fechaVencimientoNueva ??
                                  DateTime.now().add(const Duration(days: 90)),
                              firstDate: primerDiaValido,
                              lastDate: DateTime.now().add(
                                const Duration(days: 3650),
                              ),
                              builder: (ctx, child) => Theme(
                                data: Theme.of(ctx).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppColors.navy,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (f != null) {
                              setState(() => _fechaVencimientoNueva = f);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        if (_mensajeVencimiento.isNotEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: _exitoVencimiento
                                  ? Colors.green[50]
                                  : Colors.red[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _exitoVencimiento
                                    ? Colors.green[200]!
                                    : Colors.red[200]!,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _exitoVencimiento
                                      ? Icons.check_circle_outline
                                      : Icons.error_outline,
                                  color: _exitoVencimiento
                                      ? Colors.green
                                      : Colors.red,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _mensajeVencimiento,
                                    style: TextStyle(
                                      color: _exitoVencimiento
                                          ? Colors.green
                                          : Colors.red,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: _guardandoVencimiento
                                ? null
                                : _guardarFechaVencimiento,
                            icon: _guardandoVencimiento
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.event_available_outlined,
                                    size: 18,
                                  ),
                            label: Text(
                              _guardandoVencimiento
                                  ? 'Guardando...'
                                  : 'Registrar Fecha de Vencimiento',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.alerta,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // ── Cotizaciones previas ───────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.history_edu_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Cotizaciones Previas (Art. 68)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      const Text(
                        'Ingresa los meses cotizados antes de ingresar a la clínica, según certificado AFP.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _mesesCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() => _calcularMeses()),
                        decoration: InputDecoration(
                          labelText: 'Meses de cotizaciones previas *',
                          hintText: 'Ej: 48 (equivale a 4 años)',
                          helperText: 'Número entero entre 0 y 600',
                          filled: true,
                          fillColor: AppColors.campo,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.borde,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.navy,
                              width: 1.8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if ((int.tryParse(_mesesCtrl.text) ?? 0) > 0) ...[
                        _SelectorFechaEdicion(
                          label: 'Fecha de presentación del certificado *',
                          fecha: _fechaCertificado,
                          onTap: () async {
                            final hoy = DateTime.now();
                            final f = await showDatePicker(
                              context: context,
                              initialDate: _fechaCertificado ?? hoy,
                              firstDate: DateTime(1980),
                              lastDate: hoy,
                              builder: (ctx, child) => Theme(
                                data: Theme.of(ctx).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppColors.navy,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              ),
                            );
                            if (f != null) {
                              setState(() => _fechaCertificado = f);
                            }
                          },
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Los días progresivos se devengan desde el aniversario de contrato posterior o igual a esta fecha.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textoSecundario,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _cumpleProgresivos
                              ? const Color(0xFFE6FFFB)
                              : const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _cumpleProgresivos
                                ? const Color(0xFF5EEAD4)
                                : const Color(0xFFFBBF24),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: const Text(
                                    'Meses previos (máx. 120):',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    '${(int.tryParse(_mesesCtrl.text) ?? 0).clamp(0, 120)} meses',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: const Text(
                                    'Meses en la clínica:',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    '$_mesesClinica meses',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  '$_totalMeses meses',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  _cumpleProgresivos
                                      ? Icons.check_circle_outline
                                      : Icons.info_outline,
                                  color: _cumpleProgresivos
                                      ? AppColors.tealTexto
                                      : const Color(0xFFF59E0B),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _cumpleProgresivos
                                        ? 'Cumple 120 meses — tiene derecho a días progresivos (Art. 68)'
                                        : 'No cumple 120 meses aún — faltan ${120 - _totalMeses} meses',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _cumpleProgresivos
                                          ? AppColors.tealTexto
                                          : const Color(0xFFF59E0B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Certificado AFP (PDF, máx. 5 MB)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.textoEtiqueta,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildBloqueCertificado(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── AFP ───────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.account_balance_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'AFP del Trabajador',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      DropdownButtonFormField<String>(
                        initialValue: _afpSeleccionada,
                        decoration: InputDecoration(
                          labelText: 'AFP *',
                          filled: true,
                          fillColor: AppColors.campo,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.borde,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.navy,
                              width: 1.8,
                            ),
                          ),
                        ),
                        items: _afpListAdmin
                            .map(
                              (a) => DropdownMenuItem(value: a, child: Text(a)),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _afpSeleccionada = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Mensaje AFP/Cotizaciones
                if (_mensaje.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: _exito ? Colors.green[50] : Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _exito ? Colors.green[200]! : Colors.red[200]!,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _exito
                              ? Icons.check_circle_outline
                              : Icons.error_outline,
                          color: _exito ? Colors.green : Colors.red,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _mensaje,
                            style: TextStyle(
                              color: _exito ? Colors.green : Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Boton guardar AFP
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _guardando ? null : _guardar,
                    icon: _guardando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _guardando
                          ? 'Guardando...'
                          : 'Guardar AFP y Cotizaciones',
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
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // ── Asignacion de Rol ─────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.manage_accounts_outlined,
                            color: AppColors.navy,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Asignación de Rol',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.azulSuave,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Roles disponibles:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppColors.navy,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              '• Jefe: puede ver información de su área.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.navy,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '• Usuario: solo ve su propia información.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _rolSeleccionado,
                        decoration: InputDecoration(
                          labelText: 'Rol del trabajador *',
                          filled: true,
                          fillColor: AppColors.campo,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.borde,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.navy,
                              width: 1.8,
                            ),
                          ),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'usuario',
                            child: Row(
                              children: const [
                                Icon(
                                  Icons.person_outline,
                                  size: 18,
                                  color: AppColors.azul,
                                ),
                                SizedBox(width: 8),
                                Text('Usuario'),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'jefe',
                            child: Row(
                              children: const [
                                Icon(
                                  Icons.supervisor_account_outlined,
                                  size: 18,
                                  color: Color(0xFF9333EA),
                                ),
                                SizedBox(width: 8),
                                Text('Jefe'),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _rolSeleccionado = v);
                          if (v == 'jefe' && _todosLosTrabajadores.isEmpty) {
                            _cargarTodosLosTrabajadores();
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // ── Checklist de equipo (solo si el rol es Jefe) ──
                      if (_rolSeleccionado == 'jefe') ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.campo,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borde),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Equipo a cargo:',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Selecciona los trabajadores que quedarán bajo este Jefe. Quedarán asignados al mismo departamento que él.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textoSecundario,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (_cargandoTrabajadores)
                                const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                              else if (_todosLosTrabajadores.isEmpty)
                                const Text(
                                  'No hay trabajadores disponibles.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.placeholder,
                                  ),
                                )
                              else
                                Container(
                                  constraints: const BoxConstraints(
                                    maxHeight: 260,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.borde),
                                  ),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    itemCount: _todosLosTrabajadores.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(height: 1),
                                    itemBuilder: (ctx, i) {
                                      final t = _todosLosTrabajadores[i];
                                      final trabajadorId =
                                          t['trabajador_id'] as int;
                                      final esElMismo =
                                          t['persona_id'] ==
                                          widget.empleado['id_empleado'];
                                      final marcado = _equipoSeleccionado
                                          .contains(trabajadorId);
                                      return CheckboxListTile(
                                        dense: true,
                                        enabled: !esElMismo,
                                        value: marcado,
                                        onChanged: esElMismo
                                            ? null
                                            : (v) => setState(() {
                                                if (v == true) {
                                                  _equipoSeleccionado.add(
                                                    trabajadorId,
                                                  );
                                                } else {
                                                  _equipoSeleccionado.remove(
                                                    trabajadorId,
                                                  );
                                                }
                                              }),
                                        title: Text(
                                          esElMismo
                                              ? '${t['nombre']} (este trabajador)'
                                              : t['nombre'],
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        subtitle: Text(
                                          '${t['rut']} · Depto. actual: ${t['departamento_actual']}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              if (_equipoSeleccionado.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '${_equipoSeleccionado.length} trabajador(es) seleccionado(s)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.exito,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      if (_mensajeRol.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: _exitoRol
                                ? Colors.green[50]
                                : Colors.red[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _exitoRol
                                  ? Colors.green[200]!
                                  : Colors.red[200]!,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _exitoRol
                                    ? Icons.check_circle_outline
                                    : Icons.error_outline,
                                color: _exitoRol ? Colors.green : Colors.red,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _mensajeRol,
                                  style: TextStyle(
                                    color: _exitoRol
                                        ? Colors.green
                                        : Colors.red,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _guardandoRol ? null : _guardarRol,
                          icon: _guardandoRol
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.manage_accounts_outlined),
                          label: Text(
                            _guardandoRol ? 'Guardando...' : 'Guardar Rol',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.azul,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dropDeco(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.borde),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.navy, width: 1.8),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );
}

// ── Widgets auxiliares ────────────────────────────────────────

class _FilaDato extends StatelessWidget {
  final String label;
  final String valor;
  const _FilaDato({required this.label, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textoSecundario,
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.texto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Formatea un string numerico con puntos de miles (estilo chileno).
String _formatearMiles(String valor) {
  final soloDigitos = valor.replaceAll(RegExp(r'[^0-9]'), '');
  if (soloDigitos.isEmpty) return '';
  final buffer = StringBuffer();
  for (int i = 0; i < soloDigitos.length; i++) {
    final posicionDesdeDerecha = soloDigitos.length - i;
    buffer.write(soloDigitos[i]);
    if (posicionDesdeDerecha > 1 && posicionDesdeDerecha % 3 == 1) {
      buffer.write('.');
    }
  }
  return buffer.toString();
}

/// Formatea numeros con puntos de miles a medida que se escriben
/// (estilo chileno: 1.000.000), sin alterar el valor numerico real.
class _MilesFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final soloDigitos = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (soloDigitos.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final textoFormateado = _formatearMiles(soloDigitos);
    return TextEditingValue(
      text: textoFormateado,
      selection: TextSelection.collapsed(offset: textoFormateado.length),
    );
  }
}

class _CampoEdicion extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;

  const _CampoEdicion({
    required this.label,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

class _SelectorFechaEdicion extends StatelessWidget {
  final String label;
  final DateTime? fecha;
  final VoidCallback onTap;
  const _SelectorFechaEdicion({
    required this.label,
    required this.fecha,
    required this.onTap,
  });

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borde),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              color: AppColors.textoSecundario,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fecha != null ? _fmt(fecha!) : label,
                style: TextStyle(
                  fontSize: 15,
                  color: fecha != null
                      ? AppColors.texto
                      : AppColors.placeholder,
                ),
              ),
            ),
            if (fecha != null)
              const Icon(
                Icons.check_circle_outline,
                color: AppColors.tealTexto,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}
