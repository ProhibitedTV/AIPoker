# Rainline 3D: ensayo local con OBS

[English](obs-3d.md) · **Español** · [Português (Brasil)](obs-3d.pt-BR.md) · [Français](obs-3d.fr.md) · [Deutsch](obs-3d.de.md)

## 1. Iniciar Rainline

Instala Python, Ollama y Godot siguiendo la [guía de instalación](../README.es.md). Desde la raíz del repositorio, con el entorno de Python activo y Ollama en ejecución, inicia Hold’em:

```sh
python scripts/start_rainline.py
```

Usa `--godot "/path/to/Godot"` si Godot no está en PATH y sustituye la ruta por la de tu instalación. Al cerrar la ventana de Godot, solo se detiene el motor que inició el lanzador. Usa `--preview-720p` para una vista previa más pequeña, no para validar la captura a 1080p.

Para usar el perfil Vulkan Forward+ con iluminación arquitectónica precalculada, resplandor y oclusión ambiental, ejecuta:

```sh
python scripts/start_rainline.py --rtx
```

Ambos perfiles tienen un límite predeterminado de 30 FPS. Empieza por ahí si la GPU también ejecuta OBS y Ollama. Omite `--rtx` para comparar con el modo Compatibility; usa `--rtx --no-baked-venue` para aislar la iluminación precalculada sin desactivar los demás efectos de Forward+. Cambia un ajuste cada vez. Las pruebas con renderizado por software no miden el rendimiento de tu GPU.

## 2. Capturar una sola ventana de Godot

1. Configura el lienzo y la salida de OBS a 1920×1080 y 30 FPS para que la prueba sea comparable.
2. Añade una sola fuente de **Captura de juego** o **Captura de ventana**, la que funcione en tu instalación de OBS, y selecciona la ventana de Godot. No necesitas una fuente por cámara. Comprueba que la vista previa llene el lienzo sin recortes.
3. Elige **Iniciar grabación**, no **Iniciar transmisión**. Deja que se juegue una mano completa hasta la revelación final. Al reproducirla, comprueba que se lean bien la mesa, las cartas privadas, los indicadores de la acción y el resultado. Comprueba el audio por separado: la versión 3D no hereda automáticamente la música ni las voces del visor anterior de navegador.
4. Con OBS todavía grabando, cierra y vuelve a abrir Rainline. Si OBS no vuelve a capturar automáticamente la nueva ventana de Godot, selecciónala otra vez. Confirma que se reanuden los datos y se vea la siguiente mano. En **Estadísticas** de OBS, comprueba los fotogramas perdidos por retraso de renderizado y los omitidos por retraso de codificación. Anota también el tiempo de respuesta del modelo.

## 3. Ensayar los juegos secundarios opcionales

Cuando Hold’em funcione de forma estable, inicia otra sesión con los juegos secundarios y los pedidos de bebidas activados:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Al terminar una mano de Hold’em, se necesita una mayoría estricta de los asientos elegibles para cambiar de mesa. Si la votación sale adelante, el modelo elegido aún puede rechazar la partida. Si hay un cambio, comprueba que se lea el resultado del juego secundario y que la cámara vuelva a Hold’em. Un ensayo breve no garantiza una transmisión sin supervisión.

## Solución de problemas

- **El flujo de datos parece detenido:** Comprueba que esta sesión utilice el puerto `8765`. El lanzador no reemplaza un servidor en ejecución. Ejecuta la comprobación sobre el flujo activo:

```sh
python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765
```

- **¿Quieres probar sin OBS ni Ollama?** Libera el puerto `8765` (cierra el lanzador primero) y ejecuta estas comprobaciones locales del motor y Godot. Usan decisiones fijas en lugar de inferencia en vivo y no prueban la captura de OBS ni el rendimiento de la GPU:

```sh
python scripts/godot_feed_smoke.py
python scripts/godot_rainline_rehearsal.py
```

[Referencia completa de Godot (en inglés)](../godot-broadcast/README.md) · [Perfiles de iluminación e iluminación precalculada (en inglés)](rainline-light-bake.md)
