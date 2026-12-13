import 'dart:async';
import 'dart:convert';

import 'package:aconcagua/auth/session_service.dart';
import 'package:aconcagua/config.dart';
import 'package:aconcagua/screens/USUARIO/miDesgloseLiquidacion.dart';
import 'package:aconcagua/theme/app_colors.dart';
import 'package:aconcagua/utils/descargas.dart';
import 'package:aconcagua/widgets/indicadores.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const String _apiUrlDesc = apiBaseUrl;

const List<String> _nombresMes = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

/// "Mis liquidaciones": lista de las liquidaciones publicadas al trabajador,
/// con filtro por año y mes, vista previa y descarga del PDF, código de
/// verificación y acceso al desglose de cada mes.
class DescargaLiquidacion extends StatefulWidget {
  const DescargaLiquidacion({super.key});

  @override
  State<DescargaLiquidacion> createState() => _DescargaLiquidacionState();
}

class _Liq {
  final int id;
  final String nombreArchivo;
  final int anio;
  final int mes;
  final double tamanoKb;
  final String subida;
  final String codigo;
  final bool disponible;
  _Liq({
    required this.id,
    required this.nombreArchivo,
    required this.anio,
    required this.mes,
    required this.tamanoKb,
    required this.subida,
    required this.codigo,
    required this.disponible,
  });

  /// Lee el año y mes de 'periodo_codigo' (AAAAMM) o, si no viene, del texto
  /// "Octubre 2026" / "10/2026". Antes solo se aceptaba "MM/AAAA" y el filtro
  /// por mes/año hacía desaparecer todas las liquidaciones.
  static _Liq? desde(Map<String, dynamic> m) {
    int? anio, mes;
    final cod = (m['periodo_codigo'] ?? '').toString();
    if (cod.length == 6) {
      anio = int.tryParse(cod.substring(0, 4));
      mes = int.tryParse(cod.substring(4));
    }
    if (anio == null || mes == null) {
      final txt = (m['periodo'] ?? '').toString();
      final barra = txt.split('/');
      if (barra.length == 2) {
        mes = int.tryParse(barra[0]);
        anio = int.tryParse(barra[1]);
      } else {
        final partes = txt.split(' ');
        if (partes.length == 2) {
          final i = _nombresMes.indexWhere(
            (n) => n.toLowerCase() == partes[0].toLowerCase(),
          );
          if (i >= 0) mes = i + 1;
          anio = int.tryParse(partes[1]);
        }
      }
    }
    if (anio == null || mes == null || mes < 1 || mes > 12) return null;
    return _Liq(
      id: (m['id'] ?? 0) as int,
      nombreArchivo: (m['nombre_archivo'] ?? 'liquidacion.pdf').toString(),
      anio: anio,
      mes: mes,
      tamanoKb: ((m['tamano_kb'] ?? 0) as num).toDouble(),
      subida: (m['fecha_subida'] ?? '—').toString(),
      codigo: (m['codigo_verificacion'] ?? '—').toString(),
      disponible: m['disponible'] != false,
    );
  }
}

class _DescargaLiquidacionState extends State<DescargaLiquidacion> {
  String _nombre = '';
  String _rut = '';
  String _cargo = '';
  List<_Liq> _liquidaciones = [];
  bool _cargando = true;
  String _error = '';
  int? _ocupadoId;
  int _filtroAnio = 0; // 0 = todos
  int _filtroMes = 0; // 0 = todos

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final token = await SessionService.obtenerToken();
      final h = {'Authorization': 'Bearer $token'};
      final r = await Future.wait([
        http.get(Uri.parse('$_apiUrlDesc/mi-ficha'), headers: h),
        http.get(Uri.parse('$_apiUrlDesc/mis-liquidaciones'), headers: h),
      ]).timeout(const Duration(seconds: 20));
      final ficha = jsonDecode(r[0].body);
      final liq = jsonDecode(r[1].body);
      if (!mounted) return;
      if (ficha['success'] == true) {
        _nombre = (ficha['nombre_completo'] ?? '').toString();
        _rut = (ficha['rut'] ?? '').toString();
        _cargo = (ficha['cargo'] ?? '').toString();
      }
      if (liq['success'] == true) {
        final lista = <_Liq>[];
        for (final m in (liq['liquidaciones'] as List? ?? [])) {
          final l = _Liq.desde(Map<String, dynamic>.from(m as Map));
          if (l != null) lista.add(l);
        }
        // Más nueva primero (el servidor ya las ordena; se asegura aquí).
        lista.sort((a, b) => (b.anio * 100 + b.mes) - (a.anio * 100 + a.mes));
        setState(() => _liquidaciones = lista);
      } else {
        setState(
          () => _error =
              (liq['mensaje'] ?? 'No se pudieron cargar tus liquidaciones')
                  .toString(),
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _error = 'El servidor tardó demasiado en responder.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo conectar al servidor.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  // ── Filtros ────────────────────────────────────────────────
  List<int> get _anios {
    final s = <int>{DateTime.now().year, ..._liquidaciones.map((l) => l.anio)};
    return s.toList()..sort((a, b) => b.compareTo(a));
  }

  List<_Liq> get _filtradas => _liquidaciones
      .where(
        (l) =>
            (_filtroAnio == 0 || l.anio == _filtroAnio) &&
            (_filtroMes == 0 || l.mes == _filtroMes),
      )
      .toList();

  // ── Acciones ───────────────────────────────────────────────
  void _aviso(String texto, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: ok ? AppColors.exito : AppColors.error,
      ),
    );
  }

  Future<Uint8List?> _traerPdf(_Liq l) async {
    if (!l.disponible) {
      _aviso('Esta liquidación no está disponible por el momento.', ok: false);
      return null;
    }
    setState(() => _ocupadoId = l.id);
    try {
      final token = await SessionService.obtenerToken();
      final r = await http
          .get(
            Uri.parse('$_apiUrlDesc/descargar-liquidacion/${l.id}'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 30));
      if (r.statusCode == 403 || r.statusCode == 404) {
        _aviso(
          'Esta liquidación no está disponible por el momento.',
          ok: false,
        );
        return null;
      }
      if (r.statusCode != 200 ||
          r.headers['content-type']?.contains('application/pdf') != true) {
        _aviso(
          'No se pudo obtener la liquidación. Intenta más tarde.',
          ok: false,
        );
        return null;
      }
      return r.bodyBytes;
    } catch (_) {
      _aviso('No se pudo conectar al servidor. Intenta más tarde.', ok: false);
      return null;
    } finally {
      if (mounted) setState(() => _ocupadoId = null);
    }
  }

  Future<void> _ver(_Liq l) async {
    final bytes = await _traerPdf(l);
    if (bytes == null) return;
    abrirEnNuevaPestana(bytes);
    _aviso('${l.nombreArchivo} abierta en una pestaña nueva');
  }

  Future<void> _descargar(_Liq l) async {
    final bytes = await _traerPdf(l);
    if (bytes == null) return;
    descargarArchivo(bytes, l.nombreArchivo, tipo: 'application/pdf');
    _aviso('${l.nombreArchivo} descargada');
  }

  Future<void> _copiar(String codigo) async {
    await Clipboard.setData(ClipboardData(text: codigo));
    _aviso('Código copiado');
  }

  // ── Interfaz ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Mis liquidaciones',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargar,
          ),
        ],
      ),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _error.isNotEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvisoPanel(
                      texto: _error,
                      icono: Icons.cloud_off_outlined,
                      color: AppColors.error,
                      fondo: AppColors.errorFondo,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _cargar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : _contenido(),
    );
  }

  Widget _contenido() {
    final filtradas = _filtradas;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_nombre.isNotEmpty) _perfil(),
            const SizedBox(height: 16),
            if (_liquidaciones.isEmpty)
              _vacio()
            else ...[
              _filtros(filtradas.length),
              const SizedBox(height: 16),
              if (filtradas.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No hay liquidaciones con ese filtro.',
                      style: TextStyle(color: AppColors.textoSecundario),
                    ),
                  ),
                )
              else
                ..._agrupadas(filtradas),
            ],
          ],
        ),
      ),
    );
  }

  Widget _perfil() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.superficie,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.borde),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: AppColors.navy.withValues(alpha: 0.1),
          child: Text(
            _nombre.trim().isEmpty ? '?' : _nombre.trim()[0].toUpperCase(),
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _nombre,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.texto,
                ),
              ),
              Text(
                'RUT $_rut${_cargo.isEmpty ? '' : ' · $_cargo'}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textoSecundario,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _vacio() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: const [
        Icon(
          Icons.description_outlined,
          size: 56,
          color: AppColors.placeholder,
        ),
        SizedBox(height: 12),
        Text(
          'Aún no tienes liquidaciones publicadas',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.texto,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Cuando Recursos Humanos publique una, la verás aquí.',
          style: TextStyle(color: AppColors.textoSecundario),
        ),
      ],
    ),
  );

  Widget _filtros(int cantidad) => Wrap(
    spacing: 12,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SizedBox(
        width: 150,
        child: DropdownButtonFormField<int>(
          initialValue: _filtroAnio,
          isDense: true,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Año'),
          items: [
            const DropdownMenuItem(value: 0, child: Text('Todos')),
            for (final a in _anios)
              DropdownMenuItem(value: a, child: Text('$a')),
          ],
          onChanged: (v) => setState(() => _filtroAnio = v ?? 0),
        ),
      ),
      SizedBox(
        width: 190,
        child: DropdownButtonFormField<int>(
          initialValue: _filtroMes,
          isDense: true,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Mes'),
          items: [
            const DropdownMenuItem(value: 0, child: Text('Todos')),
            for (var i = 0; i < 12; i++)
              DropdownMenuItem(value: i + 1, child: Text(_nombresMes[i])),
          ],
          onChanged: (v) => setState(() => _filtroMes = v ?? 0),
        ),
      ),
      if (_filtroAnio != 0 || _filtroMes != 0)
        TextButton.icon(
          onPressed: () => setState(() {
            _filtroAnio = 0;
            _filtroMes = 0;
          }),
          icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
          label: const Text('Quitar filtros'),
        ),
      Text(
        '$cantidad ${cantidad == 1 ? 'liquidación' : 'liquidaciones'}',
        style: const TextStyle(
          color: AppColors.textoSecundario,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  List<Widget> _agrupadas(List<_Liq> lista) {
    final out = <Widget>[];
    int? anio;
    for (final l in lista) {
      if (l.anio != anio) {
        anio = l.anio;
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Semantics(
              header: true,
              child: Text(
                '$anio',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textoEtiqueta,
                ),
              ),
            ),
          ),
        );
      }
      out.add(_tarjeta(l));
    }
    return out;
  }

  Widget _tarjeta(_Liq l) {
    final ocupado = _ocupadoId == l.id;
    return Semantics(
      container: true,
      label:
          'Liquidación de ${_nombresMes[l.mes - 1]} ${l.anio}${l.disponible ? '' : ', no disponible'}',
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.superficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.description_outlined,
                    color: AppColors.tealTexto,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_nombresMes[l.mes - 1]} ${l.anio}',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.texto,
                        ),
                      ),
                      Text(
                        'Publicada el ${l.subida} · ${l.tamanoKb} KB',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!l.disponible)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.alertaFondo,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.block, size: 15, color: AppColors.alerta),
                        SizedBox(width: 4),
                        Text(
                          'No disponible',
                          style: TextStyle(
                            color: AppColors.alerta,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 16,
                  color: AppColors.textoSecundario,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Código de verificación: ${l.codigo}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textoEtiqueta,
                    ),
                  ),
                ),
                if (l.codigo != '—')
                  IconButton(
                    tooltip: 'Copiar código',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    onPressed: () => _copiar(l.codigo),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: ocupado || !l.disponible
                      ? null
                      : () => _descargar(l),
                  icon: ocupado
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_outlined),
                  label: const Text('Descargar'),
                ),
                OutlinedButton.icon(
                  onPressed: ocupado || !l.disponible ? null : () => _ver(l),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Ver'),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MiDesgloseLiquidacionScreen(
                        mesInicial: l.mes,
                        anioInicial: l.anio,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Ver desglose'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
