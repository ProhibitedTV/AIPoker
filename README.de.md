# AI Poker / Rainline Room

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Français](README.fr.md) · **Deutsch**

Übersetzung der [englischen README](README.md).

[![Python tests](https://github.com/ProhibitedTV/AIPoker/actions/workflows/python-tests.yml/badge.svg?branch=main)](https://github.com/ProhibitedTV/AIPoker/actions)

Rainline ist ein Cyberpunk-Casino in 3D für die Übertragung mit OBS. Vier Androiden spielen Texas Hold’em mit lokal ausgeführten Ollama-Modellen. Die Python-Engine teilt die Karten aus, setzt die Spielregeln durch und wertet die Hände aus. Godot liest einen lokalen Zuschauer-Feed und zeigt mit einer einzigen Kamera den Tisch, die verdeckten Karten der Spieler, die Gemeinschaftskarten und den Showdown. Das Startskript öffnet weder OBS noch einen öffentlichen Stream.

![Rainlines Pokerraum in Godot: Vier Androiden sitzen an einem holografischen Tisch](docs/rainline-review/after/wide.png)

## Was auf `main` funktioniert

- **Standardprogramm:** Hold’em für vier Spieler in einem Godot-Fenster mit 1080p. Standardmäßig begrenzt das Startskript die Anzeige auf 30 Bilder pro Sekunde.
- **Optionale Zwischenspiele:** Blackjack, Baccara, Orbit-Spielautomat, Liar’s Dice, europäisches Roulette, Craps und Sic Bo. Mit `--3d-side-tables` werden sie aktiviert. Nach einer abgeschlossenen Hold’em-Hand stimmen die Modelle ab. Für einen Wechsel muss mehr als die Hälfte der stimmberechtigten Plätze zustimmen. Der ausgewählte Spieler kann dennoch ablehnen. Nach jeder Nebenrunde geht es zurück zu Hold’em.
- **Casino:** Der Pokerclub und die Bar von Mira-7 sind mit dem Pit, der Orbit Arcade, der Ghost Lounge und der Grand Concourse verbunden. Atlas’ Weg zu Orbit ist animiert; die meisten anderen Übergänge erfolgen per Schnitt. Die [reservierten Räume (Englisch)](docs/rainline-floor-plan.md) gehören zur Kulisse und bieten noch keine spielbaren Tische.
- **Beleuchtung:** `--rtx` schaltet das Forward+-Profil mit [vorberechneter Architekturbeleuchtung (Englisch)](docs/rainline-light-bake.md), Bloom und Umgebungsverdeckung ein. Ohne diese Option läuft der Kompatibilitätsrenderer. Teste Godot, OBS und Ollama gemeinsam, bevor du den Stream unbeaufsichtigt laufen lässt.

## Die 3D-Übertragung starten

Installiere Python 3.10 oder neuer, [Ollama](https://ollama.com/) und Godot 4.7.2, die für die Prüfungen verwendete Version. Erstelle und aktiviere eine virtuelle Umgebung und installiere die Laufzeitabhängigkeiten:

```sh
python -m venv .venv
# Unter Windows .venv/Scripts/activate ausführen, unter Unix source .venv/bin/activate.
python -m pip install -r requirements.txt
```

Starte Ollama, falls es noch nicht läuft. Lade bei Bedarf ein Modell herunter. Für einen kleinen lokalen Test eignet sich `ollama pull qwen2.5:0.5b`. Kopiere `config.example.json` nach `config.json`, um für jeden Platz ein Modell und eine Persönlichkeit sowie die Spieloptionen festzulegen. Führe bei aktiver Python-Umgebung Folgendes aus:

```sh
python scripts/start_rainline.py
```

Für die Forward+-Beleuchtung starte dasselbe Programm mit `python scripts/start_rainline.py --rtx`. Lass `--rtx` weg, um den Standardrenderer Compatibility zu verwenden.

Wenn Godot nicht im PATH steht, ergänze `--godot "/path/to/Godot"` und ersetze den Pfad durch den Pfad zu deiner Godot-Datei. Das Startskript startet die Engine, prüft die Bereitschaft des dazugehörigen Zuschauer-Feeds und fordert ein Godot-Fenster mit 1920×1080 an. Auf einem Desktop mit 1920×1080 verwendet es randloses Vollbild, damit der Fensterrahmen die Aufnahmefläche nicht verkleinert. Mit `--preview-720p` erhältst du eine kleinere lokale Vorschau. Wenn du Godot schließt, wird nur die damit gestartete Engine beendet; ein bereits laufender Server wird nie ersetzt. Einen laufenden Feed kannst du auch beim manuellen Start in zwei Terminals prüfen: `python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765`.

Um Engine und Anzeige manuell zu starten, führe diese Befehle in getrennten Terminals aus:

```sh
python main.py --broadcast-3d
godot --resolution 1920x1080 --path godot-broadcast -- --live --capture-1080p
```

Der erste Befehl startet Hold’em für vier Spieler. Der Feed ist nur auf dem eigenen Rechner unter `http://127.0.0.1:8765/state` erreichbar. Die zeitgesteuerten Kameraschnitte sind aktiv und die alte Browseransicht ist ausgeschaltet. OBS und eine öffentliche Übertragung werden nicht gestartet. Erfasse in OBS das Godot-Fenster als einzelne Quelle mit 1920×1080. Beginne mit einer lokalen Aufnahme. Die 3D-Aufnahme ersetzt noch nicht den Audiomixer der alten Browseransicht oder die optionale Sprachausgabe.

[Anleitung zur 3D-OBS-Probe (Englisch)](docs/obs-3d.md)

[Godot-Vorschau, Diagnose und Aufnahmebefehle (Englisch)](godot-broadcast/README.md)

Um Getränkebestellungen durch lokale Modelle und die Zwischenspiele unter Aufsicht zu testen, starte die Engine so:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Ohne diese Optionen bleibt die 3D-Standardübertragung bei Hold’em. Lies die [gemeinsame Aufnahme-Checkliste (Englisch)](godot-broadcast/README.md#combined-rehearsal-rail-orders-and-3d-side-games), bevor du die zusätzlichen Spiele unbeaufsichtigt laufen lässt.

## Alte 2D-Ansicht

Die flache OBS-Browserquelle wird für neue Einrichtungen nicht mehr empfohlen. Vorhandene Szenen können weiterhin `python main.py --headless --continuous-play` und `http://127.0.0.1:8765/overlay` verwenden. Die Qt-Bedienoberfläche (`python main.py`) bleibt als lokales Werkzeug verfügbar. Die [Anleitung zur alten 2D-Ansicht (Englisch)](docs/LEGACY_2D.md) beschreibt das Browserprofil, den Windows-Start und die reine Browser-Audioausgabe. Beide Startmodi verwenden denselben Port. Beende einen Modus, bevor du den anderen startest.

## Prüfen und beitragen

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -m "not slow"
godot --headless --path godot-broadcast -- --smoke
python scripts/godot_feed_smoke.py
```

Implementiere neue Anzeigefunktionen in `godot-broadcast/`. Die Spielregeln bleiben in `game.py`, Änderungen am Zuschauer-Feed im gemeinsam genutzten Python-Code. So gibt es nur eine Spiel-Engine, und die alte Ansicht kann weiterhin denselben Spielzustand lesen.

Siehe [Informationen zu Beiträgen](CONTRIBUTING.md), [vertrauliches Melden von Sicherheitsproblemen](SECURITY.md) und [Lizenz und Herkunft der Ressourcen](docs/ASSET_PROVENANCE.md). Diese Dokumente sind auf Englisch.
