import 'dart:typed_data';

/// Descarga [bytes] como un archivo llamado [nombreArchivo].
void descargarArchivo(
  Uint8List bytes,
  String nombreArchivo, {
  String tipo = 'application/octet-stream',
}) {}

/// Abre [bytes] en una pestaña nueva del navegador.
void abrirEnNuevaPestana(
  Uint8List bytes, {
  String tipo = 'application/pdf',
  String destino = '_blank',
  Duration liberarDespues = const Duration(seconds: 5),
}) {}
