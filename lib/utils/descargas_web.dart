import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

String _crearUrl(Uint8List bytes, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  return web.URL.createObjectURL(blob);
}

/// Descarga [bytes] como un archivo llamado [nombreArchivo].
void descargarArchivo(
  Uint8List bytes,
  String nombreArchivo, {
  String tipo = 'application/octet-stream',
}) {
  final url = _crearUrl(bytes, tipo);
  web.HTMLAnchorElement()
    ..href = url
    ..download = nombreArchivo
    ..click();
  web.URL.revokeObjectURL(url);
}

/// Abre [bytes] en una pestaña nueva del navegador.
void abrirEnNuevaPestana(
  Uint8List bytes, {
  String tipo = 'application/pdf',
  String destino = '_blank',
  Duration liberarDespues = const Duration(seconds: 5),
}) {
  final url = _crearUrl(bytes, tipo);
  web.window.open(url, destino);
  Future.delayed(liberarDespues, () => web.URL.revokeObjectURL(url));
}
