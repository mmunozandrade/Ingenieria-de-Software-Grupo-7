---
name: marca-aconcagua
description: Reglas de identidad visual del Centro Clínico Aconcagua para la plataforma de RR. HH. (Flutter). Úsala siempre que crees o cambies una pantalla, componente, color, texto visible, ícono o logo de esta app, o cuando revises que algo sea coherente con la marca. Tiene prioridad sobre paletas o fuentes genéricas (incluida la skill brand-guidelines, que es la marca de Anthropic y no aplica aquí).
---

# Marca Centro Clínico Aconcagua

Identidad, jerarquía y límites para que toda la plataforma se vea como una sola. Fuente de los colores: el sitio oficial accaconcagua.cl. Público: personal de la clínica de 30 a 50 años, a menudo con poco tiempo entre turnos.

## 1. Reglas que no se rompen

1. **Nada de colores escritos a mano.** Todo color sale de `AppColors` (`lib/theme/app_colors.dart`). Si falta uno, se agrega ahí con su contraste medido y una prueba en `test/iso25010/usabilidad_eficiencia_test.dart`.
2. **Contraste AA (4,5 : 1) en todo texto**, también sobre el fondo celeste. `teal` y `aqua` no se usan para texto; para texto turquesa va `tealTexto`.
3. **El color nunca va solo.** Los estados (éxito, error, alerta, bloqueada) llevan ícono y texto.
4. **Un solo bloque de color fuerte por pantalla**: el saludo en `navy` del panel o el panel de marca del inicio de sesión. Las demás superficies son blancas sobre el fondo celeste.
5. **Logo oficial, sin fondo** (`assets/marca/logo_aconcagua.png`), siempre sobre blanco o celeste claro. **Nunca sobre `navy`**: la "a" azul y los edificios pierden contraste. Sobre fondos oscuros va el isotipo como marca de agua (opacidad 0,13–0,16), no el logo.
6. **Textos en oración** ("Crear trabajador"). Nada en mayúsculas sostenidas, nada de flechas → en botones y nada de emojis como íconos (se usan Material Icons outlined).
7. **Sin degradados ni efectos de vidrio.**

## 2. Colores

| Token | Hex | Uso |
|---|---|---|
| `azul` | #0072C0 | Acción principal, enlaces, selección |
| `azulHover` | #005B99 | Mouse encima o presionado |
| `azulSuave` | #E8F2FA | Fondo de lo seleccionado, cuadros de íconos |
| `navy` | #142B48 | Títulos, barras, saludo |
| `tealTexto` | #087C73 | Texto turquesa (bienvenida, éxito suave) |
| `teal` / `aqua` | #008D85 / #00AB9E | Solo íconos, viñetas y borde de foco |
| `fondo` | #EDF4F9 | Fondo de todas las pantallas |
| `superficie` | #FFFFFF | Tarjetas, barras, menús, paneles |
| `borde` | #DCE8EE | Bordes y separadores |
| `texto` / `textoEtiqueta` / `textoSecundario` | #183149 / #2C4560 / #536B7D | Texto principal, etiquetas, apoyo |
| `exito` / `error` / `alerta` / `info` (+ `…Fondo`) | | Estados, siempre con ícono |

## 3. Tipografía

**Nunito Sans** (incluida en `assets/fuentes`, licencia OFL). Es redondeada como el logotipo. Mínimos: texto 16 px, apoyo 14 px, nunca menos de 13 px. Títulos de pantalla 28 px/800, de sección 19–20 px/800, saludo 30 px/800. Interlineado de 1,5 en el texto corrido. Todo debe funcionar con "Texto grande" (+15 %): usa `MediaQuery.textScalerOf(context)` y no fijes altos que corten el texto.

## 4. Forma de la marca

La "a" del logo es redonda con **una esquina recta abajo a la derecha**: `AppTheme.formaMarca(r)`. Se usa **solo** en cuadros de íconos de módulos e indicadores, avatares y el saludo. El resto de los radios: campos y botones 12, tarjetas 16, diálogos 20, chips en píldora.

## 5. Jerarquía de una pantalla interna

1. Barra blanca (tema `appBarTheme`) con título azul marino. No le pongas `backgroundColor` propio.
2. Título de la pantalla (28 px) y una línea que explique para qué sirve.
3. Indicadores o resumen, si los hay (`TarjetaIndicador` / `FilaIndicadores`).
4. Búsqueda y filtros (chips).
5. Contenido en tarjetas blancas de radio 16 con borde `borde`.
6. En pantallas de 1200 px o más con listas, usa **lista + panel de detalle** (como en Personas) en vez de navegar a otra pantalla.

Contenido con ancho máximo de 1100 px; márgenes de 32 px en escritorio y 16 px en celular.

## 6. Interacción

- **Botones:** de 48 px de alto o más. La acción principal va en `FilledButton` (azul), la secundaria en `OutlinedButton` y la terciaria en `TextButton`. Una sola acción principal por bloque.
- **Estados:** hover → azul oscuro y elevación suave (200–250 ms); foco con teclado → borde `aqua` de 3 px; deshabilitado → gris.
- **Tarjetas clicables:** al pasar el mouse se elevan 2 px, el borde se pone azul y la flecha avanza.
- **Animaciones:** si `MediaQuery.disableAnimationsOf(context)` es verdadero, la duración es 0.
- **Acciones irreversibles** (restablecer clave, desactivar, borrar): diálogo de confirmación que nombre la acción en el botón ("Restablecer contraseña", no "Aceptar").
- **Montos:** siempre con `formatearMiles` (`$1.250.000`). Fechas como DD/MM/AAAA.

## 7. Voz

Tuteo cercano y claro, como hablaría RR. HH. a un colega. Mensajes de error que digan qué pasó y qué hacer ("No se pudo conectar al servidor. Revisa tu conexión e inténtalo de nuevo"). Sin tecnicismos ni códigos.

## 8. Datos personales

En ejemplos, pruebas y capturas usa **solo datos ficticios** (RUT de ejemplo: 12.345.678-5). Nunca RUT, nombres, sueldos ni direcciones reales en el código, que es público.

## 9. Antes de entregar

- `flutter analyze` sin avisos y `flutter test` en verde (incluye contraste y áreas táctiles).
- Revisar la pantalla a 390 px y a 1440 px, y con "Texto grande" activado.
- Ningún `Color(0x…)` nuevo fuera de `app_colors.dart`.
