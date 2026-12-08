// Descarga y apertura de archivos (PDF, Excel) en el navegador.
//
// En web usa package:web; en otras plataformas (p. ej. al correr
// `flutter test` en la VM) usa una versión vacía para que compile.
export 'descargas_stub.dart' if (dart.library.js_interop) 'descargas_web.dart';
