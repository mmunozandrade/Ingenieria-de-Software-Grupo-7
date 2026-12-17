// Configuración central de la app.
//
// La URL de la API se puede cambiar al compilar/ejecutar sin tocar el código:
//   flutter run -d chrome --dart-define=API_URL=http://127.0.0.1:8001
// Si no se define, usa el backend local en el puerto 8000.
const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

// Modo demostración: si se compila con --dart-define=DEMO_CLAVE=<clave>, el
// login muestra las cuentas ficticias de prueba (base de demostración, sin
// datos reales). En la versión de la clínica no se define y no aparece nada.
const String claveDemo = String.fromEnvironment('DEMO_CLAVE');
const bool modoDemo = claveDemo != '';
