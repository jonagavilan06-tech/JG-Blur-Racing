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
- Adaptive graphics profiles for low-, mid-, and high-performance devices.
- 60 FPS is a performance goal on capable hardware, not a universal guarantee.

## Core gameplay
- Arcade driving, rival racers, fictional power-ups, collisions, events, championships, and progression.
- Single-player and multiplayer modes.
- Split-screen is a target for compatible PC/TV hardware; player count and performance must be validated per platform.
- Configurable camera and control settings.

## Garage and progression
- Broad visual customization: paint, wheels, body parts, bumpers, skirts, hood, spoilers, ride height/suspension, windows, neon, and original decals.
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
- Repository connected and readable/writable through the authorized GitHub integration.
- This specification is the initial planning baseline; no playable game build is claimed yet.
