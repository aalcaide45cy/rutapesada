# Ruta Pesada — prototipo

Prototipo pequeño de juego de camiones en 2D con física (Godot 4, GDScript).
Juego original: nombre, gráficos (formas simples de marcador de posición) y código propios.

## Cómo abrirlo
1. Instala **Godot 4.7** (probado también en 4.3) (versión estándar, no hace falta la .NET): https://godotengine.org/download
2. Abre Godot → **Importar** → elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** (o el botón ▶) para jugar.

## Controles (por defecto; se pueden cambiar en Esc → Opciones)
| Tecla | Acción |
|---|---|
| D / → | Acelerar |
| A / ← | Marcha atrás (en automático) / frenar |
| S / ↓ | Freno de servicio |
| Espacio | Freno de mano (modo "mantener" o "pulsar para poner/quitar", en Opciones) |
| Q / Z | Subir / bajar marcha (cambio manual) |
| M | Cambio automático ⇄ manual |
| 4 | Tracción 4x4 ⇄ 4x2 |
| G | Reductora (solo con el camión parado o casi) |
| U / J | Subir / bajar la suspensión neumática |
| H | Enganchar / soltar el remolque |
| L | Cargar 6 cajas (bajo el pórtico de CARGA) |
| Mantén E | Bascular la caja |
| F | Repostar |
| T | Enderezar el camión |
| R | Reiniciar |
| F1 | Mostrar / ocultar la leyenda de teclas |
| Esc | Menú de opciones (resolución, pantalla completa, teclas, freno de mano, volumen) |

Las opciones se guardan en `user://ajustes.cfg` (en Windows: `%APPDATA%\Godot\app_userdata\Ruta Pesada\`).

## Transmisión y motor
- Motor diésel de 6 cilindros simulado: ralentí 650 rpm, par máximo a 1300 rpm, corte a 2550 rpm.
- Caja de 6 marchas + R. En automático sube a ~2150 rpm y baja a ~1050 rpm.
- Reductora: multiplica la desmultiplicación ×2,5 (más fuerza, menos velocidad) para cuestas duras.
- 4x2 = solo eje trasero motriz; 4x4 = los dos ejes.
- Freno motor al soltar el acelerador. El freno de mano bloquea el eje trasero.

## Sonido
Todo el sonido se sintetiza en tiempo real en `scripts/engine_audio.gd` (sin archivos de audio):
pulsos del motor según las RPM, ruido según la carga, silbido de turbo, "pssst" del freno de aire y golpe al cambiar.

## Gráficos
El camión, las ruedas y el escenario están dibujados con polígonos en el propio código (arte original,
sin recursos de terceros, así que no hay licencias que respetar).

## Objetivo del prototipo
Carga las cajas, cruza las colinas sin que se caigan y vuélcalas sobre la zona amarilla de DESCARGA.
Cada caja entregada da $40; las que se caen por el camino se pierden.

## Estructura
- `scripts/main.gd` – nivel (terreno generado), zonas, cajas, dinero/combustible, HUD, cámara.
- `scripts/truck.gd` – tractora: chasis `RigidBody2D` + ruedas con suspensión (`GrooveJoint2D` + `DampedSpringJoint2D`), motor con RPM, caja de cambios, reductora, 4x4/4x2 y suspensión regulable.
- `scripts/trailer.gd` – remolque con bisagra y "pistón" (control PD) para la caja basculante, y compuerta trasera.
- `scripts/util.gd` – ayudas para crear formas y cuerpos.
- `scripts/truck_art.gd` – dibujo de las ruedas.
- `scripts/engine_audio.gd` – sonido del motor sintetizado.
- `scripts/hud_gauge.gd` – cuentarrevoluciones e indicadores.
- `scripts/settings.gd` – teclas, resolución y opciones (se guardan en disco).
- `scripts/options_menu.gd` – menú de opciones (Esc).

Todo se construye por código, así que es fácil ajustar números (par motor, rigidez de muelles, pendientes del
terreno en `height_at()`, pago por caja, etc.).

Extra para pruebas: `godot --path . -- --autopilot --log` hace un recorrido automático (cargar, conducir y descargar).
Opciones de prueba: `--awd`, `--low`, `--susp=30..64`, `--menu`.

## Resolución
El diseño base es 1280×720 (`project.godot`) y se escala solo a cualquier ventana o pantalla completa.
No cambies `viewport_width/height` en Ajustes del proyecto: para jugar en 4K usa Esc → Opciones → 3840×2160 o Pantalla completa.
