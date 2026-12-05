# Rainline 3D : répétition locale avec OBS

[English](obs-3d.md) · [Español](obs-3d.es.md) · [Português (Brasil)](obs-3d.pt-BR.md) · **Français** · [Deutsch](obs-3d.de.md)

## 1. Démarrer Rainline

Suivez le [guide d’installation](../README.fr.md) pour installer Python, Ollama et Godot. Depuis la racine du dépôt, avec l’environnement Python actif et Ollama en cours d’exécution, lancez le Hold’em :

```sh
python scripts/start_rainline.py
```

Si Godot n’est pas dans le PATH, utilisez `--godot "/path/to/Godot"` en remplaçant le chemin par celui de l’exécutable. Fermer la fenêtre Godot arrête uniquement le moteur démarré par le lanceur. `--preview-720p` sert à afficher un aperçu plus petit, pas à valider le 1080p.

Pour utiliser le profil Forward+ avec Vulkan, éclairage architectural précalculé, halo lumineux et occlusion ambiante, lancez :

```sh
python scripts/start_rainline.py --rtx
```

Les deux profils sont limités par défaut à 30 images par seconde. Commencez à cette cadence si OBS et Ollama utilisent aussi le GPU. Omettez `--rtx` pour comparer avec le moteur Compatibility. Utilisez `--rtx --no-baked-venue` pour désactiver l’éclairage précalculé sans modifier les autres effets Forward+. Ne changez qu’un réglage à la fois. Les tests avec rendu logiciel ne mesurent pas les performances de votre GPU.

## 2. Capturer une seule fenêtre Godot

1. Pour comparer à réglages identiques, configurez la toile et la sortie OBS en 1920×1080 à 30 images par seconde.
2. Ajoutez une seule source **Capture de jeu** ou **Capture de fenêtre**, selon celle qui fonctionne dans votre installation d’OBS, et sélectionnez la fenêtre Godot. Il n’est pas nécessaire d’ajouter une source par caméra. Vérifiez que l’aperçu remplit la toile sans rognage.
3. Choisissez **Démarrer l’enregistrement**, pas le bouton qui lance le stream. Laissez une main se dérouler jusqu’à l’abattage. En relisant la vidéo, vérifiez la lisibilité de la table, des cartes privatives, des indicateurs d’action et du résultat. Vérifiez le son séparément : la 3D ne reprend pas automatiquement la musique ou les voix de l’ancien habillage web.
4. Sans arrêter l’enregistrement OBS, arrêtez puis relancez Rainline. Si OBS ne retrouve pas la nouvelle fenêtre Godot, sélectionnez-la de nouveau. Vérifiez que le flux reprend et que la main suivante est visible. Dans les **Statistiques** d’OBS, vérifiez les images manquées à cause de retards de rendu et les images sautées à cause de retards d’encodage. Notez aussi le temps de réponse du modèle.

## 3. Répéter les jeux annexes facultatifs

Une fois le Hold’em stable, démarrez une autre session avec les jeux annexes et les commandes de boissons activés :

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Après la fin d’une main de Hold’em, il faut une majorité stricte des sièges éligibles pour changer de table. Même si le vote est favorable, le modèle sélectionné peut refuser de jouer. S’il y a un changement, vérifiez la lisibilité du résultat et le retour de la caméra au Hold’em. Une courte répétition ne suffit pas à valider une diffusion sans surveillance.

## Dépannage

- **Le flux semble bloqué :** vérifiez que cette session utilise bien le port `8765`. Le lanceur ne remplace pas un autre serveur. Lancez la vérification préalable sur le flux actif :

```sh
python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765
```

- **Vous voulez tester sans OBS ni Ollama ?** Libérez le port `8765` en arrêtant d’abord le lanceur, puis lancez ces vérifications locales du moteur et de Godot. Elles utilisent des décisions fixes plutôt que des réponses de modèles en direct et ne testent ni la capture OBS ni les performances du GPU :

```sh
python scripts/godot_feed_smoke.py
python scripts/godot_rainline_rehearsal.py
```

[Référence Godot complète (en anglais)](../godot-broadcast/README.md) · [Profils et précalcul de l’éclairage (en anglais)](rainline-light-bake.md)
