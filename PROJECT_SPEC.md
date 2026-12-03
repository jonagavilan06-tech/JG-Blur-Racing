# JG Blur Racing — Project Specification

## Project goal
Create an original arcade racing game inspired by the broad gameplay feel of arcade combat racers. Do not copy Blur (2010) source code, tracks, models, textures, branding, music, UI, or other protected assets.

## Platforms
- Android phones
- Android TV
- No Windows release target

## Compatibility targets
- Current Godot 4.4 Compatibility target: Android 6.0 (API 23) or newer with OpenGL ES 3.0. Android 5.0 is outside this engine's supported minimum.
- Test current Android versions and newer versions as SDK/toolchain support becomes available.
- Runtime graphics profiles: TV performance, balanced, realistic and ultra, with render scaling, FPS caps, shadow toggle, MSAA and weather-particle scaling. Actual performance still requires device profiling.
- 60 FPS is a performance goal on capable hardware, not a universal guarantee.

## Core gameplay
- Arcade driving, rival racers, fictional power-ups, collisions, events, championships, and progression.
- Single-player and multiplayer modes.
- Split-screen is a target for compatible Android TV hardware; player count and performance must be validated on real TV devices. Phones focus on single-screen touch play and may join a TV session as controllers.
- Configurable camera and control settings.

## Garage and progression
- Broad visual customization: paint, wheels, three prototype body silhouettes, bumpers, skirts, hood, spoilers, ride height/suspension, window tint, neon underglow, and original vinyl layouts. Current meshes are greybox prototypes; final detailed car assets remain future work.
- Customization must visibly affect the car in races.
- Combined unlock model: selected cars and parts unlock through play, while a useful selection is available freely from the beginning.
- No mandatory purchases, subscriptions, or microtransactions.

## Android TV controls
- Bluetooth/USB gamepads, including compatible PlayStation and Xbox controllers.
- Phone-as-controller through a QR code or web link.
- Local-network connection between TV and phone, preferably without internet access.
- Multiple connected controllers/phones as supported by the platform and performance.
- TV and phones must be on the same local network for the initial Wi-Fi implementation.
- QR sessions should use local connection details and a session token, not expose a paid cloud dependency.

## Budget and tools
- Budget: 0 PYG.
- Prefer free/open-source tools and free-tier automation.
- Avoid paid hosting, subscriptions, credits, or mandatory purchases.
- Candidate toolchain: Godot 4, Blender, GIMP, GitHub, and GitHub Actions, subject to compatibility and free-tier limits.

## Development principles
- Build in integrated milestones; do not produce a new APK after every tiny change.
- Keep source, assets, and documentation organized.
- Validate Android phones and Android TV separately.
- Profile performance on actual target hardware before making compatibility claims.
- Use original or appropriately licensed assets and document their licenses.

## Proposed milestones
1. Repository foundation, engine/toolchain decision, project structure, and export pipeline.
2. Vehicle controller, camera, driving physics, and input abstraction.
3. Track blockout, race loop, checkpoints, laps, and HUD.
4. Garage, vehicle data, customization, and save system.
5. Power-up system, opponents, race events, and progression.
6. Android touch controls, TV gamepad support, and phone-controller prototype.
7. Multiplayer and split-screen feasibility prototypes.
8. Optimization, device testing, accessibility, and integrated release builds.

## Current status
- Godot 4 project with a procedural racing greybox, player vehicle, three waypoint AI rivals, basic lap/position tracking, camera, HUD, touch overlay and keyboard controls. Physical gamepads have per-device steering/throttle/actions and a first 2–4 player split-screen prototype with independent chase cameras and per-player HUD.
- Nine selectable biome presets with distinct procedural route silhouettes and low-poly landmark sets; the neon-city biome now has emissive window grids and rooftop signs.
- Four graphics presets and lightweight weather particles whose density scales with quality level.
- Garage includes paint, wheels, body-kit parts, three prototype body silhouettes, window tint, neon and vinyl choices, plus ten handling classes (street, sprint, muscle, drift, rally, GT, hypercar, off-road, electric and track prototype) that alter top speed, acceleration, braking, steering and grip. Settings persist locally. The greybox vehicle also has original emissive headlight and taillight details and a lightweight nitro exhaust particle effect. Lap timing, persistent personal-best recording and race-time result display are now integrated.
- Arcade controller includes basic acceleration/braking/reverse, steering, boost and low-grip lateral sliding. Handling and AI still need playtesting and tuning.
- The phone-controller prototype hosts a token-protected HTTP controller page over local Wi-Fi and displays an offline-generated QR code. Each browser session receives an independent client identity and player slot; up to four total participants can combine phones and physical controllers. A J1 session identity regression was fixed, pending HTTP connections are capped, and regression tests cover persistent player slots. Android export preset now includes local network permissions and Android TV visibility; actual phone/TV networking remains untested.
- A local career profile persists credits, XP, level, races, wins, podiums, best finish and unlocked cosmetic items. Twelve data-driven events cover sprint, circuit, time attack, duel, endurance and championships across the nine biomes. Event selection checks level/win requirements, loads the event track and lap count, scales rival speed by difficulty and awards event-specific credits/XP on completion. The garage charges earned in-game credits for advanced spoiler, bumper, skirt and hood styles; base styles remain free. Event, economy, shop-catalog and save/load logic are covered by automated tests. The event selector and in-game garage purchase flow are wired into the main scene, but still require hands-on playtesting.
- The garage now offers six original handling classes (street, sprint, muscle, drift, rally and GT) with different top speed, acceleration, braking, steering and grip values. These are tunings applied to the current placeholder car, not six completed 3D models.
- Only the Android export preset is retained and validated by CI. Windows export has been removed from the project scope. They do not constitute exported builds. Godot 4.4 Compatibility requires OpenGL ES 3.0; the target TOKYO TV reports Mali-450/OpenGL ES 2.0, so the current Godot 4 build is not considered compatible with that TV without a separate GLES2/Godot 3.x technical route.
- GitHub Actions imports the project, recursively loads all GDScript files, instantiates the main scene in a strict startup validation, performs a brief headless smoke test and runs logic tests for phone slots, persistent phone identities, career rewards/save data, vehicle performance profiles and track catalog metadata. Connected controllers, rendered split-screen output, real Wi-Fi transport and physical devices are not covered. Android APK export and real-device testing, detailed final vehicle art, online multiplayer, expanded event variety, full championship presentation, vehicle model variety and further garage/shop content remain future work. No finished or device-tested game build is claimed.


## Offline QR for phone controller
- The game encodes its current local HTTP session URL into a QR image in-process using the MIT-licensed Kenyoni QR Code GDScript encoder under `addons/kenyoni/qr_code/`.
- The QR is generated offline and changes with the current local IP/session token; no external image/QR API is called.
- The phone and TV must still be on the same local Wi-Fi network. Runtime scanning, Android network permission/export settings, and real-device input remain unverified.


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

- Track catalog expanded to nine environments: coast, forest, neon city, desert, alien planet, orbital space, snowy mountains, volcano and canyon. Automated tests check all nine presets and key biome metadata.


## Android-only target decision
- Confirmed project scope: Android phones and Android TV only. Windows is not a release or development target; its export preset was removed.
- Android APK preset: landscape, ARMv7 and ARM64, minimum API 23, target API 35, Android TV launcher visibility and local-network permissions.
- Phone touch UI is responsive to screen size/orientation and provides steering, throttle, brake, boost, power-up, camera and pause actions.
- Graphics settings panel adapts to smaller displays; the highest preset is labeled for powerful Android hardware, not desktop PCs.
- Godot 4.4 Compatibility requires OpenGL ES 3.0. The TOKYO TV's reported Mali-450/OpenGL ES 2.0 remains a compatibility blocker requiring a separate GLES2 technical investigation.

- Graphics defaults now distinguish Android phones with touchscreens (balanced profile) from Android TV/non-touch displays (TV performance profile); users can override this setting. It does not claim to benchmark device performance automatically.
