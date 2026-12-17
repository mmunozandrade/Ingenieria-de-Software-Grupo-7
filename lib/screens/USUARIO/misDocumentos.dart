import 'package:aconcagua/theme/app_colors.dart';
import 'dart:convert';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/utils/descargas.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../auth/session_service.dart';

const String _apiUrlMisDocumentos = apiBaseUrl;

/// Pantalla del USUARIO (Mis Documentos): genera un certificado de
/// antiguedad de forma autonoma, y ve/descarga el historial de sus
/// propios documentos guardados (finiquito, horas extras, etc.).
class MisDocumentosScreen extends StatefulWidget {
  const MisDocumentosScreen({super.key});

  @override
  State<MisDocumentosScreen> createState() => _MisDocumentosScreenState();
}

class _MisDocumentosScreenState extends State<MisDocumentosScreen> {
  List<dynamic> _documentos = [];
  bool _cargando = true;
  bool _generandoCertificado = false;
  int? _descargandoId;
  String _mensaje = '';
  bool _exito = false;

  @override
  void initState() {
    super.initState();
    _cargarDocumentos();
  }

  Future<void> _cargarDocumentos() async {
    setState(() => _cargando = true);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse('$_apiUrlMisDocumentos/usuario/mis-documentos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      if (data['success'] == true && mounted) {
        setState(() => _documentos = data['documentos'] ?? []);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _generarCertificado() async {
    setState(() {
      _generandoCertificado = true;
      _mensaje = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.post(
        Uri.parse(
          '$_apiUrlMisDocumentos/usuario/generar-certificado-antiguedad',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      setState(() {
        _exito = data['success'] == true;
        _mensaje =
            data['mensaje'] ??
            (_exito
                ? 'Certificado generado'
                : 'Error al generar el certificado');
      });
      if (_exito) {
        await _cargarDocumentos();
        if (data['documento_id'] != null) {
          await _descargarDocumento(
            data['documento_id'],
            'Certificado de Antigüedad',
          );
        }
      }
    } catch (_) {
      setState(() {
        _exito = false;
        _mensaje = 'No se pudo conectar al servidor';
      });
    } finally {
      setState(() => _generandoCertificado = false);
    }
  }

  Future<void> _descargarDocumento(
    int documentoId,
    String tipoDocumento,
  ) async {
    setState(() => _descargandoId = documentoId);
    try {
      final token = await SessionService.obtenerToken();
      final response = await http.get(
        Uri.parse(
          '$_apiUrlMisDocumentos/usuario/mis-documentos/$documentoId/descargar',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200 &&
          response.headers['content-type']?.contains('json') != true) {
        descargarArchivo(
          response.bodyBytes,
          '${tipoDocumento.toLowerCase().replaceAll(' ', '_')}_$documentoId.pdf',
        );
      } else if (mounted) {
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
      if (mounted) setState(() => _descargandoId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.tealTexto,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Mis Documentos',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                            Icons.verified_outlined,
                            color: AppColors.tealTexto,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Certificado de Antigüedad',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Genera un certificado en PDF que acredita tu paso por la Clínica Aconcagua, con un código de verificación único. Se descarga automáticamente al generarlo.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textoSecundario,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_mensaje.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: _exito ? Colors.green[50] : Colors.red[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _exito
                                  ? Colors.green[200]!
                                  : Colors.red[200]!,
                            ),
                          ),
                          child: Text(
                            _mensaje,
                            style: TextStyle(
                              color: _exito ? Colors.green : Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _generandoCertificado
                              ? null
                              : _generarCertificado,
                          icon: _generandoCertificado
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _generandoCertificado
                                ? 'Generando...'
                                : 'Generar Certificado de Antigüedad',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.tealTexto,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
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
                        'Historial de documentos',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                        ),
                      ),
                      const Divider(height: 20),
                      if (_cargando)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else if (_documentos.isEmpty)
                        const Text(
                          'Aún no tienes documentos guardados.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.placeholder,
                          ),
                        )
                      else
                        ..._documentos.map((d) {
                          final documentoId = d['documento_id'] as int;
                          final descargando = _descargandoId == documentoId;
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
                                        'Generado el ${d['fecha_carga']}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textoSecundario,
                                        ),
                                      ),
                                      if (d['codigo_verificacion'] != null)
                                        Text(
                                          'Código: ${d['codigo_verificacion']}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.placeholder,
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
                                          d['tipo_documento'] ?? 'documento',
                                        ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
