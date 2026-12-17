import 'package:aconcagua/theme/app_colors.dart';
import 'dart:convert';
import 'package:aconcagua/config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:aconcagua/utils/validadores.dart';

const String _apiUrlCambio = apiBaseUrl;

// ============================================================
// CAMBIO DE CONTRASEÑA OBLIGATORIO (primer ingreso)
// El trabajador entra con la contraseña temporal que le entregó el
// administrador y debe cambiarla antes de usar el sistema.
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
        borderSide: const BorderSide(color: AppColors.borde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.navy, width: 1.8),
      ),
      suffixIcon: IconButton(
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: AppColors.placeholder,
          size: 20,
        ),
        onPressed: alternar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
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
                      color: AppColors.texto,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Estás ingresando con una contraseña temporal. Por seguridad debes elegir una propia antes de continuar.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textoSecundario,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    initialValue: widget.correo,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Correo institucional',
                      filled: true,
                      fillColor: AppColors.fondo,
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
                      'Contraseña temporal (la que te entregaron)',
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
                    validator: (v) =>
                        validarContrasena(v, distintaDe: _actualCtrl.text),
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
                        color: AppColors.errorFondo,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.errorBorde),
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
                        backgroundColor: AppColors.navy,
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
