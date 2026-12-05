# AI Poker / Rainline Room

[English](README.md) · **Español** · [Português (Brasil)](README.pt-BR.md) · [Français](README.fr.md) · [Deutsch](README.de.md)

Esta es una traducción del [README original en inglés](README.md).

[![Python tests](https://github.com/ProhibitedTV/AIPoker/actions/workflows/python-tests.yml/badge.svg?branch=main)](https://github.com/ProhibitedTV/AIPoker/actions)

Rainline es un casino 3D de estética cyberpunk pensado para emitir con OBS. Cuatro androides juegan al Texas Hold’em con modelos locales de Ollama. El motor en Python reparte las cartas, aplica las reglas y resuelve las manos; Godot lee un flujo local para espectadores y usa una sola cámara para mostrar la mesa, las cartas privadas, las comunitarias y la revelación final. El lanzador no inicia OBS ni una emisión pública.

![Sala de póquer de Rainline en Godot, con cuatro androides alrededor de una mesa holográfica](docs/rainline-review/after/wide.png)

## Qué funciona en `main`

- **Emisión predeterminada:** Hold’em de cuatro asientos con un visor de Godot a 1080p. El lanzador limita el visor a 30 FPS de forma predeterminada.
- **Pausas opcionales:** Blackjack, bacará, tragamonedas Orbit, dados mentirosos (Liar’s Dice), ruleta europea, craps y Sic Bo. Actívalas con `--3d-side-tables`. Los modelos votan al terminar la mano de Hold’em. Se necesita una mayoría estricta de los asientos elegibles para cambiar de mesa y el jugador elegido aún puede rechazar la partida. Al terminar la ronda secundaria se vuelve a Hold’em.
- **Casino:** El club de póquer y el bar de Mira-7 conectan con The Pit, Orbit Arcade, Ghost Lounge y Grand Concourse. Atlas puede caminar hasta Orbit; la mayoría de las demás transiciones siguen usando cortes de cámara. Las [salas reservadas (en inglés)](docs/rainline-floor-plan.md) son parte del decorado y no tienen mesas jugables.
- **Iluminación:** `--rtx` activa el perfil Forward+ con [iluminación arquitectónica precalculada (en inglés)](docs/rainline-light-bake.md), resplandor y oclusión ambiental. Compatibility es el modo predeterminado. Prueba Godot, OBS y Ollama juntos antes de confiar en una transmisión sin supervisión.

## Iniciar la retransmisión en 3D

Instala Python 3.10 o posterior, [Ollama](https://ollama.com/) y Godot 4.7.2, la versión usada para las comprobaciones. Crea y activa un entorno virtual e instala las dependencias de ejecución:

```sh
python -m venv .venv
# En Windows, activa .venv/Scripts/activate. En Unix, ejecuta source .venv/bin/activate.
python -m pip install -r requirements.txt
```

Inicia Ollama si aún no se está ejecutando. Si no tienes un modelo instalado, descarga uno. Para una prueba local ligera, usa `ollama pull qwen2.5:0.5b`. Copia `config.example.json` a `config.json` para elegir el modelo y la personalidad de cada asiento y ajustar la partida. Con el entorno de Python activo, ejecuta:

```sh
python scripts/start_rainline.py
```

Para usar la iluminación de Forward+, inicia la misma emisión con `python scripts/start_rainline.py --rtx`. Omite `--rtx` para volver al modo Compatibility predeterminado.

Si Godot no está en PATH, añade `--godot "/path/to/Godot"` y sustituye la ruta por la de tu instalación. El lanzador inicia el motor, comprueba que su flujo de datos para espectadores esté listo y solicita una ventana de Godot de 1920×1080. En un escritorio de 1920×1080 usa pantalla completa sin bordes para que el marco de la ventana no reduzca el área de captura. Usa `--preview-720p` si prefieres una vista previa local más pequeña. Al cerrar Godot, se detiene el motor que inició el lanzador, sin reemplazar nunca un servidor que ya esté en ejecución. Para comprobar un flujo ya activo, incluso con la configuración manual de dos terminales, ejecuta `python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765`.

Para iniciar el motor y el visor manualmente, ejecuta estos comandos en terminales separadas:

```sh
python main.py --broadcast-3d
godot --resolution 1920x1080 --path godot-broadcast -- --live --capture-1080p
```

El primer comando inicia una partida de Hold’em de cuatro asientos. Los datos solo están disponibles en el propio equipo, en `http://127.0.0.1:8765/state`. El ritmo de los cambios de cámara está activado y el visor antiguo de navegador, desactivado. No se inicia OBS ni una emisión pública. En OBS, captura la ventana de Godot como una sola fuente de 1920×1080. Empieza con una grabación local. La captura en 3D aún no sustituye al mezclador de audio del visor antiguo ni al sistema de voces opcional.

[Guía de ensayo 3D con OBS](docs/obs-3d.es.md)

[Vista previa, diagnóstico y comandos de captura de Godot (en inglés)](godot-broadcast/README.md)

Para probar bajo supervisión los pedidos de bebidas realizados por los modelos locales y los juegos secundarios, inicia el motor así:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Sin estas opciones, la retransmisión en 3D se mantiene en Hold’em. Consulta la [lista de comprobación para el ensayo de grabación (en inglés)](godot-broadcast/README.md#combined-rehearsal-rail-orders-and-3d-side-games) antes de dejar los juegos adicionales funcionando sin supervisión.

## Visor 2D antiguo

La fuente de navegador 2D de OBS está obsoleta para configuraciones nuevas. Las escenas existentes aún pueden usar `python main.py --headless --continuous-play` y `http://127.0.0.1:8765/overlay`. El panel de control de Qt (`python main.py`) sigue disponible como herramienta local. La [guía del visor 2D antiguo (en inglés)](docs/LEGACY_2D.md) explica la configuración de navegador, el lanzador para Windows y el audio exclusivo del navegador. Los dos modos usan el mismo puerto: detén uno antes de iniciar el otro.

## Comprobar y contribuir

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -m "not slow"
godot --headless --path godot-broadcast -- --smoke
python scripts/godot_feed_smoke.py
```

Implementa las nuevas funciones del visor en `godot-broadcast/`. Mantén las reglas en `game.py` y los cambios del flujo de datos para espectadores en el código compartido de Python. Así se conserva un solo motor y el visor antiguo puede seguir leyendo el mismo estado.

Consulta las [pautas para contribuir](CONTRIBUTING.md), cómo [notificar problemas de seguridad en privado](SECURITY.md) y la [licencia y procedencia de los recursos](docs/ASSET_PROVENANCE.md). Estos documentos están en inglés.
