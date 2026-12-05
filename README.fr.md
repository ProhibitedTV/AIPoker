# AI Poker / Rainline Room

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · **Français** · [Deutsch](README.de.md)

Traduction du [README original en anglais](README.md).

[![Python tests](https://github.com/ProhibitedTV/AIPoker/actions/workflows/python-tests.yml/badge.svg?branch=main)](https://github.com/ProhibitedTV/AIPoker/actions)

Rainline est un casino 3D cyberpunk conçu pour une diffusion avec OBS. Quatre androïdes jouent au Texas Hold’em avec des modèles Ollama exécutés en local. Le moteur Python distribue les cartes, applique les règles et détermine l’issue des mains. Godot lit un flux local destiné aux spectateurs et utilise une seule caméra pour montrer la table, les cartes privatives, les cartes communes et l’abattage. Le lanceur ne démarre ni OBS ni une diffusion publique.

![Salle de poker Rainline dans Godot : quatre androïdes autour d’une table holographique](docs/rainline-review/after/wide.png)

## Fonctionnalités disponibles sur `main`

- **Diffusion par défaut :** Hold’em à quatre, avec une fenêtre Godot en 1080p. Le lanceur limite le rendu à 30 images par seconde par défaut.
- **Interludes facultatifs :** blackjack, baccarat, machine à sous Orbit, jeu du menteur (Liar’s Dice), roulette européenne, craps et sic bo. Activez-les avec `--3d-side-tables`. Les modèles votent à la fin d’une main de Hold’em. Il faut une majorité stricte des sièges éligibles pour changer de table, et le joueur sélectionné peut encore refuser. Après chaque partie annexe, le programme revient au Hold’em.
- **Casino :** le club de poker et le bar de Mira-7 communiquent avec le Pit, l’Orbit Arcade, le Ghost Lounge et le Grand Concourse. Le trajet d’Atlas jusqu’à Orbit est animé ; la plupart des autres transitions utilisent encore des changements de plan. Les [salles réservées (en anglais)](docs/rainline-floor-plan.md) font partie du décor et n’offrent pas de tables jouables.
- **Éclairage :** `--rtx` active le profil Forward+, avec [éclairage architectural précalculé (en anglais)](docs/rainline-light-bake.md), halo lumineux et occlusion ambiante. Le moteur de rendu Compatibility est utilisé par défaut. Testez Godot, OBS et Ollama ensemble avant de laisser la diffusion tourner sans surveillance.

## Démarrer la diffusion 3D

Installez Python 3.10 ou une version ultérieure, [Ollama](https://ollama.com/) et Godot 4.7.2, la version utilisée pour les vérifications. Créez et activez un environnement virtuel, puis installez les dépendances :

```sh
python -m venv .venv
# Sous Windows, activez .venv/Scripts/activate ; sous Unix, utilisez source .venv/bin/activate.
python -m pip install -r requirements.txt
```

Démarrez Ollama si nécessaire et téléchargez un modèle si vous n’en avez pas encore. Pour un petit essai local, utilisez `ollama pull qwen2.5:0.5b`. Copiez `config.example.json` vers `config.json` pour choisir les modèles et personnalités de chaque siège et les paramètres du jeu. Depuis l’environnement Python actif, lancez :

```sh
python scripts/start_rainline.py
```

Pour utiliser l’éclairage Forward+, lancez la même diffusion avec `python scripts/start_rainline.py --rtx`. Omettez `--rtx` pour conserver le moteur de rendu Compatibility par défaut.

Si Godot n’est pas dans le PATH, ajoutez `--godot "/path/to/Godot"` et remplacez le chemin par celui du programme. Le lanceur démarre le moteur, vérifie que le flux spectateur qu’il a démarré est prêt et demande une fenêtre Godot de 1920×1080. Sur un bureau de 1920×1080, il utilise le plein écran sans bordures pour que les bords de la fenêtre ne réduisent pas la capture. Utilisez `--preview-720p` pour un aperçu local plus petit. Fermer Godot arrête le moteur lancé par la commande ; le lanceur ne remplace jamais un serveur déjà en cours d’exécution. Pour vérifier un flux déjà actif, y compris avec la méthode manuelle à deux terminaux, exécutez `python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765`.

Pour démarrer manuellement le moteur et le visualiseur, exécutez les commandes suivantes dans deux terminaux distincts :

```sh
python main.py --broadcast-3d
godot --resolution 1920x1080 --path godot-broadcast -- --live --capture-1080p
```

La première commande démarre le Hold’em à quatre. Le flux n’est accessible que depuis la machine locale, à l’adresse `http://127.0.0.1:8765/state`. La cadence des changements de plan est active et l’ancien visualiseur web est désactivé. Cette commande ne lance ni OBS ni une diffusion publique. Dans OBS, capturez la fenêtre Godot comme une seule source de 1920×1080. Commencez par un enregistrement local. La capture 3D ne remplace pas encore le mixeur audio de l’ancien visualiseur web ni le système vocal facultatif.

[Guide de répétition 3D avec OBS (en anglais)](docs/obs-3d.md)

[Aperçu Godot, diagnostic et commandes de capture (en anglais)](godot-broadcast/README.md)

Pour essayer les commandes de boissons passées par les modèles locaux et les jeux annexes sous surveillance, lancez le moteur avec :

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Sans ces options, la diffusion 3D standard reste sur le Hold’em. Consultez la [liste de vérification pour l’enregistrement (en anglais)](godot-broadcast/README.md#combined-rehearsal-rail-orders-and-3d-side-games) avant de laisser les jeux annexes tourner sans surveillance.

## Ancien visualiseur 2D

La source navigateur 2D d’OBS est obsolète pour les nouvelles installations. Les scènes existantes peuvent toujours utiliser `python main.py --headless --continuous-play` et `http://127.0.0.1:8765/overlay`. Le panneau de commande Qt (`python main.py`) reste disponible comme outil local. Le [guide du visualiseur 2D (en anglais)](docs/LEGACY_2D.md) décrit le profil pour navigateur, le lanceur Windows et l’audio propre au navigateur. Les deux modes utilisent le même port : arrêtez l’un avant de lancer l’autre.

## Vérifier et contribuer

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -m "not slow"
godot --headless --path godot-broadcast -- --smoke
python scripts/godot_feed_smoke.py
```

Développez les nouvelles fonctions du visualiseur dans `godot-broadcast/`. Conservez les règles du jeu dans `game.py` et les modifications du flux public dans le code Python partagé. Ainsi, il n’existe qu’un seul moteur de jeu et l’ancien visualiseur peut continuer à lire le même état.

Consultez le [guide de contribution](CONTRIBUTING.md), les [instructions de signalement privé des failles](SECURITY.md) et la [licence et provenance des ressources](docs/ASSET_PROVENANCE.md). Ces documents sont en anglais.
