# Rainline: plano de referencia del casino

[English](rainline-floor-plan.md) · **Español** · [Português (Brasil)](rainline-floor-plan.pt-BR.md)

Una escena continua y un solo sistema de coordenadas. Incorpora dentro de este espacio los próximos juegos, personajes, sonidos y elementos de arquitectura. No dupliques el edificio ni crees otra versión solo para añadir una sala o un juego.

La sala de póquer original y el bar de Mira-7 no cambian de sitio. The Pit, Orbit Arcade, Ghost Lounge, las obras instaladas y la ruta aprobada de Atlas a Orbit conservan su posición, rotación y escala en el mundo. El antiguo muro del fondo ahora se abre al Grand Concourse y a cinco salas reservadas. La ampliación mide unos 22 m de ancho por 22 m de fondo; el plano no presupone puertas de acceso público ni ascensores.

![Esquema de las salas, no una captura del juego](rainline-masterplan.svg)

| ID estable | Uso | Qué está activo hoy |
| --- | --- | --- |
| Sala original | Hold’em, zona de llegada y Mira-7 | Póquer y servicio en la mesa |
| `pit` | Zona de juegos de mesa | Blackjack, bacará, ruleta, craps y Sic Bo |
| `arcade` | Juegos electrónicos | Orbit |
| `ghost` | Juego de engaño y estrategia | Liar’s Dice |
| `salon` | Variantes de cartas | Dos espacios reservados para mesas de Omaha y póquer de descarte |
| `switchyard` | Juegos rotativos y zona de exposición | Dos espacios reservados |
| `vault` | Espacio para partidas competitivas y mesas privadas | Dos espacios reservados |
| `house` | Espacio para personal, crupieres, clientes y servicio | Dos espacios reservados |
| `court` | Sala social y de eventos al final del recorrido | Dos espacios reservados |

Las salas reservadas son decorado, no juegos seleccionables. Los dos espacios para mesas de cada sala no añaden reglas, personajes, navegación ni cambios de cámara. Atlas sigue recorriendo la ruta aprobada de Orbit. Los nuevos accesos son recorridos estáticos verificados, no nuevas animaciones de desplazamiento.

## Dónde situar el trabajo futuro

Usa los identificadores e índices de las posiciones de [`venue_masterplan.gd`](../godot-broadcast/venue_masterplan.gd). Toda tarea que añada un juego, un recorrido guionizado, un recurso específico de una sala o sonido espacial debe indicar la sala, el espacio para la mesa y el margen que necesita. No reutilices posiciones ocupadas por mesas activas. Todas las dimensiones están en metros. El eje `x` cruza el casino, `z` sigue el pasillo principal e `y` apunta hacia arriba.

Mantén continuos el pasillo original y los umbrales. Registra el espacio que ocupa el mobiliario antes de convertir un acceso en una ruta navegable. La prueba de arranque nativa comprueba toda la línea central de acceso a cada espacio reservado con un radio de 0,42 m, incluidos el encuentro entre las construcciones y el paso junto a los muros y muebles existentes. Si un cambio necesita modificar la geometría más allá del perímetro, actualiza este plano antes de mover elementos ya disponibles.

Revisa vistas reales en Godot con el conjunto de capturas `masterplan` de `scripts/rainline_capture_review.py`. El director en directo no usa esas cámaras de revisión. Las salas nuevas no añaden mapas de sombras dinámicos y mantienen el límite de 30 FPS del visor y el perfil RTX opcional. Una captura nativa no mide el rendimiento de la RTX 3060 ni de OBS.

[Iluminación arquitectónica precalculada](rainline-light-bake.es.md)
