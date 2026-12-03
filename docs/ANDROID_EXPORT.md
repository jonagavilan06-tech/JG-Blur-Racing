# Configuración de exportación Android

El proyecto incluye el preset **Android - APK universal** en `export_presets.cfg`.

## Ajustes incluidos

- Identificador: `com.jgblur.racing`.
- Nombre de aplicación: JG Blur Racing.
- APK Android con arquitecturas ARMv7 y ARM64 habilitadas.
- Orientación horizontal (landscape).
- Android mínimo API 23 y objetivo API 35.
- Visibilidad para Android TV activada.
- Permisos de red `INTERNET`, `ACCESS_NETWORK_STATE` y `ACCESS_WIFI_STATE` para el servidor local del mando móvil y la detección de conectividad.
- Vibración habilitada para futuras respuestas hápticas compatibles.

El preset no contiene claves privadas, contraseñas ni rutas locales de exportación. La automatización de GitHub Actions instala OpenJDK 17, Android SDK y las plantillas exactas de Godot 4.4.1 para producir una APK de depuración.

## Requisitos para generar el APK

1. Abrir el proyecto con Godot 4.4.1 (o la versión exacta de validación del proyecto).
2. Instalar las plantillas de exportación Android correspondientes a esa misma versión.
3. Configurar OpenJDK 17 y Android SDK desde Editor > Editor Settings > Android.
4. En GitHub, abrir Actions y entrar en la ejecución más reciente de **Android game project validation and APK**. Si todos los pasos terminan correctamente, descargar el artefacto **JG-Blur-Racing-Android-debug**; dentro estará `JG-Blur-Racing-debug.apk`.
5. Instalar esa APK de depuración en un teléfono Android para las primeras pruebas. La compilación automática no instala ni prueba el juego en el dispositivo.
6. En teléfonos, comprobar que los controles táctiles se adapten a la orientación y al tamaño de pantalla; el juego se configura en horizontal.

La documentación de Godot 4.4 especifica OpenJDK 17, Android SDK y plantillas de exportación coincidentes. El preset por sí solo no instala esos componentes ni demuestra que el APK se haya generado.

## Compatibilidad y límites

- El preset incluye ARMv7 y ARM64 para cubrir más dispositivos, pero la compatibilidad final depende del mínimo Android exigido por las plantillas de Godot y del soporte gráfico del dispositivo.
- Android 7.0 (API 24) cumple el mínimo de sistema operativo de Godot 4.4 Compatibility. Sin embargo, el televisor informado usa una GPU Mali-450 y OpenGL ES 2.0; Godot 4 Compatibility necesita OpenGL ES 3.0. Por ello, el sistema operativo del TV no es el único obstáculo: el soporte gráfico actual hace probable que esta versión no pueda ejecutarse en ese televisor sin cambiar de motor/renderizador o probar una ruta compatible distinta.
- El modo de renderizado sigue siendo GL Compatibility. No garantiza soporte para todas las GPU antiguas.
- La conexión de teléfonos usa la red Wi-Fi local; el televisor y los teléfonos deben estar en la misma red. No requiere un servidor externo.
- GitHub Actions ahora ejecuta la exportación real después de las pruebas automatizadas y publica la APK como artefacto descargable durante 14 días. Solo se considera generada cuando el paso **Export debug APK for Android phones** termina correctamente y el artefacto aparece en esa ejecución.

## Referencias

- [Exportar para Android en Godot 4.4](https://docs.godotengine.org/es/4.4/tutorials/export/exporting_for_android.html)
- [Opciones de exportación Android](https://docs.godotengine.org/es/4.x/classes/class_editorexportplatformandroid.html)


## Nota importante sobre el televisor TOKYO
El Android 7.0 del televisor cumple la versión mínima del sistema operativo para Godot 4.4 Compatibility, pero el dato de OpenGL ES 2.0/Mali-450 informado para ese equipo está por debajo del requisito OpenGL ES 3.0. No se debe generar ni prometer una versión compatible con ese TV basándose solo en que tiene Android 7.0. La alternativa técnica requiere una evaluación separada (por ejemplo, una rama basada en Godot 3.x/GLES2) y no es una simple opción de exportación.

## Alcance Android exclusivo

El proyecto se desarrolla y publica únicamente para teléfonos Android y Android TV. No existe preset de exportación para Windows. El APK Android es el único formato de entrega previsto.


## Interfaz móvil

- La orientación de juego está fijada en horizontal para aprovechar la pantalla durante las carreras.
- Los controles táctiles se escalan según el tamaño disponible y se reconstruyen al cambiar la resolución u orientación: dirección, freno, acelerador, boost, poder, cámara y pausa.
- El panel de gráficos ajusta su tamaño a pantallas Android pequeñas.
- La configuración de exportación no sustituye la prueba de instalación ni la comprobación de controles en teléfonos reales.


## Perfiles gráficos según dispositivo

- En un teléfono Android con pantalla táctil, el perfil inicial es EQUILIBRADO.
- En Android TV y pantallas sin entrada táctil, el perfil inicial es TV - RENDIMIENTO.
- El jugador puede modificar escala 3D, límite de FPS, sombras y MSAA. El perfil no mide automáticamente la potencia ni garantiza una tasa concreta de fotogramas.
