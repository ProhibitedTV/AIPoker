# Rainline: iluminación arquitectónica precalculada

[English](rainline-light-bake.md) · **Español** · [Português (Brasil)](rainline-light-bake.pt-BR.md)

Forward+ (`python scripts/start_rainline.py --rtx`) aplica los datos de LightmapGI de Godot incluidos a 56 superficies estáticas entre suelos, paredes y techos. Las obras, los letreros, las tragamonedas, las cartas, las mesas, los personajes y sus luces dinámicas siguen funcionando igual. Las 20 luces de relleno adicionales solo existen en el entorno de precálculo. La emisión no crea esas luces ni activa la iluminación global en tiempo real. El pasillo gana luz con relleno localizado, no con un aumento de exposición de todo el casino.

El motor Compatibility no cambia. Usa `--rtx --no-baked-venue` para comparar con la iluminación arquitectónica sin precálculo, manteniendo los demás efectos de Forward+. Si faltan los datos incluidos o no coinciden con el plano, Forward+ advierte del problema y sigue con iluminación en tiempo real. Las pruebas nativas de CI exigen que se carguen los datos incluidos.

## Regenerar fuera de una emisión en directo

1. Copia `scripts/rainline_bake_workshop` a un directorio temporal fuera del repositorio local. No abras la plantilla en su ubicación original.
2. Genera la escena que se usa únicamente para el precálculo y la huella del plano con Godot 4.7.2: `godot --headless --path godot-broadcast -- --stage-light-bake=/absolute/workshop/venue.tscn`.
3. Abre el entorno de precálculo en el editor con Vulkan: `godot --editor --disable-render-loop --rendering-method mobile --language en --path /absolute/workshop venue.tscn`. El entorno activa la herramienta **Bake Lightmaps** de Godot. Si funciona, se muestra `LIGHTMAP_BUNDLE: 0` y `venue.res` contiene todos los datos necesarios.
4. Coloca `venue.res` y `venue.sha256` en `godot-broadcast/local-bake/` (directorio excluido de Git). Para previsualizarlos, añade `--preview-light-bake=res://local-bake/venue.res` después de `--` en la orden de Godot.
5. Compara Grand Concourse, The Pit y las salas con arte usando las mismas cámaras. Revisa la exposición del suelo, las uniones, los umbrales de las salas oscuras, la legibilidad de las mesas y que los letreros animados no hayan cambiado. Una vez aceptados, copia esos mismos archivos como `godot-broadcast/lighting/rainline.res` y `godot-broadcast/lighting/rainline.sha256`.

Vulkan por software permite verificar el resultado visual, pero no el rendimiento de la RTX 3060. La validación en Anubis todavía requiere una grabación local en OBS con un modelo de Ollama cargado en memoria. Antes de considerar 60 FPS, compara los perfiles a 30 FPS, los fotogramas perdidos por renderizado o codificación y el tiempo de respuesta del modelo.

[Plano de referencia del casino](rainline-floor-plan.es.md) · [Ensayo 3D con OBS](obs-3d.es.md)
