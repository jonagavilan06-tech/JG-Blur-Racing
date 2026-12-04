# Modelo definitivo E46 — JG Blur Racing

## Estado
El GLB actual se conserva como placeholder. No se debe afirmar que es el E46 ni intentar corregir su silueta con primitivas, cajas flotantes o escalado.

## Prompt para generar el modelo
`Low-poly game-ready 3D coupe, E46 style 2-door race car, widebody, long hood, short deck, large rear wing, silver front splitter, royal blue #1A3FD6 body with silver diagonal stripes, silver mesh wheels, separate meshes for Body, Wing, Wheels, Glass, facing -Z forward, 1 unit = 1 meter, export GLB for Godot 4, PBR, mobile optimized`

## Requisitos
- Cupé alemán de dos puertas, proporciones tipo E46: capó largo, cabina baja, zaga corta y pasos de rueda ensanchados.
- Carrocería azul royal metalizada (#1A3FD6), franjas plateadas (#C0C8D0) integradas en la textura UV; no geometría superpuesta.
- Alerón azul oscuro (#0A1A6B), splitter delantero plateado y llantas mesh plateadas.
- Mallas separadas y nombradas: Body, Wing, Splitter, Wheels, Glass; idealmente Hood, Doors y Bumpers.
- Materiales PBR, UVs revisadas, normales correctas, pivote centrado y frente hacia -Z.
- GLB optimizado para Android/Godot 4, con malla limpia y polígonos razonables.
- Entregar vistas frontal, lateral y trasera para verificar la silueta antes de aprobar.

## Nota sobre gtr_livery.png
La textura incluida en `assets/cars/gtr_livery.png` es una base 1024x1024 azul/plata. La ubicación exacta de las franjas depende del UV layout del GLB. No garantiza una colocación correcta sobre el GLB placeholder; debe ajustarse a las islas UV del modelo definitivo antes de dar el coche por terminado.
