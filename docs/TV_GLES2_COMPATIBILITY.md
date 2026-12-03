# Legacy Android TV renderer investigation

## Decision

Do not change the main project renderer or engine version blindly. The current game remains on Godot 4.4.1 with the Compatibility renderer while a separate minimal GLES2 feasibility prototype is evaluated.

## Hardware constraint

The target TOKYO television reports Android 7.0 and Mali-450 with OpenGL ES 2.0. Godot 4 Compatibility requires OpenGL ES 3.0 on Android, so the current renderer cannot be treated as compatible with this television. Lowering the 3D render scale, disabling shadows or selecting the TV performance preset cannot replace a missing graphics API.

## Candidate legacy route

Godot 3.5 provides a GLES2 renderer for Android and documents GLES2 as suitable for modest 2D/3D mobile projects. This makes it a plausible candidate for a separate legacy-TV build, but it is not a drop-in renderer switch for this Godot 4 project.

The official Godot 3.5 documentation notes GLES2-specific rendering limits, including particle and shader differences. Godot 4 and Godot 3 also use different scene classes and APIs. A port would need explicit replacements for the current Godot 4 scene, vehicle, material, camera, environment, particle, input and rendering code.

## Recommended validation sequence

1. Create a separate minimal Godot 3.5 GLES2 test project; do not overwrite the main Godot 4 branch.
2. Export a tiny Android APK using ARMv7 and install it on the target TV.
3. Confirm that the renderer starts, the display is stable, and a simple 3D scene renders without driver errors.
4. Measure memory, frame pacing and temperature on the television.
5. Only if that proof passes, estimate and begin a dedicated Godot 3.5 port of the core race loop.
6. Keep Godot 4 as the modern-phone build unless testing shows a better single-engine strategy.

## Known trade-off

A separate Godot 3.5 route means maintaining two engine branches or eventually sharing gameplay data while keeping engine-specific scripts separate. It increases maintenance and feature-porting work. It may be the only practical route for the GLES2 television, but no compatibility claim is made until the APK is tested on the actual device.

## References

- Godot 4.4 system requirements: https://docs.godotengine.org/en/4.4/about/system_requirements.html
- Godot 3.5 mobile rendering limitations: https://docs.godotengine.org/en/3.5/tutorials/platform/mobile_rendering_limitations.html
- Godot 3.5 GLES2/GLES3 differences: https://docs.godotengine.org/en/3.5/tutorials/rendering/gles2_gles3_differences.html
- Android Developers, Godot renderer options: https://developer.android.com/games/engines/godot/godot-renderers

## Isolated Godot 3 GLES2 prototype

A separate proof-of-concept now lives in `legacy_tv_gles2/` and is validated with Godot 3.5.3 using the GLES2 renderer. It contains a simple rounded 3D car, road, camera, lighting and environment props. Its dedicated workflow checks import and startup independently from the Godot 4 main project. This is only a renderer compatibility experiment: it is not a port of the full game, does not export an APK, and does not prove that the TOKYO TV can run the final game. The main Godot 4 project remains unchanged.
