import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias de lectura de cada persona (se guardan en su navegador).
///
/// "Texto grande" aumenta 15 % todo el texto de la plataforma. Pensado para
/// quienes leen con más comodidad un tamaño mayor (público de 30 a 50 años).
abstract final class PreferenciasLectura {
  static const String _clave = 'pref_texto_grande';
  static const double escalaGrande = 1.15;

  static final ValueNotifier<bool> textoGrande = ValueNotifier<bool>(false);

  static Future<void> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      textoGrande.value = prefs.getBool(_clave) ?? false;
    } catch (_) {
      textoGrande.value = false;
    }
  }

  static Future<void> cambiar(bool grande) async {
    textoGrande.value = grande;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_clave, grande);
    } catch (_) {
      // Si el navegador no permite guardar, el cambio dura esta visita.
    }
  }

  static TextScaler get escala =>
      TextScaler.linear(textoGrande.value ? escalaGrande : 1.0);
}
