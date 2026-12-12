// Configuración central de la app.
//
// La URL de la API se puede cambiar al compilar/ejecutar sin tocar el código:
//   flutter run -d chrome --dart-define=API_URL=http://127.0.0.1:8001
// Si no se define, usa el backend local en el puerto 8000.
const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8000',
);
