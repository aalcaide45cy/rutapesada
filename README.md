# Ruta Pesada — prototipo

Prototipo pequeño de juego de camiones en 2D con física (Godot 4, GDScript).
Juego original: nombre, gráficos (formas simples de marcador de posición) y código propios.

## Cómo abrirlo
1. Instala **Godot 4.7** (probado también en 4.3) (versión estándar, no hace falta la .NET): https://godotengine.org/download
2. Abre Godot → **Importar** → elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** (o el botón ▶) para jugar.

## Controles (por defecto; se cambian en Esc → Opciones)

**Motor y conducción**

| Tecla | Acción |
|---|---|
| K | Contacto / arrancar / parar motor |
| D / → | Acelerar |
| S / ↓ | Freno de servicio |
| A / ← | Freno (también) |
| Espacio | Freno de mano |
| V | Freno motor / retarder (0-3) |

**Cambio y tracción**

| Tecla | Acción |
|---|---|
| Q | Subir marcha · selector N→D |
| Z | Bajar marcha · selector D→N→R |
| N | Punto muerto |
| M | Cambio automático / manual |
| 4 | Tracción 4x4 / 4x2 |
| 5 | Bloqueo de diferencial |
| G | Reductora (parado) |

**Crucero**

| Tecla | Acción |
|---|---|
| C | Control de crucero |
| + | Crucero +5 km/h |
| - | Crucero −5 km/h |
| 9 | Limitador 90 km/h |

**Suspensión neumática**

| Tecla | Acción |
|---|---|
| U | Subir suspensión (mantener) |
| J | Bajar suspensión (mantener) |
| I | Suspensión baja / normal / alta |

**Luces y accesorios**

| Tecla | Acción |
|---|---|
| O | Luces: posición → cruce → apagar |
| B | Luces largas |
| , | Intermitente izquierdo |
| . | Intermitente derecho |
| X | Luces de emergencia |
| 7 | Rotativo |
| Y | Claxon (mantener) |
| P | Bocina de aire (mantener) |
| W | Limpiaparabrisas |

**Remolque y carga**

| Tecla | Acción |
|---|---|
| H | Enganchar / soltar remolque |
| L | Cargar cajas |
| E | Bascular (mantener) |
| F | Repostar / reparar (gasolinera) |

**Otros**

| Tecla | Acción |
|---|---|
| T | Enderezar camión |
| R | Reiniciar |
| F1 | Mostrar / ocultar leyenda |
| Esc | Menú de opciones |

**Para empezar:** el camión está aparcado con el motor apagado. Pulsa **K** (contacto; espera a que se apague el
testigo PRECAL.), **K** otra vez (arranca), espera a que los calderines pasen de 4,5 bar, suelta el freno de mano
(**Espacio**), mete **D** con **Q** y acelera con **D**.

## Transmisión y motor
- Diésel de 6 cilindros: ralentí 650 rpm, par máximo de 1000 a 1500 rpm, zona roja 2100, corte 2300.
- 8 marchas (saltos de ~1,3) + R. En 8ª, 85 km/h son unas 1250 rpm. Punto muerto (N) de verdad: con N puedes subir de vueltas sin moverte.
- Cambio automatizado (selector R/N/D con Q y Z) o manual (Q/Z marcha a marcha). En automático cambia antes si aceleras poco.
- Reductora ×2,5, 4x2 (solo eje trasero) o 4x4, y bloqueo de diferencial (si una rueda patina con el diferencial abierto se pierde fuerza).
- Freno motor + retarder de 3 posiciones (V). Los frenos de servicio se calientan en bajadas largas y pierden eficacia.
- Frenos por rueda: parado, el freno bloquea la rueda. El remolque frena con el camión y, suelto, queda frenado.

## Sistemas
- Calderines de aire (dos circuitos): se cargan con el motor; aviso por debajo de 5,5 bar y freno de muelle automático por debajo de 4,5.
- Temperatura del motor, presión de aceite, batería (24 V), gasóleo y AdBlue (sin AdBlue el motor pierde potencia).
- Tacógrafo: 4 h 30 min de conducción máxima y pausa de 45 min (1 segundo = 1 minuto de juego). Multa si te pasas.
- Crucero (C, +/-) y limitador de 90 km/h (9).
- Peso por eje y del remolque en la pantalla del salpicadero.
- Averías por maltrato: motor recalentado o sin aceite, embrague quemado, frenos sobrecalentados, diferencial bloqueado a velocidad. Se reparan en la gasolinera (F).
- Luces: posición/gálibo, cruce, largas, intermitentes, emergencia, rotativo, freno y marcha atrás. Las del remolque solo funcionan enganchado.
- Día y noche (un día dura 24 minutos), lluvia con menos agarre y limpiaparabrisas.
- Enganche: el remolque suelto se apoya en sus patas a la altura de la quinta rueda; recula despacio contra él y engancha solo (o pulsa H cerca).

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
Opciones de prueba: `--awd`, `--low`, `--susp=30..64`, `--menu`, `--hora=22`, `--lluvia`, `--luces`, `--flow` (prueba de arranque y re-enganche).

## Resolución
El diseño base es 1280×720 (`project.godot`) y se escala solo a cualquier ventana o pantalla completa.
No cambies `viewport_width/height` en Ajustes del proyecto: para jugar en 4K usa Esc → Opciones → 3840×2160 o Pantalla completa.
