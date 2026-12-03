# JG Blur Racing

Original arcade racing game project exclusively for Android phones and Android TV.

Development is organized into integrated milestones. The current prototype includes a closed procedural circuit, an original placeholder car, arcade driving physics, three waypoint-following AI rivals, lap/position tracking, chase camera, speed HUD, touch controls, keyboard input, per-device gamepad controls with stable J1–J4 assignments across disconnects, and a first local split-screen implementation. A working in-race garage now lets the player cycle paint colors, wheel colors, suspension height and wheel size; choices are saved locally on the device. A data-driven customization resource supports these options. The garage also includes selectable spoiler, bumper, side-skirt and hood styles; these modular low-poly body-kit parts are attached to the car and their selections persist locally. The project now includes four saved runtime graphics presets (TV performance, balanced, realistic and ultra), adjustable 3D render scale, FPS cap, shadow toggle and MSAA selection; the in-game graphics panel also exposes independent sliders/selectors for render scale (85–100%), 30/45/60 FPS, dynamic shadows and MSAA; these settings persist locally. the TV preset defaults to 85% 3D scale and 30 FPS, while higher presets are intended for more capable hardware. These are performance controls, not a claim that the current placeholder art already matches a photorealistic racing game. The garage has a scrollable menu and its selection logic has been corrected. A first local Wi-Fi phone-controller prototype is now integrated: the race HUD can start/stop a small HTTP server on the game device and show a session-token URL for a phone on the same network. The phone browser provides steering, throttle, brake, boost and power buttons. The QR is generated offline and each phone browser receives its own player slot and independent vehicle input. Up to four players can be a mix of phones and physical controllers; reconnection behavior and real Android TV/device verification still require testing. The project also includes nine original procedural biome presets (coast, forest, neon city, desert, alien planet, orbital space, snowy mountains, volcano and canyon), an in-game MAPA selector with locally saved selection, distinct procedural circuit silhouettes per biome, lane markings, weather-aware road materials, biome-specific low-poly landmarks, emissive neon city windows and rooftop signs, atmospheric fog profiles and per-track grip tuning. The garage now offers ten handling classes (Callejero, Velocista, Muscle, Drift, Rally, Gran Turismo, Hyperdeportivo, Todoterreno, Eléctrico and Prototipo de pista), each with different speed/acceleration/braking/steering/grip values. These are tuning profiles, not ten completed vehicle models. The garage also adds three prototype body silhouettes (coupé, muscle and compact sport), four window tints, selectable neon underglow colors and four vinyl layouts; those selections are saved locally and visibly change the player car. The driving controller now preserves and gradually reduces lateral velocity to create controlled low-grip sliding, with chassis roll, front-wheel steering feedback, temporary oil-induced traction loss, shield protection from track oil, EMP-blocked track boosts and bounded rebound on hard impacts. Rounded headlight lenses, body-kit pieces, circuit rails, desert rocks and canyon arches reduce the blocky placeholder appearance. These vehicles remain original primitive greybox models, not finished realistic car assets.

## Open the project
1. Install Godot 4.x (standard build).
2. Import this repository folder in Godot Project Manager.
3. Open and run `project.godot`.
4. The only release targets are Android phones and Android TV; Windows export has been removed.

## Current controls
- W / Up: accelerate
- S / Down: brake / reverse
- A / Left: steer left
- D / Right: steer right
- Space: boost
- Escape: pause
- Touchscreen: steering, brake, throttle, boost, power-up, camera and pause buttons
- Phone controller: press MANDO MÓVIL in the race HUD, connect the TV and all phones to the same Wi-Fi, then scan the displayed QR or open its local URL on each phone
- Gamepad: default common axis/button mappings (including boost, power and pause); device-specific layouts will be refined during controller testing.

## Current playable greybox
- Nine selectable procedural environments: Costa Azul, Bosque Profundo, Distrito Neón, Desierto Solar, Planeta Violeta, Órbita Estelar, Cumbres Heladas, Caldera de Fuego and Cañón Rojo. Each has its own route silhouette, palette and biome landmarks; map selection persists locally.
- The in-game CLIMA selector now cycles and saves clear, mist, rain, snow, sandstorm, ion storm, low-gravity and night profiles. Lightweight rain streaks, blowing sand, alien energy motes and low-gravity floating particles follow the player camera; their particle counts scale down automatically with the TV graphics preset. Fog and lighting are configured where applicable; grip profiles now affect steering response and lateral traction; rain and alien-road materials use different roughness/metallic values; snow changes terrain and road appearance and reduces grip, while night darkens the sky and ambient lighting. Wet-road reflections, snow/ice driving, lightning strikes and full weather simulation remain future work.
- Closed procedural asphalt circuit, ground, inner/outer barriers and start/finish line.
- Three AI rivals now use speed-adaptive waypoint lookahead, corner-speed calculation, braking before tighter turns, difficulty-scaled driving skill, traffic-aware lane changes/overtaking and tactical use of pulse, shield and surge when the corresponding conditions arise. This is a first logic pass and still needs real race tuning.
- Lap HUD now shows the current lap timer and saved personal best; the result screen includes total race time and best lap. Timing records are stored locally.
- Nitro boost now emits a lightweight cyan exhaust particle trail while active.
- In-race garage UI with selectable paint, wheel colors, suspension height, wheel size, body style, window tint, neon underglow, vinyl stripes, spoiler, front/rear bumper, side skirts and hood styles. Visible changes persist locally.
- Original primitive placeholder vehicle with collision, emissive front headlights and rear lights.
- Arcade acceleration, braking, reverse, steering and temporary boost.
- Chase camera and speed readout.
- Touch overlay, keyboard and per-device physical gamepad input for up to four local players.
- Three original pickup powers: pulse (temporarily slows nearby rivals), shield (blocks incoming pulse effects), and surge (extended speed burst). Pickups respawn after a cooldown; one power can be carried at a time.

## Carrera, eventos y desbloqueos
- Calendario local con doce eventos progresivos: sprint, circuito, contrarreloj, duelo, resistencia y campeonatos en los nueve biomas.
- Los eventos exigen nivel y victorias; cada uno selecciona su mapa y número de vueltas, y la dificultad aumenta la velocidad objetivo de los rivales.
- Las recompensas de evento se suman a los créditos y XP normales según la posición final. La carrera, las victorias, el nivel, la experiencia y los créditos se guardan en el dispositivo.
- El garaje usa créditos ganados jugando para desbloquear estilos avanzados de alerón, parachoques, faldones y capó. Los estilos base siguen disponibles sin coste; las piezas compradas permanecen desbloqueadas.
- No hay compras reales, microtransacciones ni conexión obligatoria a Internet para esta progresión.

## Data safety and validation
- Career profile loading now validates and bounds saved credits, experience, level, race, victory, podium and best-position counters. The race counter is restored through the correct `races_completed` field.
- Saved event IDs and weather presets are normalized before use; invalid lap targets are limited to a supported range, and race-time formatting safely handles non-finite values.
- Physical controller reconciliation rejects malformed player/device identifiers before retaining slot assignments.
- Vehicle customization resources sanitize material values, ride height, wheel scale and style indices when copied for editing.
- Automated tests cover malformed and out-of-range values for these systems. These are code-level safeguards; they do not replace device testing.

## Controles, efectos y perfiles de rendimiento
- Los estados recibidos desde mandos externos se filtran contra las ocho acciones permitidas y solo aceptan valores booleanos.
- Los efectos temporales de carrera rechazan duraciones no finitas o negativas y limitan su duración máxima; los multiplicadores inválidos usan valores neutros seguros.
- Las sesiones de mando por teléfono validan claves numéricas de 12 dígitos y solo reservan plazas de jugador con números enteros válidos.
- Los peligros de pista, diseños de circuito y climas se normalizan a los presets admitidos antes de aplicarse.
- Los perfiles gráficos desconocidos vuelven al perfil TV; los presupuestos de partículas permiten desactivación real y mantienen un máximo controlado.
- Las pruebas automáticas incluyen entradas corruptas, límites de efectos, claves de sesión, reservas de jugadores y presets de gráficos/circuitos.

## Career, touch and camera reliability
- Career saves restore the race counter through the same `races_completed` field used by race recording, and experience rewards use one bounded level-up routine with a maximum level.
- The career event economy limits race participant counts and keeps cumulative event-win totals within a safe range.
- Mobile touch actions are explicitly released when the control overlay is rebuilt after a screen resize or removed during a scene change, preventing stuck acceleration or steering.
- Split-screen chase-camera distances, heights, smoothing and frame delta are sanitized before use.
- Vehicle class selection and body-kit shop lookup validate catalog indices, part names and style ranges.
- Garage save errors are surfaced in the garage notice instead of being silently ignored.

## Race progression and circuit records
- Waypoint and lap progression now updates for keyboard, touchscreen, physical gamepad and phone-controlled human racers; AI keeps its separate waypoint logic.
- Crossing the final route waypoint wraps to the start and increments the lap exactly once.
- Best-lap times are stored independently for each circuit and career event, so a fast lap on one route no longer replaces another route's record.
- Legacy single best-lap saves remain readable, while new timing records reject malformed keys, non-finite values and implausible times.

## Build validation
GitHub Actions imports the project, recursively loads every GDScript file, instantiates the main scene, starts a headless smoke test and runs gameplay, multiplayer, career, vehicle, track and Android-export configuration tests. After those checks pass, the workflow installs the matching Godot 4.4.1 Android templates and exports a signed debug APK for ARMv7/ARM64; the APK is uploaded as the `JG-Blur-Racing-Android-debug` artifact for 14 days. These checks do not simulate connected controllers, verify rendered split-screen output, Wi-Fi networking or physical devices. An Android APK export preset is included with ARMv7/ARM64, API 23 minimum, API 35 target, landscape orientation, Android TV visibility and local-network permissions. The preset is not itself an APK; the GitHub Actions workflow now performs the actual debug export and publishes the APK artifact when successful. See `docs/ANDROID_EXPORT.md` and `docs/TV_GLES2_COMPATIBILITY.md`.

## Compatibility policy
The project targets Android phones and Android TV only. The project uses the GL Compatibility renderer to broaden support, but this alone does not guarantee support on every GPU or Android release. Godot 4.4 Compatibility requires Android 6.0 and OpenGL ES 3.0. Android 5.0 is outside this engine's minimum. The target TOKYO TV reports Android 7.0 but Mali-450/OpenGL ES 2.0, below the renderer requirement; it is not currently considered compatible. A separate GLES2-compatible engine/renderer route must be evaluated before promising support on that television. See `docs/ANDROID_EXPORT.md` and `docs/TV_GLES2_COMPATIBILITY.md`.

## Assets and licensing
All code and placeholder geometry in this repository are original. No Blur game assets, tracks, models, music, branding or proprietary materials are included. Added third-party assets must have documented licenses.


The phone controller now generates an offline QR code inside the game from the local session URL; no external QR service or cloud account is used. Its HTTP parser now rejects duplicate or malformed Content-Length headers, unsupported transfer encoding, oversized bodies and mismatched body lengths before parsing controller input. The QR encoder is included under `addons/kenyoni/qr_code/` with its MIT license. The QR/session flow still requires runtime testing on the target TV and phone.


### Mando móvil con varios teléfonos
- Todos los teléfonos pueden escanear el mismo QR y abrir la página local en su navegador.
- Cada pestaña conserva un identificador de sesión independiente; el servidor asigna una plaza libre J1–J4 y mantiene el estado de control separado.
- Si no hay mando físico ocupando J1, el primer teléfono controla el vehículo principal. Los teléfonos adicionales crean vehículos separados y comparten la pantalla dividida.
- Las plazas se reservan frente a mandos físicos conectados; si una sesión deja de enviar datos durante cuatro segundos, se libera su vehículo/plaza.
- Esta función está implementada en código y validada por importación/análisis de Godot, pero todavía no está probada con teléfonos reales ni con el televisor objetivo.

## Multijugador local y pantalla dividida
### Mandos físicos
- Stick izquierdo: dirección analógica con zona muerta; cruceta izquierda/derecha como alternativa.
- Gatillo derecho: acelerar. Gatillo izquierdo: frenar.
- Botón A: boost. Botón X: poder especial. Botón Y: cambiar cámara individual. START: pausa.
- En 2 jugadores se divide la pantalla en dos vistas; con 3 o 4 se usa una cuadrícula 2×2.
- El perfil gráfico reduce la escala 3D de las vistas divididas y desactiva MSAA en esas vistas para limitar el coste. El rendimiento real todavía debe medirse en cada dispositivo.

- Detección y asignación de hasta cuatro mandos Bluetooth/USB en ranuras J1–J4.
- Cada mando controla un vehículo local independiente mediante su identificador de dispositivo: stick izquierdo o cruceta, gatillos, boost, poder, cambio de cámara y pausa.
- Al conectar dos, tres o cuatro mandos se crean vistas de pantalla dividida con cámaras de persecución independientes y un HUD compacto por jugador; la distribución se adapta al tamaño de ventana.
- Los vehículos de jugadores adicionales usan colores de carrocería distintos y se incorporan junto al vehículo principal si se conectan durante una carrera.
- La clasificación incluye vehículos humanos y rivales IA. Si no hay mandos, el jugador principal conserva teclado/táctil.
- Es una primera implementación en código. La carga de renderizado, la compatibilidad de mandos y el funcionamiento en Android TV/celulares deben probarse en dispositivos reales antes de declarar compatibilidad. Cuatro vistas pueden ser demasiado exigentes para hardware modesto.
- El mando móvil por QR admite sesiones de navegador independientes y asigna cada teléfono a una plaza libre J1–J4. La plaza J1 puede ser un teléfono si ningún mando físico la ocupa; las demás plazas se combinan con mandos físicos hasta cuatro participantes. La conexión simultánea y la reconexión aún requieren pruebas reales.


## Android export preset
- `export_presets.cfg` now contains an Android APK preset with ARMv7 and ARM64, Android TV launcher visibility and the network permissions required by the local phone-controller server.
- No signing secrets or machine-specific paths are committed. First device tests should use a debug APK.
- Export setup and compatibility caveats: `docs/ANDROID_EXPORT.md`.


The Android-only export preset is checked automatically by `tests/android_export_config_test.gd`; CI also rejects any secondary export preset. This validates configuration only; it does not export or install an APK.



## Carrera y clases de vehículo
- La primera modalidad de carrera usa un objetivo de tres vueltas, pantalla de resultado y recompensas locales por posición.
- El perfil de carrera guarda créditos, experiencia, nivel, carreras completadas, victorias, podios y mejor posición en el dispositivo.
- El garaje incluye seis clases originales con estadísticas de velocidad máxima, aceleración, frenado, dirección y agarre: Callejero, Velocista, Muscle, Drift, Rally y Gran Turismo. La clase elegida afecta la conducción y se guarda localmente.
- Estas clases son perfiles de manejo aplicados al vehículo placeholder actual; no equivalen todavía a seis modelos 3D terminados ni a un concesionario con desbloqueos.

- Nuevos circuitos: Cumbres Heladas (nieve), Caldera de Fuego (tormenta iónica) y Cañón Rojo (tormenta de arena), con geometrías de ruta y elementos ambientales diferenciados.

- `tests/project_validation_test.gd` makes CI fail if a script cannot load or the main scene cannot instantiate; this was added after log review found parse errors that the previous smoke-test exit code did not expose.


## Android-only development direction
- Windows export has been removed. Build, UI layout, controls, performance profiles, QA and release work now target Android phones and Android TV only.
- Phone touch controls now scale to the available screen size and include steering, throttle, brake, boost, power-up, camera and pause buttons. The layout rebuilds when the display size or orientation changes.
- The graphics settings panel adapts to smaller Android screens, and its high-end preset is labeled for powerful Android devices.
- The Android preset uses landscape orientation, ARMv7/ARM64, minimum API 23 and target API 35. The actual APK still requires Godot export templates, a configured Android SDK/JDK and a successful export build.

- The game now chooses a default graphics profile by device type: Android phones with touchscreens start at EQUILIBRADO, while Android TV/non-touch displays start at TV - RENDIMIENTO. The player can still change the profile manually; this is a default policy, not an automatic FPS benchmark.

## Visual quality and gameplay iteration

The Android TV version remains 3D, with a clean image and rounded vehicle silhouettes; it is not converted to 2D or a block/voxel style. The TV profile now starts at 85% 3D render scale and 30 FPS, while keeping expensive effects conservative. Recent gameplay work adds progressive drift, tire smoke, impact-based speed loss with lateral damping, shield cleansing of active debuffs, smarter AI shield/EMP/Pulse decisions with throttled tactical scans, lower-frequency AI traffic scans, a fourth EMP combat pickup and oil/boost hazards on each circuit. A separate Godot 3.5.3 GLES2 prototype is being validated for the legacy TV renderer, without changing the main Godot 4 project. See [Visual quality and gameplay](docs/VISUAL_QUALITY_AND_GAMEPLAY.md) for current implementation and validation limits. Procedural vehicle meshes are still intermediate placeholders, and no physical-device performance or TV GLES2 compatibility is claimed.


## Recent reliability safeguards
- The phone-controller HTTP server now rejects malformed request lines before routing requests, while retaining the existing request-size, content-length, transfer-encoding and strict boolean-input checks.
- Career event identifiers are trimmed and restricted to short alphanumeric IDs with underscores, hyphens or periods before they are stored in race history.
- Automated tests cover valid and malformed phone HTTP request lines and career event identifier sanitation.
- These checks validate project logic in Godot headless CI; they do not replace testing the phone-to-TV connection over a real Wi-Fi network or testing performance on the target TV.


## Career, circuit and controller validation updates
- Career profile loading now normalizes event IDs and filters unsafe saved event-win keys; unlock IDs are restricted, deduplicated and capped to prevent malformed save data from expanding without limit.
- Career shop purchases reject unsafe item identifiers, and per-event win counters are capped at the supported save limit.
- The phone-controller server now routes request-line parsing through the same strict validator covered by automated tests.
- Procedural circuit dimensions are checked for numeric, finite values and clamped to safe radius and road-width ranges before geometry is created.
- Automated tests cover these career-save and circuit-generation boundaries. Hardware performance and real Wi-Fi behavior still require device testing.

- Saved graphics preferences are normalized on load: 3D scale is restricted to 85–100%, FPS to supported 30/45/60 limits, and MSAA to the available disabled/2x/4x range.


## Identificadores y parámetros de conducción
- Los identificadores de circuitos se normalizan y los desconocidos regresan al circuito Costa Azul sin acceder a claves arbitrarias.
- El servidor de mandos acepta IDs de cliente limitados a caracteres alfanuméricos, guion y guion bajo, con longitud máxima de 64.
- Los cálculos de agarre normalizan valores no finitos y limitan los multiplicadores de superficie, vehículo y aceite para evitar parámetros extremos.
- Las pruebas automatizadas cubren identificadores válidos/inválidos y límites de agarre.


## Seguridad de desconexión del mando móvil
- Cuando una sesión de teléfono supera el tiempo límite, el servidor envía un estado neutral al coche antes de liberar su plaza.
- Al cerrar el servidor también se liberan acelerador, freno, dirección, boost, poder, pausa y cambio de cámara para todos los teléfonos conectados.
- La prueba automatizada comprueba que el estado neutral incluya todas las acciones de control y que ninguna quede pulsada.


## Recent multiplayer, track and mobile UI safeguards
- When a physical controller reserves a slot previously used by a phone, the phone server now sends neutral input for the old slot before moving that phone or removing its session. This prevents the previous vehicle from keeping throttle, steering, boost or another control pressed after reassignment.
- Physical gamepad hotplug reconciliation now normalizes connected device IDs, rejects malformed values and removes duplicate IDs before preserving or assigning player slots.
- Procedural track construction now validates biome identifiers and visual color values before using them to create road, ground, barriers and landmarks. Invalid metadata falls back to safe coast visuals instead of reaching typed rendering properties.
- The garage panel now uses proportional screen anchors and a flexible scroll area instead of a fixed 490-pixel width. This is intended to avoid clipping on narrow Android phones while retaining a large TV layout.
- Automated logic tests cover phone-input release during slot reassignment, duplicate gamepad identifiers, malformed track visuals and the garage's responsive layout. These are headless code checks; real controller reconnection, phone screen behavior and TV layout still need physical-device testing.


## Graphics and track validation improvements
- Procedural track visual sanitization now supplies a default barrier color even when the incoming track data omits the barrier field. This prevents a missing-key access while preserving explicitly supplied valid colors.
- Graphics settings now accept saved shadow toggles only when the stored value is actually boolean; malformed values fall back to the active preset instead of being truthily coerced.
- The graphics settings panel now fills a proportional area of the screen and places its controls inside a scroll container, improving access on narrow phone screens and smaller displays.
- Graphics configuration save failures are surfaced in the settings panel instead of being silently ignored.
- Automated tests cover missing barrier metadata, strict boolean restoration and the responsive scrollable graphics panel. Device-specific readability and actual GPU performance still require testing on the target TV and phones.


## Race ranking and phone HTTP validation
- Live race positions now compare each car's distance to its next route waypoint, not only its waypoint counter. This makes same-segment overtakes visible in the HUD and final result while keeping progress continuous across waypoint crossings.
- The local phone-controller server validates HTTP header syntax, rejects folded or malformed fields, duplicate header names and control characters before parsing request bodies.
- Automated tests cover ranking continuity, same-segment ordering, invalid route measurements and malformed HTTP headers. These are headless logic checks; real network and driving behavior still need device testing.


## Driving, track layout and career-data iteration
- Reverse steering now inverts vehicle yaw response while the car is backing up; forward steering remains unchanged and invalid speed values use a neutral-safe direction.
- Live race ranking projects each vehicle position onto its current route segment. Lateral drift and lane choice no longer count as false forward progress, improving same-segment standings.
- Track hazards now alternate across left, right and center driving lanes instead of placing every pickup/effect on the centerline. Lane offsets follow each segment's local route direction and remain bounded for narrow circuits.
- Career save loading now sanitizes completed races, victories, podiums and best position together; wins/podiums cannot exceed completed races and the saved best place cannot exceed the supported 64-racer field.
- Automated tests cover reverse steering, route-relative hazard lanes, malformed career counters and career-stat consistency. Physical handling and track readability still require device testing.

### Validación del mando móvil
El servidor Wi-Fi comprueba el esquema completo de cada paquete antes de procesarlo: identificador de cliente de tipo texto, clave de sesión textual cuando corresponde, ocho controles booleanos obligatorios y rechazo de campos inesperados. Los identificadores y claves no se convierten silenciosamente desde números u otros tipos JSON.

### Seguridad de geometría de pista
La colocación lateral de obstáculos valida los tres puntos de ruta usados para calcular la tangente. Coordenadas no finitas producen una posición segura de reserva, y los desplazamientos laterales permanecen limitados para evitar propagar valores inválidos al escenario.

### Conducción y física defensiva
Los ejes de aceleración y dirección se normalizan al rango -1..1 y los valores no finitos se convierten en entrada neutral antes de la simulación. Los cálculos de derrape y velocidad de curva de la IA también validan sus parámetros y usan valores de respaldo seguros ante datos inválidos.

### Distribución de poderes en pista
Los seis puntos de recogida de poderes ahora alternan entre carriles izquierdo, derecho y central siguiendo la tangente local del circuito. Mantienen la altura prevista sobre la calzada y reutilizan la validación geométrica de las posiciones de pista.


## Multijugador: llegada a meta
- La carrera ya no se pausa automáticamente cuando termina el jugador principal si hay otros jugadores humanos locales o conectados por teléfono.
- Cada participante humano que completa las vueltas queda bloqueado en meta: deja de recibir aceleración, dirección y acciones de carrera, mientras los demás siguen compitiendo.
- La pantalla de resultados aparece cuando todos los jugadores humanos terminan o al cumplirse una espera máxima de 45 segundos desde la primera llegada humana. Los rivales IA no bloquean indefinidamente el cierre.
- Las pruebas automáticas cubren carrera individual, llegada de todos los humanos, espera restante, límite de espera y contadores malformados. La sincronización real con mandos y teléfonos sigue pendiente de pruebas en dispositivos.


## Clima y física de baja gravedad
- El clima de baja gravedad ahora aplica un multiplicador físico vertical controlado a todos los vehículos: jugador principal, rivales IA, mandos físicos y teléfonos conectados.
- Los demás climas conservan la gravedad normal; el multiplicador se limita a un rango seguro y los valores no finitos regresan a 1.0.
- Las pruebas automáticas validan el valor de baja gravedad, el respaldo ante datos inválidos y los límites físicos. La sensación de conducción y los saltos/irregularidades aún requieren ajuste con pruebas en dispositivos.


## IA, clima y mandos móviles: mejoras de esta tanda
- Los rivales IA detectan cuando se alejan demasiado de su siguiente punto de ruta, apuntan directamente al waypoint para regresar y reducen temporalmente su velocidad objetivo. Al recuperar la ruta vuelven al trazado normal y a los adelantamientos.
- La lluvia, nieve, tormenta de arena, niebla y tormenta iónica aplican multiplicadores de agarre a todos los coches; la pista conserva además su agarre base. El clima desconocido mantiene el valor normal.
- La expiración de sesiones de teléfono valida marcas de tiempo y elimina sesiones con datos inválidos, negativos o adelantados, evitando que una marca corrupta mantenga un mando reservado.
- Se añadieron pruebas para dirección de recuperación de IA, perfiles de agarre y expiración segura de sesiones móviles.


## Pantalla dividida y cámara dinámica
- La resolución 3D de pantalla dividida ahora se ajusta según la cantidad de participantes: dos vistas conservan más detalle y tres/cuatro reducen más la escala para controlar el coste de renderizado.
- La escala parte del perfil gráfico seleccionado y se limita a valores seguros; cada SubViewport mantiene MSAA desactivado.
- Las cámaras de persecución de cada jugador aumentan gradualmente la distancia cuando el vehículo alcanza mayor velocidad y vuelven a acercarse al reducirla.
- Las pruebas automáticas comprueban los niveles de escala por número de jugadores y la distancia de cámara a baja, media y máxima velocidad. El rendimiento visual real sigue pendiente de medición en teléfonos y Android TV.


## Cámara y seguridad del mando móvil
- La cámara de cada vista dividida aleja suavemente el encuadre al aumentar la velocidad y se acerca al desacelerar; el modo de cámara frontal conserva su distancia negativa y no se sobrescribe.
- La página del mando móvil libera todos los botones si el navegador pierde el foco o pasa a segundo plano. Si el teléfono suspende por completo el navegador, sigue actuando el vencimiento de sesión del servidor como protección adicional.
- Se añadieron pruebas para el encuadre a distintas velocidades, el modo de escala por cantidad de jugadores y la liberación de controles al perder el foco.


## Validación adicional de personalización y progreso
- La personalización del vehículo normaliza canales RGBA, sustituye colores no finitos por valores seguros y limita índices y parámetros numéricos incluso cuando los datos guardados están dañados.
- Las zonas de efecto controlan el tiempo de reentrada con validación de marcas de tiempo y limpieza de identificadores antiguos; el registro interno queda acotado para sesiones largas.
- El historial de victorias por evento limita la cantidad de claves cargadas y los contadores normalizan también sus valores de respaldo. Las compras rechazan precios y niveles fuera de los límites del perfil.
- Se añadieron pruebas para colores inválidos, índices, tiempos de reentrada y límites de datos de carrera.


## Ajustes de integridad y conexión móvil
- El historial de victorias por evento conserva el límite de 128 eventos también durante una sesión activa; ganar repetidamente un evento ya registrado sigue actualizando su contador, mientras un evento nuevo no desborda el historial.
- La generación de pistas usa los colores ya saneados para barreras y reflectores, no los valores originales sin validar. Los datos visuales malformados reciben los colores de reserva antes de crear geometría.
- El mando móvil envía su latido de estado cada 250 ms en lugar de 120 ms; los botones siguen enviando cambios inmediatamente y el servidor mantiene su vencimiento de sesión para detectar desconexiones. Esto reduce solicitudes periódicas sin cambiar el esquema de controles.
- Las pruebas automatizadas verifican el límite dinámico del historial y la creación de geometría de pista con metadatos visuales inválidos. La tasa real de respuesta del mando y la compatibilidad con el televisor aún requieren pruebas físicas.



## Integridad de pistas y registros de carrera
- El registro temporal interno de zonas de efecto ya no borra todos los tiempos cuando alcanza su límite: limpia entradas caducadas y, si aún está lleno, elimina únicamente la entrada más antigua antes de registrar otra.
- La carga de mejores vueltas limita a 128 registros válidos para impedir que un archivo de configuración manipulado expanda sin límite el diccionario en memoria.
- Las pruebas cubren la selección de la entrada más antigua, la recuperación de un historial vacío y el límite de mejores vueltas. También se corrigió el flujo de la prueba de generación de circuitos para que la suite pueda analizarse correctamente.
