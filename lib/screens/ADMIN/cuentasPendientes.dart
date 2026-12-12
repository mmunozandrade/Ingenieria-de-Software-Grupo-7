import 'dart:convert';
import 'package:aconcagua/config.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';

const String _apiUrlPend = apiBaseUrl;
const int _salarioMinimoPend = 553553;

const List<String> _afpListPend = [
  'AFP Capital',
  'AFP Cuprum',
  'AFP Habitat',
  'AFP PlanVital',
  'AFP ProVida',
  'AFP Modelo',
  'AFP Uno',
];
const List<String> _tiposContratoPend = [
  'Indefinido',
  'Plazo Fijo',
  'Por obra',
  'Honorario',
];
const List<String> _institucionesPend = ['Fonasa', 'Isapre'];

class CuentasPendientes extends StatefulWidget {
  const CuentasPendientes({super.key});

  @override
  State<CuentasPendientes> createState() => _CuentasPendientesState();
}

class _CuentasPendientesState extends State<CuentasPendientes> {
  List<Map<String, dynamic>> _cuentas = [];
  bool _cargando = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _cargarCuentas();
  }

  Future<void> _cargarCuentas() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlPend/admin/cuentas-pendientes'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        final requiereCodigo = data['requiere_codigo'] == true;
        setState(
          () => _cuentas = List<Map<String, dynamic>>.from(
            data['cuentas'] ?? [],
          ).map((c) => {...c, 'requiere_codigo': requiereCodigo}).toList(),
        );
      } else {
        setState(() => _error = data['mensaje'] ?? 'Error al cargar');
      }
    } catch (_) {
      setState(() => _error = 'No se pudo conectar al servidor');
    } finally {
      setState(() => _cargando = false);
    }
  }

  void _abrirFormulario(Map<String, dynamic> cuenta) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FormularioCompletarCuenta(cuenta: cuenta),
      ),
    ).then((_) => _cargarCuentas());
  }

  // Crear trabajador nuevo: el administrador crea la ficha y la cuenta.
  void _abrirFormularioNuevo() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const _FormularioCompletarCuenta(cuenta: {'modo_nuevo': true}),
      ),
    ).then((_) => _cargarCuentas());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirFormularioNuevo,
        backgroundColor: const Color(0xFF001E42),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text(
          'Crear trabajador nuevo',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      appBar: AppBar(
        backgroundColor: const Color(0xFF001E42),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Cuentas Pendientes',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _cargarCuentas,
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

          return _cargando
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF001E42)),
                )
              : _error.isNotEmpty
              ? Center(
                  child: Text(
                    _error,
                    style: const TextStyle(color: Colors.red),
                  ),
                )
              : Column(
                  children: [
                    // Banner informativo
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: paddingHorizontal,
                        vertical: 16,
                      ),
                      color: const Color(0xFFFFFBEB),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Color(0xFFD97706),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _cuentas.isEmpty
                                  ? 'Para crear la cuenta de un trabajador usa «Crear trabajador nuevo»: completa su ficha, su correo institucional y su contraseña inicial (los 6 primeros dígitos de su RUT), y luego avísale que ya puede ingresar.'
                                  : _cuentas.any(
                                      (c) => c['requiere_codigo'] == true,
                                    )
                                  ? 'Solicitudes de cuenta enviadas por los trabajadores. Pide al trabajador su código de 6 dígitos, ingrésalo junto a sus datos y crea la cuenta; si no reconoces la solicitud, elimínala. Las solicitudes vencen a los 3 días.'
                                  : 'Estas cuentas fueron creadas por los trabajadores pero aún no tienen datos personales completos. Completa su información para que puedan usar el sistema.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Lista
                    Expanded(
                      child: _cuentas.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline,
                                    size: 56,
                                    color: Color(0xFF0D9488),
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No hay cuentas pendientes',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'No hay solicitudes de cuenta por revisar',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _cuentas.length,
                              itemBuilder: (context, index) {
                                final c = _cuentas[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.03,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      // Avatar
                                      CircleAvatar(
                                        radius: 22,
                                        backgroundColor: const Color(
                                          0xFFFEF3C7,
                                        ),
                                        child: const Icon(
                                          Icons.person_outline,
                                          color: Color(0xFFD97706),
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 14),

                                      // Info
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c['correo'] ?? '—',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFFEF3C7,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          20,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    c['requiere_codigo'] == true
                                                        ? 'Solicitud pendiente'
                                                        : 'Sin datos personales',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Color(0xFF92400E),
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  c['requiere_codigo'] == true
                                                      ? 'Enviada: ${c['fecha_solicitud'] ?? '—'}'
                                                      : 'Rol: ${c['rol'] ?? '—'}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Boton
                                      ElevatedButton.icon(
                                        onPressed: () => _abrirFormulario(c),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          c['requiere_codigo'] == true
                                              ? 'Revisar'
                                              : 'Completar',
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF001E42,
                                          ),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
        },
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
// FORMULARIO COMPLETAR CUENTA
// ══════════════════════════════════════════════════════════════
class _FormularioCompletarCuenta extends StatefulWidget {
  final Map<String, dynamic> cuenta;
  const _FormularioCompletarCuenta({required this.cuenta});

  @override
  State<_FormularioCompletarCuenta> createState() =>
      _FormularioCompletarCuentaState();
}

class _FormularioCompletarCuentaState
    extends State<_FormularioCompletarCuenta> {
  final _formKey = GlobalKey<FormState>();

  final _rutCtrl = TextEditingController();
  final _primerNombreCtrl = TextEditingController();
  final _segundoNombreCtrl = TextEditingController();
  final _apPaternoCtrl = TextEditingController();
  final _apMaternoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController(text: '+56 9 ');
  final _direccionCtrl = TextEditingController();
  final _cargoCtrl = TextEditingController();
  final _sueldoCtrl = TextEditingController();
  final _discapacidadCtrl = TextEditingController();
  final _codigoCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();

  bool get _requiereCodigo => widget.cuenta['requiere_codigo'] == true;
  // Modo 'Crear trabajador nuevo': aun no existe cuenta, se pide el correo.
  bool get _esNuevo => widget.cuenta['modo_nuevo'] == true;

  String? _salud;
  String? _afp;
  String? _tipoContrato;
  DateTime? _fechaIngreso;
  DateTime? _fechaNacimiento;

  bool _guardando = false;
  String _mensaje = '';
  bool _exito = false;

  @override
  void dispose() {
    _rutCtrl.dispose();
    _primerNombreCtrl.dispose();
    _segundoNombreCtrl.dispose();
    _apPaternoCtrl.dispose();
    _apMaternoCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    _cargoCtrl.dispose();
    _sueldoCtrl.dispose();
    _discapacidadCtrl.dispose();
    _codigoCtrl.dispose();
    _correoCtrl.dispose();
    super.dispose();
  }

  bool _validarRut(String rut) {
    final limpio = rut.replaceAll('.', '').replaceAll('-', '').toUpperCase();
    if (limpio.length < 2) return false;
    final dv = limpio[limpio.length - 1];
    final cuerpo = limpio.substring(0, limpio.length - 1);
    if (!RegExp(r'^\d+$').hasMatch(cuerpo)) return false;
    int suma = 0, mult = 2;
    for (int i = cuerpo.length - 1; i >= 0; i--) {
      suma += int.parse(cuerpo[i]) * mult;
      mult++;
      if (mult > 7) mult = 2;
    }
    final resto = suma % 11;
    String dvEsperado;
    if (resto == 0) {
      dvEsperado = '0';
    } else if (resto == 1) {
      dvEsperado = 'K';
    } else {
      dvEsperado = (11 - resto).toString();
    }
    return dv == dvEsperado;
  }

  int? _calcularEdad() {
    if (_fechaNacimiento == null) return null;
    final hoy = DateTime.now();
    int edad = hoy.year - _fechaNacimiento!.year;
    if (hoy.month < _fechaNacimiento!.month ||
        (hoy.month == _fechaNacimiento!.month &&
            hoy.day < _fechaNacimiento!.day)) {
      edad--;
    }
    return edad;
  }

  Future<void> _eliminarSolicitud() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar solicitud'),
        content: Text(
          '¿Eliminar la solicitud de ${widget.cuenta['correo']}? '
          'Usa esta opción si nadie te avisó de esta solicitud. '
          'El correo quedará libre para registrarse nuevamente y la acción '
          'quedará en el registro de auditoría.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    setState(() {
      _guardando = true;
      _mensaje = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.post(
        Uri.parse('$_apiUrlPend/admin/rechazar-cuenta'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'cuenta_id': widget.cuenta['cuenta_id']}),
      );
      final data = jsonDecode(response.body);
      final ok = data['success'] == true;
      setState(() {
        _exito = ok;
        _mensaje = ok
            ? 'Solicitud eliminada correctamente'
            : (data['mensaje'] ?? 'Error');
      });
      if (ok) {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) Navigator.pop(context);
      }
    } catch (_) {
      setState(() {
        _exito = false;
        _mensaje = 'No se pudo conectar al servidor';
      });
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_requiereCodigo &&
        !RegExp(r'^\d{6}$').hasMatch(_codigoCtrl.text.trim())) {
      setState(() {
        _exito = false;
        _mensaje =
            'Ingresa el código de 6 dígitos que te entregó el trabajador';
      });
      return;
    }
    if (_fechaIngreso == null) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes seleccionar la fecha de ingreso';
      });
      return;
    }
    if (_salud == null && _tipoContrato != 'Honorario') {
      setState(() {
        _exito = false;
        _mensaje = 'Debes seleccionar la institución de salud';
      });
      return;
    }
    if (_afp == null && _tipoContrato != 'Honorario') {
      setState(() {
        _exito = false;
        _mensaje = 'Debes seleccionar la AFP';
      });
      return;
    }
    if (_tipoContrato == null) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes seleccionar el tipo de contrato';
      });
      return;
    }
    if (_tipoContrato != 'Honorario' && _cargoCtrl.text.trim().isEmpty) {
      setState(() {
        _exito = false;
        _mensaje = 'Debes ingresar el cargo';
      });
      return;
    }

    if (_esNuevo) {
      final limpio = _rutCtrl.text
          .replaceAll('.', '')
          .replaceAll('-', '')
          .toUpperCase();
      // Sin el digito verificador (ultimo caracter) deben quedar al menos 6.
      if (limpio.length < 7) {
        setState(() {
          _exito = false;
          _mensaje =
              'El RUT tiene menos de 6 dígitos y no se puede generar la contraseña inicial';
        });
        return;
      }
    }

    setState(() {
      _guardando = true;
      _mensaje = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final body = {
        if (_esNuevo)
          'correo_institucional': _correoCtrl.text.trim()
        else
          'cuenta_id': widget.cuenta['cuenta_id'],
        if (_requiereCodigo) 'codigo': _codigoCtrl.text.trim(),
        'rut': _rutCtrl.text.trim().toUpperCase(),
        'primer_nombre': _primerNombreCtrl.text.trim(),
        'segundo_nombre': _segundoNombreCtrl.text.trim(),
        'apellido_paterno': _apPaternoCtrl.text.trim(),
        'apellido_materno': _apMaternoCtrl.text.trim(),
        'telefono': _telefonoCtrl.text.trim(),
        'direccion': _direccionCtrl.text.trim(),
        'tipo_salud': _tipoContrato == 'Honorario' ? null : _salud!,
        'afp': _tipoContrato == 'Honorario' ? null : _afp!,
        'cargo': _tipoContrato == 'Honorario' ? null : _cargoCtrl.text.trim(),
        'tipo_contrato': _tipoContrato!,
        'fecha_ingreso': _fechaIngreso!.toIso8601String().split('T')[0],
        'sueldo_base': _tipoContrato == 'Honorario'
            ? null
            : int.parse(_sueldoCtrl.text.trim()),
        'discapacidad': _discapacidadCtrl.text.trim(),
        if (_fechaNacimiento != null)
          'fecha_nacimiento': _fechaNacimiento!.toIso8601String().split('T')[0],
      };

      final response = await http.post(
        Uri.parse(
          _esNuevo
              ? '$_apiUrlPend/admin/crear-trabajador'
              : '$_apiUrlPend/admin/completar-cuenta',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exito = data['success'] == true;
        _mensaje = _exito
            ? (_esNuevo
                  ? 'Trabajador creado correctamente'
                  : _requiereCodigo
                  ? 'Cuenta creada y habilitada correctamente'
                  : 'Datos completados correctamente')
            : data['mensaje'] ?? 'Error';
      });

      if (_exito && _esNuevo) {
        // El administrador debe avisarle al trabajador sus datos de ingreso.
        if (mounted) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('Trabajador creado'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Avisa al trabajador que ya puede ingresar con estos datos:',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Correo institucional',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  SelectableText(
                    '${data['correo'] ?? _correoCtrl.text.trim()}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Contraseña inicial',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  SelectableText(
                    '${data['contrasena_inicial'] ?? ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      letterSpacing: 3,
                    ),
                  ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF001E42),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Entendido'),
                ),
              ],
            ),
          );
        }
        if (mounted) Navigator.pop(context);
      } else if (_exito) {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) Navigator.pop(context);
      }
    } catch (_) {
      setState(() {
        _exito = false;
        _mensaje = 'No se pudo conectar al servidor';
      });
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF001E42),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          _esNuevo
              ? 'Crear trabajador nuevo'
              : 'Completar: ${widget.cuenta['correo'] ?? ''}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Banner correo / campo correo (modo nuevo)
                  if (_esNuevo) ...[
                    _Campo(
                      label: 'Correo institucional *',
                      hint: 'usuario@accaconcagua.cl',
                      controller: _correoCtrl,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) return 'El correo es obligatorio';
                        if (t.length > 100) return 'Máximo 100 caracteres';
                        if (!RegExp(
                          r'^[a-zA-Z0-9.\-]+@accaconcagua\.cl$',
                        ).hasMatch(t)) {
                          return 'Debe ser un correo @accaconcagua.cl';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            color: Color(0xFF2563EB),
                            size: 18,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'La contraseña inicial serán los 6 primeros dígitos del RUT, sin puntos ni guion (por ejemplo, 18.679.609-8 → 186796). Al terminar se te mostrará para que se la informes al trabajador.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF1E3A8A),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.email_outlined,
                            color: Color(0xFF2563EB),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Completando datos para: ${widget.cuenta['correo']}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF1E3A8A),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (_requiereCodigo) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Solicitud enviada el ${widget.cuenta['fecha_solicitud'] ?? '—'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Código de la solicitud',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Pídeselo al trabajador en persona o por teléfono. '
                            'Solo ingresa el código si el trabajador confirmó '
                            'que envió esta solicitud.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _Campo(
                            label: 'Código de 6 dígitos *',
                            hint: 'Ej: 123456',
                            controller: _codigoCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'El código es obligatorio';
                              }
                              if (!RegExp(r'^\d{6}$').hasMatch(v.trim())) {
                                return 'Debe tener exactamente 6 dígitos';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  // ── SECCION 1: IDENTIFICACION ───────────
                  _SecTitulo(
                    numero: '1',
                    titulo: 'Identificación',
                    icono: Icons.badge_outlined,
                  ),
                  const SizedBox(height: 16),

                  _Campo(
                    label: 'RUT *',
                    hint: 'Ej: 18.679.609-8',
                    controller: _rutCtrl,
                    inputFormatters: [_RutMayusculaFormatter()],
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'El RUT es obligatorio';
                      }
                      if (!RegExp(
                        r'^\d{1,2}\.\d{3}\.\d{3}-[\dkK]$',
                      ).hasMatch(v)) {
                        return 'Formato inválido. Use xx.xxx.xxx-x';
                      }
                      if (!_validarRut(v)) {
                        return 'El dígito verificador no es válido';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _Campo(
                          label: 'Primer nombre *',
                          hint: 'Ej: Matías',
                          controller: _primerNombreCtrl,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Obligatorio';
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
                        child: _Campo(
                          label: 'Segundo nombre',
                          hint: 'Opcional',
                          controller: _segundoNombreCtrl,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _Campo(
                          label: 'Apellido paterno *',
                          hint: 'Ej: González',
                          controller: _apPaternoCtrl,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Obligatorio';
                            if (v.length < 2 || v.length > 30) {
                              return 'Entre 2 y 30 caracteres';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Campo(
                          label: 'Apellido materno *',
                          hint: 'Ej: Pérez',
                          controller: _apMaternoCtrl,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Obligatorio';
                            if (v.length < 2 || v.length > 30) {
                              return 'Entre 2 y 30 caracteres';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── SECCION 2: CONTACTO ─────────────────
                  _SecTitulo(
                    numero: '2',
                    titulo: 'Contacto',
                    icono: Icons.contact_phone_outlined,
                  ),
                  const SizedBox(height: 16),

                  _Campo(
                    label: 'Teléfono',
                    hint: '+56 9 8765 4321',
                    controller: _telefonoCtrl,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  _Campo(
                    label: 'Dirección',
                    hint: 'Av. Los Andes 1234',
                    controller: _direccionCtrl,
                    maxLines: 2,
                    validator: (v) {
                      if (v != null && v.isNotEmpty && v.length < 10) {
                        return 'Mínimo 10 caracteres';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // ── SECCION 3: PREVISION ────────────────
                  _SecTitulo(
                    numero: '3',
                    titulo: 'Previsión',
                    icono: Icons.health_and_safety_outlined,
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: _tipoContrato == 'Honorario'
                            ? Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Text(
                                  'No se solicita institución de salud para contrato Honorario: no cotiza salud a través de la clínica.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF1E40AF),
                                    height: 1.3,
                                  ),
                                ),
                              )
                            : _DropDown(
                                label: 'Institución de salud *',
                                value: _salud,
                                items: _institucionesPend,
                                onChanged: (v) => setState(() => _salud = v),
                                validator: (v) =>
                                    v == null ? 'Selecciona una opción' : null,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _tipoContrato == 'Honorario'
                            ? Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Text(
                                  'No se solicita AFP para contrato Honorario: no cotiza previsión a través de la clínica.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF1E40AF),
                                    height: 1.3,
                                  ),
                                ),
                              )
                            : _DropDown(
                                label: 'AFP *',
                                value: _afp,
                                items: _afpListPend,
                                onChanged: (v) => setState(() => _afp = v),
                                validator: (v) =>
                                    v == null ? 'Selecciona una opción' : null,
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── SECCION 4: CONTRACTUAL ──────────────
                  _SecTitulo(
                    numero: '4',
                    titulo: 'Información Contractual',
                    icono: Icons.work_outline,
                  ),
                  const SizedBox(height: 16),

                  if (_tipoContrato == 'Honorario')
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Color(0xFF1D4ED8),
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No se solicita cargo para contrato Honorario: presta servicios puntuales por boleta, sin un cargo formal dentro de la clínica.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF1E40AF),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _Campo(
                      label: 'Cargo *',
                      hint: 'Ej: Técnico en Informática',
                      controller: _cargoCtrl,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Obligatorio';
                        if (v.length < 2 || v.length > 100) {
                          return 'Entre 2 y 100 caracteres';
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 12),

                  _DropDown(
                    label: 'Tipo de contrato *',
                    value: _tipoContrato,
                    items: _tiposContratoPend,
                    onChanged: (v) => setState(() {
                      _tipoContrato = v;
                      if (v == 'Honorario') _sueldoCtrl.clear();
                    }),
                    validator: (v) =>
                        v == null ? 'Selecciona una opción' : null,
                  ),
                  const SizedBox(height: 12),

                  // Fecha ingreso
                  _SelectorFecha(
                    label: 'Fecha de ingreso *',
                    fecha: _fechaIngreso,
                    onTap: () async {
                      final f = await showDatePicker(
                        context: context,
                        initialDate: _fechaIngreso ?? DateTime.now(),
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now(),
                        builder: (ctx, child) => Theme(
                          data: Theme.of(ctx).copyWith(
                            colorScheme: const ColorScheme.light(
                              primary: Color(0xFF001E42),
                              onPrimary: Colors.white,
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (f != null) setState(() => _fechaIngreso = f);
                    },
                  ),
                  const SizedBox(height: 12),

                  if (_tipoContrato == 'Honorario')
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Color(0xFF1D4ED8),
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No se solicita sueldo base para contrato Honorario: este tipo de trabajador no tiene sueldo fijo, bonos ni descuentos previsionales — se paga por boleta, usando su propio cálculo de honorarios (monto bruto menos retención de impuesto).',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF1E40AF),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _Campo(
                      label: 'Sueldo base (CLP) *',
                      hint: 'Ej: 553553',
                      controller: _sueldoCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Obligatorio';
                        final n = int.tryParse(v);
                        if (n == null) return 'Debe ser un número entero';
                        if (n < _salarioMinimoPend) {
                          return 'No puede ser inferior al salario mínimo (\$$_salarioMinimoPend)';
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 24),

                  // ── SECCION 5: OPCIONALES ───────────────
                  _SecTitulo(
                    numero: '5',
                    titulo: 'Información Opcional',
                    icono: Icons.info_outline,
                  ),
                  const SizedBox(height: 16),

                  _SelectorFecha(
                    label: 'Fecha de nacimiento (opcional)',
                    fecha: _fechaNacimiento,
                    onTap: () async {
                      final hoy = DateTime.now();
                      final limite = DateTime(
                        hoy.year - 18,
                        hoy.month,
                        hoy.day,
                      );
                      final f = await showDatePicker(
                        context: context,
                        initialDate: _fechaNacimiento ?? limite,
                        firstDate: DateTime(hoy.year - 70),
                        lastDate: limite,
                        builder: (ctx, child) => Theme(
                          data: Theme.of(ctx).copyWith(
                            colorScheme: const ColorScheme.light(
                              primary: Color(0xFF001E42),
                              onPrimary: Colors.white,
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (f != null) setState(() => _fechaNacimiento = f);
                    },
                  ),
                  if (_fechaNacimiento != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Edad: ${_calcularEdad()} años',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF0D9488),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  _Campo(
                    label: 'Información discapacidad (Ley 20.422)',
                    hint: 'Opcional',
                    controller: _discapacidadCtrl,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),

                  // Mensaje
                  if (_mensaje.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: _exito ? Colors.green[50] : Colors.red[50],
                        borderRadius: BorderRadius.circular(10),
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
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _mensaje,
                              style: TextStyle(
                                color: _exito
                                    ? Colors.green[800]
                                    : Colors.red[800],
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Boton guardar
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
                          : const Icon(Icons.person_add_outlined),
                      label: Text(
                        _guardando
                            ? 'Guardando...'
                            : (_esNuevo
                                  ? 'Crear trabajador'
                                  : _requiereCodigo
                                  ? 'Crear cuenta'
                                  : 'Completar Datos'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF001E42),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  if (_requiereCodigo) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _guardando ? null : _eliminarSolicitud,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text(
                          'Eliminar solicitud',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Widgets auxiliares ────────────────────────────────────────

class _SecTitulo extends StatelessWidget {
  final String numero, titulo;
  final IconData icono;
  const _SecTitulo({
    required this.numero,
    required this.titulo,
    required this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: Color(0xFF001E42),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              numero,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Icon(icono, color: const Color(0xFF001E42), size: 20),
        const SizedBox(width: 8),
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Color(0xFF001E42),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Divider(color: Color(0xFFCBD5E1))),
      ],
    );
  }
}

// Pasa a mayúscula lo que se escribe en el RUT (así la "k" queda "K").
class _RutMayusculaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

class _Campo extends StatelessWidget {
  final String label, hint;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;

  const _Campo({
    required this.label,
    required this.controller,
    this.hint = '',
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
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF001E42), width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

class _DropDown extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> items;
  final void Function(String?) onChanged;
  final String? Function(String?)? validator;

  const _DropDown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF001E42), width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      items: items
          .map((e) => DropdownMenuItem(value: e, child: Text(e)))
          .toList(),
    );
  }
}

class _SelectorFecha extends StatelessWidget {
  final String label;
  final DateTime? fecha;
  final VoidCallback onTap;
  const _SelectorFecha({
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
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              color: Color(0xFF64748B),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                fecha != null ? _fmt(fecha!) : label,
                style: TextStyle(
                  fontSize: 15,
                  color: fecha != null
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF94A3B8),
                ),
              ),
            ),
            if (fecha != null)
              const Icon(
                Icons.check_circle_outline,
                color: Color(0xFF0D9488),
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}
