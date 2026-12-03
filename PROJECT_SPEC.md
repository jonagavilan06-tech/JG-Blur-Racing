# JG Blur Racing — Project Specification

## Project goal
Create an original arcade racing game inspired by the broad gameplay feel of arcade combat racers. Do not copy Blur (2010) source code, tracks, models, textures, branding, music, UI, or other protected assets.

## Platforms
- Android (primary)
- Android TV
- Windows PC

## Compatibility targets
- Android 5.0 minimum target where the selected engine/export toolchain permits it.
- Test current Android versions and newer versions as SDK/toolchain support becomes available.
- Runtime graphics profiles: TV performance, balanced, realistic and ultra, with render scaling, FPS caps, shadow toggle, MSAA and weather-particle scaling. Actual performance still requires device profiling.
- 60 FPS is a performance goal on capable hardware, not a universal guarantee.

## Core gameplay
- Arcade driving, rival racers, fictional power-ups, collisions, events, championships, and progression.
- Single-player and multiplayer modes.
- Split-screen is a target for compatible PC/TV hardware; player count and performance must be validated per platform.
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
- Validate Android, Android TV, and Windows separately.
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
- Godot 4 project with a procedural racing greybox, player vehicle, three waypoint AI rivals, basic lap/position tracking, camera, HUD, touch overlay and keyboard/gamepad actions, including corrected boost, power-up and pause input entries.
- Six selectable biome presets with distinct procedural route silhouettes and low-poly landmark sets; the neon-city biome now has emissive window grids and rooftop signs.
- Four graphics presets and lightweight weather particles whose density scales with quality level.
- Garage includes paint, wheels, body-kit parts, three prototype body silhouettes, window tint, neon and vinyl choices; settings persist locally. The greybox vehicle also has original emissive headlight and taillight details.
- Arcade controller includes basic acceleration/braking/reverse, steering, boost and low-grip lateral sliding. Handling and AI still need playtesting and tuning.
- A first phone-controller prototype is integrated: the game can host a token-protected HTTP controller page over the local network, display its URL in the HUD, and map phone touch buttons to the same gameplay input actions. This is a URL-based prototype only; QR generation, multiple phones, robust reconnection, Android network permission/export configuration and physical device testing remain outstanding.
- GitHub Actions validates project import/parse only. Android APK export, real-device testing, detailed final vehicle art, multiplayer and full championship progression are not complete. No finished or device-tested game build is claimed.


## Offline QR for phone controller
- The game encodes its current local HTTP session URL into a QR image in-process using the MIT-licensed Kenyoni QR Code GDScript encoder under `addons/kenyoni/qr_code/`.
- The QR is generated offline and changes with the current local IP/session token; no external image/QR API is called.
- The phone and TV must still be on the same local Wi-Fi network. Runtime scanning, Android network permission/export settings, and real-device input remain unverified.


## Detección de mandos y asignación inicial
El juego detecta mandos físicos Bluetooth/USB conectados y muestra hasta cuatro dispositivos en ranuras J1–J4, usando los identificadores que expone Godot. Los dispositivos adicionales se indican como no asignados. Esta capa es preparación para multijugador local: todavía no implementa vehículos independientes, pantalla dividida ni asignación de acciones por jugador, y requiere pruebas con mandos reales.


## Base de conducción local para varios jugadores
Los vehículos humanos ahora pueden leer de forma independiente el stick izquierdo y gatillos de cada mando físico asignado por identificador de dispositivo. Al conectar hasta cuatro mandos, se asignan a vehículos locales separados; si no hay mandos, el vehículo principal conserva teclado/táctil. Esto es una base de control y aparición de vehículos, no una implementación final de pantalla dividida: la cámara sigue siendo compartida y la interfaz de multijugador, balance de salida y pruebas con mandos concretos siguen pendientes.
