# Visual quality and gameplay iteration

## Visual direction

JG Blur Racing remains a 3D arcade racing game on both Android phones and Android TV. The TV version is not a 2D conversion and must not switch to a block-based, voxel, pixel-art, Minecraft-like or Roblox-like presentation to gain performance.

Visual priorities:
- Smooth, rounded vehicle body and cabin silhouettes instead of a single rectangular body.
- Added rounded front fascia, aerodynamic side mirrors, metallic wheel hubs, smooth headlight lenses and rounded body-kit parts to improve vehicle definition without using voxel or cube-based art.
- Circuit barriers now use rounded capsule-style visible rails with separate box collision shapes; desert rocks and canyon arches also use smoother primitive silhouettes.
- Class-specific proportions for the ten handling classes so their silhouettes are not identical.
- Clear road surfaces, lane markings, biome landmarks and readable lighting.
- Clean upscaling: the TV preset now starts at 85% 3D render scale, with an 85% minimum with Compatibility-renderer bilinear upscaling; this avoids blocky pixel-art styling but may look softer than native resolution.
- TV profile remains conservative at 30 FPS with dynamic shadows and MSAA disabled by default; higher profiles can enable additional effects on capable devices.
- Keep particle counts controlled on low-memory devices. Drift smoke and boost exhaust must not become a requirement for gameplay readability.

The current procedural SphereMesh body/cabin and class proportions are an intermediate visual improvement, not finished production vehicle models. Detailed original vehicle meshes, UV textures, wheel wells, glass, lights and material passes remain future art work. Do not describe the current placeholders as final realistic cars.

## Driving and combat iteration

- Drift intensity now responds to speed, steering angle and available grip.
- Lateral slip is introduced progressively rather than relying only on yaw rotation.
- The chassis gets a small visual drift angle and rear-tire smoke is emitted only during sustained fast cornering.
- Wall/object impacts reduce forward speed according to impact severity, damp lateral/tangential movement, add a bounded rebound impulse and use a short recovery gate to prevent repeated frame-by-frame penalties.
- Activating the shield now clears existing slow, oil-traction and EMP effects as well as blocking new incoming effects for its active duration.
- Physical gamepad slots retain their J1–J4 assignment while a device remains connected, so disconnecting one controller no longer shifts every other player to a different slot.
- Split-screen camera requests resolve by the actual player number instead of assuming player slots are contiguous; this handles gaps such as J2 and J4 playing together.
- The main HUD and split-screen standings share one per-frame racer-group snapshot to avoid repeatedly querying the scene tree for each viewport.
- AI traffic detection is refreshed on a short interval instead of scanning all race cars every physics frame.
- EMP is a fourth pickup: it disrupts nearby rivals, cancels active boost and temporarily limits their speed. An active shield blocks EMP.
- AI can use EMP when a rival is within its tactical range, and uses its shield to clear active slow, oil-slip or EMP effects.
- AI tactical distance scans for EMP/Pulse are throttled to five checks per second and share one racer-list pass for both nearest-rival and nearest-human distances.
- Four reusable track hazard zones are placed on every generated circuit: two boost strips and two oil patches. Oil reduces speed and traction temporarily; a shield protects against its effect. Boost strips grant a short boost unless EMP is active. Each car has its own re-entry cooldown so one racer does not disable a hazard for everyone.

## Validation boundaries

Automated Godot headless checks cover script parsing, main-scene startup, gameplay helper logic, rounded vehicle mesh types, vehicle class silhouette differences, drift/collision calculations (including lateral impact damping), shield cleansing, AI defensive decisions, EMP/Pulse tactical ranges and the TV render-scale default.

These checks do not prove frame rate, visual quality, Android export success, GLES2 compatibility or operation on the physical TOKYO TV / Redmi phone. Hardware profiling and visual tuning are still required. The main Godot 4 project must not be assumed compatible with the TV's OpenGL ES 2.0 GPU; an isolated Godot 3.5.3 GLES2 renderer prototype now exists under `legacy_tv_gles2/`, but it is only a compatibility experiment, not a port or a TV hardware test.


## Diferencias de chasis por clase
Las diez clases aplican ahora un ajuste propio de respuesta visual de suspensión y balanceo de carrocería, además de velocidad, aceleración, frenado, dirección y agarre. Rally y Todoterreno usan una respuesta más suave y mayor balanceo; Hyperdeportivo y Prototipo de pista usan una respuesta más firme y menor balanceo. Son perfiles arcade iniciales, pendientes de calibración con mediciones en dispositivos reales.


## Validación de entradas y recuperación de perfil
El mando móvil ahora acepta únicamente valores booleanos reales para cada acción; cadenas como "false", números y objetos no se convierten silenciosamente en botones activos. El perfil de carrera también filtra el diccionario de victorias por evento al cargarlo, descartando identificadores vacíos, tipos incorrectos y contadores negativos para tolerar archivos guardados dañados.


## Nuevas superficies de circuito
Los circuitos ahora colocan seis zonas de efecto por vuelta en lugar de cuatro. Además de aceite y franjas de impulso, los trazados de montaña o con nieve pueden generar placas de hielo; los bosques, cañones y circuitos con lluvia pueden generar barro. Cada superficie aplica una pérdida temporal de velocidad y agarre con intensidad diferenciada, y el escudo evita esos efectos. Son zonas arcade discretas, no simulación física completa del terreno.


## Controller, camera and combat safeguards
- The phone controller rejects requests unless all eight control actions are present and each value is a real boolean. The browser controller sends the complete state on every update; incomplete or malformed clients cannot reserve player slots.
- Split-screen camera follow interpolation uses an exponential time-based blend. Automated checks compare the accumulated response at 30, 60 and 120 frames per second.
- The car accepts only the four defined power-up types (Pulse, Shield, Surge and EMP). Unknown pickup identifiers are rejected, and zero or negative effect durations cannot apply slow, EMP or shield status changes.
