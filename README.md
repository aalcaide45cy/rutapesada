# Ruta Pesada

Juego de camiones en 2D con física (Godot 4, GDScript). Juego original: nombre, gráficos y código propios.

## El juego
- **Pantalla de carga → título → menú principal** (Continuar, Nueva partida, Cargar, Opciones, Créditos, Salir).
- **3 ranuras de guardado** (`user://partidas/ranura_N.json`), con autoguardado al terminar un encargo,
  comprar, mejorar y salir.
- **Base**: tablón de **encargos** por zona, **concesionario** con 50 camiones en 5 clases
  (regional ligera, larga distancia, morro largo, todoterreno de obra y gran tonelaje), **garaje** (elegir y
  vender) y **taller** (reparar, 7 mejoras de 3 niveles: motor, caja, compuesto de neumáticos, suspensión,
  frenos, depósito y chasis; y **neumáticos y cadenas**).
- **6 zonas**, cada una con su firme, su rampa máxima y sus requisitos:

| Zona | Nivel | Firme | Rampa máx. | Requisitos |
|---|---|---|---|---|
| Valle Verde | 1 | asfalto | 8 % | 7 CV/t · recomendado carretera |
| Travesía del Cañón | 3 | tierra y arena | 18 % | 8 CV/t · recomendado mixto |
| Cañón Rojo | 6 | arena | 17 % | 9 CV/t · recomendado todoterreno |
| Puerto de Sierra Blanca | 8 | nieve y hielo | 14 % | 10 CV/t · obligatorio invierno o cadenas |
| Cantera del Norte | 11 | tierra | 23 % | 11 CV/t · tracción total obligatoria |
| Marismas del Lodo | 14 | barro | 13 % | 11 CV/t · tracción total y todoterreno obligatorios |

  Los CV por tonelada cuentan el peso total del conjunto (tractora + remolque de 7 t + carga), así que un encargo
  más pesado pide más motor. Además hay montículos (suspensión alta) y puentes bajos (suspensión baja).
- **Neumáticos**: carretera, mixto (M+S), todoterreno (tacos) e invierno. Cada uno tiene un agarre y una
  resistencia a la rodadura distintos en cada firme (una banda lisa se hunde en barro y arena; los tacos ruedan
  peor en asfalto), y la lluvia resta más agarre en asfalto que en tierra. Las **cadenas** (tecla 8, solo
  parado) dan mucho agarre en nieve, limitan a 40 km/h y en asfalto agarran menos.
- Dinero, experiencia y niveles; penalización por cajas perdidas, retrasos o abandonar; extra por llegar a tiempo.
- Cada camión tiene sus estadísticas reales de juego (potencia, par, marchas, peso, carga, suspensión,
  depósito, consumo, resistencia, tracción) que cambian cómo se conduce.
- **Sonido del motor sintetizado** de diésel de 6 cilindros en línea que sigue las vueltas, la carga y el turbo.
  Cada sonido va por su bus (Motor, Efectos, Ambiente, Música), así que cada control de volumen actúa solo sobre lo suyo.
- **Música de fondo** en título, menús y conduciendo (carpeta `audio/music/`, ver `LEEME.txt`); F2 cambia de tema.
- **Frenada realista**: ABS, la presión sube mientras mantienes el freno (un toque frena suave, mantener llega a ~0,6 g)
  y el remolque frena con la misma presión que la tractora. El cambio automático sale siempre en 1ª.
- **Calderines**: el compresor va con el motor; al ralentí cargan muy despacio, acelerando cargan antes.
- **Lluvia en el parabrisas**: el agua emborrona la vista y los limpias (W) la despejan; también se mueven en la cabina.
- **Guardar y cargar** desde la pausa (Esc). Si guardas a mitad de encargo, al cargar empieza otra vez desde la carga.
- La caja basculante solo funciona con el remolque enganchado y el motor en marcha (hidráulica por toma de fuerza).
- **Opciones** con pestañas: Gráficos (resolución, pantalla completa, sin bordes, VSync, límite de FPS,
  calidad de efectos, zoom), Sonido (general, motor, efectos, ambiente, música), Controles (teclas) y Juego
  (caja al empezar, dificultad).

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
| 8 | Poner / quitar cadenas (parado) |

**Crucero y limitador**

| Tecla | Acción |
|---|---|
| C | Control de crucero |
| + | Crucero (si está puesto) o limitador: un toque +1 km/h, mantenido de 5 en 5 |
| - | Crucero o limitador: un toque −1 km/h, mantenido de 5 en 5 |
| 9 | Limitador sí / no |
| 0 | Fijar el limitador al límite de la vía |
| 6 | Limitador automático: sigue solo el límite de cada tramo (lee las señales con antelación) |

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
| F | Repostar (mantener, en la gasolinera, parado, con el motor apagado y el freno de mano) |
| 1 | Reparar (gasolinera) |
| 2 | Asistencia en carretera: llega en 15 s, echa gasóleo hasta 1/4 y hace un apaño (arregla el 25 % de las averías) |

**Otros**

| Tecla | Acción |
|---|---|
| Tab | Ordenador de a bordo en la pantalla central del cuadro: resumen → viaje → consumo → conducción → motor → chasis → ruta |
| T | Enderezar camión |
| R | Reiniciar |
| F1 | Mostrar / ocultar leyenda (también la pestaña de arriba a la derecha) |
| F3 | Cuadro compacto / cuadro completo |
| F2 | Música: siguiente tema |
| Esc | Menú de opciones |

**Para empezar (conducción asistida, activada de serie):** mantén **D**. El motor arranca solo, la caja mete la D
cuando hay aire en los calderines y el freno de estacionamiento se suelta al acelerar. Las luces se encienden al
anochecer y los limpiaparabrisas cuando llueve. Se desactiva en **Esc → Opciones → Juego → Conducción asistida**.

**Mando:** gatillo derecho acelera y el izquierdo frena; A freno de mano, B bascular, X enganchar, Y cargar,
RB / LB marchas, cruceta arriba / abajo suspensión, cruceta izquierda retarder, cruceta derecha luces,
Start menú, Back contacto, clic del stick derecho repostar y clic del izquierdo claxon.

**Para empezar sin asistencia:** el camión está aparcado con el motor apagado. Pulsa **K** (contacto; espera a que se apague el
testigo PRECAL.), **K** otra vez (arranca), espera a que los calderines pasen de 4,5 bar, suelta el freno de mano
(**Espacio**), mete **D** con **Q** y acelera con **D**.

## Transmisión y motor
- Diésel de 6 cilindros con turbo: ralentí 600 rpm, par máximo de 1000 a 1400 rpm (zona verde del cuentarrevoluciones),
  el regulador empieza a cortar a 1900 y corta del todo a 2200. El turbo tarda en soplar: al pisar a fondo el empuje
  llega en ~1 s (y se ve humo más oscuro hasta que sopla).
- Caja automatizada de **12 marchas** (saltos de ~1,27) + R. 1ª llega a ~9 km/h; en 12ª, 85 km/h son ~1200 rpm.
  En automático (A) elige la marcha de salida según carga y pendiente (en llano sale en 3ª-4ª), salta marchas cuando
  va ligero, no sube de marcha en rampas donde se pararía a mitad del cambio y reduce antes si la cuesta puede con él.
  Cada cambio corta el par ~0,4 s, como en un camión de verdad. En manual (M) la pantalla aconseja subir o bajar.
- Embrague automatizado: patina al salir hasta ~9 km/h (si abusas se quema), y la inercia del motor se nota en marchas cortas.
- Ayuda de arranque en pendiente: al soltar el freno parado con marcha, lo mantiene hasta que el camión tira.
- Reductora ×2,5 para las rampas más fuertes (si te quedas clavado en 1ª, el juego te avisa), 4x2 o 4x4, bloqueo de diferencial.
- Freno motor + freno de escape/retarder (V). Frenos progresivos (el pedal tarda un poco en llegar a fondo) que
  hunden el morro al frenar; al acelerar el morro se levanta.
- Frenos por rueda: parado, el freno bloquea la rueda. El remolque frena con el camión y, suelto, queda frenado.
- Suspensión neumática autonivelante: con cualquier carga el chasis queda a la altura elegida (la válvula tarda un par
  de segundos) y la rigidez crece con la presión, así el balanceo se siente igual vacío que cargado.
  El remolque lleva su suspensión neumática conectada a la tractora y sube con ella.
- Límites con la suspensión fuera de su altura de marcha: alta máx. 45 km/h, baja máx. 50 km/h. Si se pasa, la
  válvula la devuelve sola a la altura normal (aviso en pantalla y "SUSP ▲/▼ máx N" en el cuadro).
- Tramos que obligan a usarla: montículo de tierra y rocas (hay que subirla; si no, los bajos rozan con chispas,
  ruido y daños, y el camión puede quedar varado) y puente bajo de gálibo 3,8 m (hay que bajarla; si no, la cabina
  golpea el tablero). Los daños en los bajos se reparan en la gasolinera; por encima del 60 % pierden aceite.

## Sistemas
- Calderines de aire (dos circuitos): se cargan con el motor; aviso por debajo de 5,5 bar y freno de muelle automático por debajo de 4,5.
- Temperatura del motor, presión de aceite, batería (24 V), gasóleo y AdBlue (sin AdBlue el motor pierde potencia).
- Tacógrafo: 4 h 30 min de conducción máxima y pausa de 45 min (1 segundo = 1 minuto de juego). Multa si te pasas.
- Crucero (C, +/-) y limitador ajustable (9 sí/no, +/- de 1 en 1 o de 5 en 5, 0 = límite de la vía, 6 = automático).
  El modo y la velocidad del limitador se guardan en los ajustes.
- Consumo realista: se calcula con la potencia que pediría un camión de verdad (masa real del conjunto, pendiente,
  rodadura, aire e inercia) a 200 g/kWh. Ralentí ≈ 2 L/h, 0 L/h en retención sin acelerar, ≈ 35 L/100 cargado en llano
  y más de 100 subiendo. El depósito baja con el tiempo comprimido de la ruta (como el tacógrafo).
- Repostar: para junto al surtidor y apaga el motor (K): el freno de estacionamiento se echa solo. Mantén F hasta el 100 %.
- El depósito, el AdBlue y las averías siguen de un encargo al siguiente (si lo dejas seco, empieza seco).
- Guardar a mitad de encargo (pausa → Guardar): al cargar sigues en el mismo punto, con la carga, multas y plazo.
- Puente de gálibo (3,80 m): choca lo que se ve; la guía dice si tu camión cabe o tiene que bajar la suspensión.
- Trucos para probar (pestaña Trucos en la base y en la pausa): se quitan con `Cheats.ENABLED = false` en `scripts/cheats.gd`.
- Ordenador de a bordo (Tab), integrado en la pantalla central del cuadro: distancia, tiempos, velocidad media y máxima, consumo instantáneo y medio, autonomía,
  llegada estimada, AdBlue, conducción eficiente, temperaturas y presiones, pesos por eje, averías, límites, radares,
  limitador, tacógrafo, próximas paradas y multas.
- Cada encargo empieza en la nave: hay que avanzar hasta el pórtico de carga (lo indica AHORA).
- Peso por eje y del remolque en la pantalla del salpicadero.
- Averías por maltrato: motor recalentado o sin aceite, embrague quemado, frenos sobrecalentados, diferencial bloqueado a velocidad. Se reparan en la gasolinera (F).
- Luces: posición/gálibo, cruce, largas, intermitentes, emergencia, rotativo, freno y marcha atrás. Las del remolque solo funcionan enganchado.
- Día y noche (un día dura 24 minutos), lluvia con menos agarre y limpiaparabrisas.
- Enganche: el remolque suelto se apoya en sus patas a la altura de la quinta rueda; recula despacio contra él y engancha solo (o pulsa H cerca).

## Sonido
Todo el sonido se sintetiza en tiempo real en `scripts/engine_audio.gd` (sin archivos de audio, todo original) y sale del
estado real de la simulación: cada explosión de los 6 cilindros pasa por el escape, el silencioso y el bloque; con carga
ronca más y sin gasóleo (retención) solo se oye la compresión. Además: silbido y soplido del turbo según su presión
(y el "flutter" al soltar), freno de escape, zumbido de la caja según la marcha, rodadura y viento según la velocidad,
golpes de suspensión en los baches, compresor de aire, motor de arranque, cambio neumático y freno de aire.
Para escuchar una demo grabada con la simulación: `godot --headless --fixed-fps 120 -- --audio-demo --plano --wav=demo.wav`.

## Pantalla de conducción
- **Cuadro compacto** (de serie): una tira con testigos, aire, gasóleo, vueltas, marcha, velocidad, temperatura y
  tacógrafo. **F3** despliega el cuadro completo con todos los relojes; **Tab** (ordenador de a bordo) también lo despliega.
- La leyenda de teclas empieza plegada (**F1** o la pestaña de arriba a la derecha).
- La cámara se acerca al camión al maniobrar y se abre al coger velocidad; tiembla con los baches y los golpes en los bajos.
- Las ruedas levantan polvo, arena, nieve o barro según el firme, agua con lluvia y humo al patinar.

## Rutas, tráfico y obras
- Cada encargo es de **ruta corta, media o larga** (en Valle Verde, unos 2, 4 y 7 km). Las largas pagan más y son
  las que tienen gasolineras y áreas de descanso por el camino.
- Por el carril contrario circulan otros camiones en los dos sentidos. No chocan contigo.
- **Obras con semáforo:** una señal avisa 80 m antes. Con el semáforo en rojo hay que parar antes de la línea;
  saltárselo es una multa. La guía de abajo avisa del color al acercarte.

## Remolques y cargas
Cada mercancía viaja en su remolque, y el tablón de encargos lo indica delante de cada trabajo:
- **Volquete** (grava, arena, piensos): se descarga basculando la caja en la zona de DESCARGA.
- **Plataforma** (palés de ladrillo, bobinas de acero, maquinaria): la carga va a la vista y sin paredes; ojo con baches y frenazos.
- **Caja cerrada** (electrodomésticos, cristal, fruta, medicinas): la carga va protegida, no se cae por arriba.
- **Cisterna** (leche, gasóleo): la mercancía va dentro del depósito.

La plataforma, la caja cerrada y la cisterna **no basculan**: para descargar, detén el camión en la zona de DESCARGA
y mantén pulsada la tecla de bascular; el muelle va retirando la carga pieza a pieza.

## Estado de la carga
La mercancía ya no solo se pierde si se cae: también **se estropea**. La tarjeta del encargo enseña su
**Estado** (100 % al cargar). Baja con los baches a velocidad, los frenazos que lanzan los bultos contra la
pared y los golpes. Al entregar, lo que falte hasta el 100 % se descuenta del pago: hasta un 60 % si la carga
es frágil (cristal, electrodomésticos, medicinas, gasóleo) y hasta un 30 % en el resto. Por debajo del 90 %
se pierde además una estrella. La grava, la arena y el pienso van a granel y no se estropean.

En la **cisterna** el líquido se mueve: al frenar se va hacia delante y empuja al camión, y al arrancar se va
hacia atrás. Frena antes y con suavidad.

## Dinero, niveles y gastos
- Se sube de nivel más despacio: llegar al nivel 20 son unos 90 encargos bien hechos. Las partidas guardadas
  conservan su nivel.
- Cada viaje paga **seguro y mantenimiento** según el valor del camión y los kilómetros (se ve en la base y
  en el resultado). Un camión caro gana más, pero cuesta más moverlo.
- Los **neumáticos se gastan** con los kilómetros (más en barro, arena y tierra). A partir del 50 % agarran
  menos, hasta un 20 % menos cuando están acabados. Se cambian en el Taller.

## Resultado del encargo
- Al volver a la base sale el balance del viaje con el desglose de lo cobrado y lo gastado, y una valoración de
  **0 a 3 estrellas**: se pierde una por carga que no llega, otra por multas y otra por daños o retraso.
- **Racha:** cada entrega de 3 estrellas seguida suma un 5 % al pago de la siguiente (hasta un 15 %).

## Interfaz
- Cuadro de instrumentos de camión (`scripts/dashboard.gd`): manómetro doble de aire, cuentarrevoluciones con horas de motor,
  pantalla central (marcha con modo A/M, velocidad, tacógrafo, consumo, pesos por eje, aceite y batería, página de suspensión),
  velocímetro con cuentakilómetros y marcas de limitador/crucero, gasóleo + AdBlue y temperatura.
- Testigos con símbolos (no texto) en `scripts/telltales.gd`. Al dar contacto, autotest: barrido de agujas y testigos encendidos.
- Todo vectorial y anclado a los bordes: nítido en 4K y bien colocado en 16:9, 16:10 o ultrapanorámico.
- Tipografía Barlow Semi Condensed. Las licencias de terceros (motor Godot y tipografía) están en `licencias.txt`:
  al exportar, añade `*.txt` en "Filtros para exportar archivos que no son recursos" o copia el archivo junto al ejecutable.

## Gráficos
Arte original del juego (camiones, remolque, terreno, fondos y estaciones) en `art/`.

## Objetivo del prototipo
Carga las cajas, cruza las colinas sin que se caigan y vuélcalas sobre la zona amarilla de DESCARGA.
Cada caja entregada da $40; las que se caen por el camino se pierden.

## Estructura
- `scripts/main.gd` – nivel (terreno generado), zonas, cajas, dinero/combustible, HUD, cámara.
- `scripts/truck.gd` – tractora: chasis `RigidBody2D` + ruedas con suspensión (`GrooveJoint2D` + `DampedSpringJoint2D`), motor con RPM, caja de cambios, reductora, 4x4/4x2 y suspensión regulable.
- `scripts/trailer.gd` – remolque con bisagra y "pistón" (control PD) para la caja basculante, y compuerta trasera.
- `scripts/obstacles.gd` – montículos y puentes bajos (grupos `obstacle` y `bridge`), roce, chispas y daños.
- `scripts/util.gd` – ayudas para crear formas y cuerpos.
- `scripts/truck_art.gd` – dibujo de las ruedas.
- `scripts/engine_audio.gd` – sonido del motor sintetizado.
- `scripts/dashboard.gd` – cuadro de instrumentos; `scripts/telltales.gd` – símbolos de los testigos; `scripts/hud_theme.gd` – tipografías y colores.
- `scripts/settings.gd` – teclas, resolución y opciones (se guardan en disco).
- `scripts/options_menu.gd` – menú de opciones (Esc).

Todo se construye por código, así que es fácil ajustar números (par motor, rigidez de muelles, pendientes del
terreno en `MapDB.rise()`, pago por caja, etc.).

- `scripts/truck_db.gd` – los 50 camiones (estadísticas, arte, mejoras); `scripts/game/` – partida (`game_state.gd`),
  zonas (`map_db.gd`) y encargos (`job_board.gd`); `scripts/ui/` – pantalla de inicio, base y pausa.

Extra para pruebas (la escena principal es el menú, así que se lanza `main.tscn` directamente):
`godot --headless --fixed-fps 120 res://main.tscn -- --autopilot --log` hace un recorrido automático
(cargar, conducir y descargar). Con `--map=valle|travesia|canon|sierra|cantera|ribera` y `--truck=<id>` se
prueba un camión en una zona; `--tyre=carretera|mixto|todoterreno|invierno` elige neumático (por defecto el
recomendado), `--cadenas` / `--sin-cadenas` y `--carga=<t>` la carga total. `godot res://front.tscn -- --tour=<carpeta>` recorre todas las pantallas y guarda capturas.
Pruebas de física: `--phys` (aceleración, frenada y cabeceo; con `--plano` y `--cargado`).
Opciones de prueba: `--awd`, `--low`, `--susp=30..64`, `--menu`, `--hora=22`, `--lluvia`, `--luces`, `--flow` (prueba de arranque y re-enganche).

## Resolución
El diseño base es 1280×720 (`project.godot`) y se escala solo a cualquier ventana o pantalla completa.
No cambies `viewport_width/height` en Ajustes del proyecto: para jugar en 4K usa Esc → Opciones → 3840×2160 o Pantalla completa.
