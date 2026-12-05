# Rainline 3D: lokale Aufnahmeprobe mit OBS

[English](obs-3d.md) · [Español](obs-3d.es.md) · [Português (Brasil)](obs-3d.pt-BR.md) · [Français](obs-3d.fr.md) · **Deutsch**

## 1. Rainline starten

Installiere Python, Ollama und Godot nach der [Einrichtungsanleitung](../README.de.md). Starte Hold’em aus dem Stammordner des Repositorys, während die Python-Umgebung aktiv ist und Ollama läuft:

```sh
python scripts/start_rainline.py
```

Wenn Godot nicht im PATH steht, verwende `--godot "/path/to/Godot"` und ersetze den Pfad durch den Pfad zur Godot-Datei. Beim Schließen des Godot-Fensters wird nur der vom Startskript gestartete Engine-Prozess beendet. `--preview-720p` ist für eine kleinere Vorschau gedacht, nicht zur Überprüfung von 1080p.

Für Forward+ mit Vulkan, vorberechneter Architekturbeleuchtung, Bloom und Umgebungsverdeckung verwende:

```sh
python scripts/start_rainline.py --rtx
```

Beide Profile sind standardmäßig auf 30 FPS begrenzt. Beginne damit, wenn OBS und Ollama dieselbe GPU nutzen. Lass `--rtx` weg, um mit dem Kompatibilitätsrenderer zu vergleichen. Mit `--rtx --no-baked-venue` kannst du die vorberechnete Beleuchtung abschalten und die übrigen Forward+-Effekte beibehalten. Ändere jeweils nur eine Einstellung. Tests mit Software-Rendering messen nicht die Leistung deiner GPU.

## 2. Ein einziges Godot-Fenster erfassen

1. Stelle in OBS die Leinwand und die Ausgabe für einen direkten Vergleich auf 1920×1080 und 30 FPS ein.
2. Füge je nach deiner OBS-Einrichtung eine Quelle vom Typ **Spielaufnahme** oder **Fensteraufnahme** hinzu und wähle das Godot-Fenster. Du brauchst keine eigene Quelle pro Kamera. Prüfe, ob die Vorschau die Leinwand vollständig und ohne abgeschnittene Ränder ausfüllt.
3. Wähle **Aufnahme starten**, nicht den Schalter für den Stream. Lass eine Hand bis zum Showdown laufen. Prüfe in der Aufzeichnung, ob Tisch, verdeckte Spielerkarten, Aktionsanzeigen und Ergebnis gut erkennbar sind. Prüfe den Ton separat: Die 3D-Ansicht übernimmt Musik oder Stimmen aus der alten Browser-Ansicht nicht automatisch.
4. Beende und starte Rainline neu, während OBS weiter aufzeichnet. Wähle das neue Godot-Fenster erneut aus, wenn OBS es nicht automatisch erfasst. Prüfe, ob der Feed weiterläuft und die nächste Hand sichtbar ist. Prüfe in der OBS-**Statistik**, ob wegen Rendering-Verzögerungen Bilder fehlen oder wegen Kodierungsverzögerungen Bilder übersprungen wurden. Notiere auch die Antwortzeit des Modells.

## 3. Optionale Zwischenspiele testen

Sobald Hold’em stabil läuft, starte eine eigene Sitzung mit aktivierten Zwischenspielen und Getränkebestellungen:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Nach einer abgeschlossenen Hold’em-Hand muss mehr als die Hälfte der stimmberechtigten Plätze für einen Tischwechsel stimmen. Auch bei einem erfolgreichen Votum kann das ausgewählte Modell die Teilnahme ablehnen. Wenn gewechselt wird, prüfe, ob das Ergebnis des Zwischenspiels lesbar ist und die Kamera zu Hold’em zurückkehrt. Eine kurze Probe belegt nicht, dass ein unbeaufsichtigter Stream zuverlässig läuft.

## Fehlerbehebung

- **Der Feed scheint eingefroren zu sein:** Prüfe, ob diese Sitzung den Port `8765` nutzt. Das Startskript ersetzt keinen anderen Server. Führe die Startprüfung für den laufenden Feed aus:

```sh
python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765
```

- **Du möchtest ohne OBS oder Ollama testen?** Gib den Port `8765` frei, indem du zuerst das Startskript beendest, und führe dann diese lokalen Prüfungen der Engine und Godot aus. Sie nutzen feste Entscheidungen statt Live-Inferenz und testen weder die OBS-Aufnahme noch die GPU-Leistung:

```sh
python scripts/godot_feed_smoke.py
python scripts/godot_rainline_rehearsal.py
```

[Vollständige Godot-Referenz (Englisch)](../godot-broadcast/README.md) · [Profile und vorberechnete Beleuchtung (Englisch)](rainline-light-bake.md)
