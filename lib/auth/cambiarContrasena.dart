import 'dart:convert';
import 'package:aconcagua/config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String _apiUrlCambio = apiBaseUrl;

// ============================================================
// CAMBIO DE CONTRASEÑA OBLIGATORIO (primer ingreso)
// El trabajador entra con la contraseña inicial (6 primeros dígitos
// de su RUT) y debe cambiarla antes de usar el sistema.
// ============================================================
class CambiarContrasenaPage extends StatefulWidget {
  final String correo;
  final String token;
  final Future<void> Function() onCambiada;

  const CambiarContrasenaPage({
    super.key,
    required this.correo,
    required this.token,
    required this.onCambiada,
  });

  @override
  State<CambiarContrasenaPage> createState() => _CambiarContrasenaPageState();
}

class _CambiarContrasenaPageState extends State<CambiarContrasenaPage> {
  final _formKey = GlobalKey<FormState>();
  final _actualCtrl = TextEditingController();
  final _nuevaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();

  bool _verActual = false;
  bool _verNueva = false;
  bool _verConfirmar = false;
  bool _guardando = false;
  String _error = '';

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = '';
    });
    try {
      final response = await http.post(
        Uri.parse('$_apiUrlCambio/cambiar-contrasena'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'contrasena_actual': _actualCtrl.text,
          'contrasena_nueva': _nuevaCtrl.text,
        }),
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contraseña actualizada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
        await widget.onCambiada();
      } else {
        setState(() => _error = data['mensaje'] ?? 'No se pudo cambiar');
      }
    } catch (_) {
      setState(() => _error = 'No se pudo conectar al servidor');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  InputDecoration _decoracion(
    String label,
    bool visible,
    VoidCallback alternar,
  ) {
    return InputDecoration(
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
      suffixIcon: IconButton(
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: const Color(0xFF94A3B8),
          size: 20,
        ),
        onPressed: alternar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF001E42),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Cambiar contraseña',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Elige tu nueva contraseña',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Estás ingresando con la contraseña inicial. Por seguridad debes cambiarla antes de continuar.',
                    style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    initialValue: widget.correo,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Correo institucional',
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _actualCtrl,
                    obscureText: !_verActual,
                    decoration: _decoracion(
                      'Contraseña actual (la inicial)',
                      _verActual,
                      () => setState(() => _verActual = !_verActual),
                    ),
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Ingresa tu contraseña actual'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nuevaCtrl,
                    obscureText: !_verNueva,
                    decoration: _decoracion(
                      'Nueva contraseña',
                      _verNueva,
                      () => setState(() => _verNueva = !_verNueva),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Obligatorio';
                      if (v.length < 8 || v.length > 64) {
                        return 'Debe tener entre 8 y 64 caracteres';
                      }
                      if (v.contains(' ')) return 'No puede contener espacios';
                      if (v == _actualCtrl.text) {
                        return 'Debe ser distinta de la actual';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmarCtrl,
                    obscureText: !_verConfirmar,
                    decoration: _decoracion(
                      'Confirmar nueva contraseña',
                      _verConfirmar,
                      () => setState(() => _verConfirmar = !_verConfirmar),
                    ),
                    validator: (v) => v != _nuevaCtrl.text
                        ? 'Las contraseñas no coinciden'
                        : null,
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Text(
                        _error,
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _guardando ? null : _guardar,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF001E42),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _guardando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Text(
                              'Confirmar cambios',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
