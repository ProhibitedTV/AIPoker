# AI Poker / Rainline Room

[English](README.md) · [Español](README.es.md) · **Português (Brasil)** · [Français](README.fr.md) · [Deutsch](README.de.md)

Esta é uma tradução do [README original em inglês](README.md).

[![Python tests](https://github.com/ProhibitedTV/AIPoker/actions/workflows/python-tests.yml/badge.svg?branch=main)](https://github.com/ProhibitedTV/AIPoker/actions)

Rainline é um cassino 3D cyberpunk para transmissões no OBS. Quatro androides jogam Texas Hold’em com modelos locais do Ollama. O motor em Python distribui as cartas, aplica as regras e resolve as mãos. O Godot lê um fluxo local para espectadores e usa uma única câmera para mostrar a mesa, as cartas fechadas, as comunitárias e a revelação final. O inicializador não abre o OBS nem inicia uma transmissão.

![Sala de pôquer do Rainline no Godot, com quatro androides ao redor de uma mesa holográfica](docs/rainline-review/after/wide.png)

## O que funciona na `main`

- **Transmissão padrão:** Hold’em com quatro lugares e um visualizador do Godot a 1080p. Por padrão, o inicializador limita o visualizador a 30 FPS.
- **Intervalos opcionais:** Blackjack, bacará, caça-níquel Orbit, dados mentirosos (Liar’s Dice), roleta europeia, craps e Sic Bo. Ative-os com `--3d-side-tables`. Os modelos votam depois que a mão de Hold’em termina. É preciso uma maioria estrita dos assentos elegíveis para mudar de mesa, e o jogador escolhido ainda pode recusar. Ao fim da rodada paralela, a transmissão volta ao Hold’em.
- **Cassino:** O clube de pôquer e o bar da Mira-7 se conectam ao The Pit, Orbit Arcade, Ghost Lounge e Grand Concourse. Atlas pode caminhar até o Orbit; a maioria das outras transições ainda usa cortes de câmera. As [salas reservadas (em inglês)](docs/rainline-floor-plan.md) fazem parte do cenário e não têm mesas jogáveis.
- **Iluminação:** `--rtx` ativa o perfil Forward+ com [iluminação arquitetônica pré-calculada (em inglês)](docs/rainline-light-bake.md), brilho e oclusão de ambiente. Compatibility é o modo padrão. Teste Godot, OBS e Ollama juntos antes de depender de uma transmissão sem supervisão.

## Iniciar a transmissão em 3D

Instale o Python 3.10 ou mais recente, o [Ollama](https://ollama.com/) e o Godot 4.7.2, a versão usada nas verificações. Crie e ative um ambiente virtual e instale as dependências de execução:

```sh
python -m venv .venv
# No Windows, ative .venv/Scripts/activate. No Unix, execute source .venv/bin/activate.
python -m pip install -r requirements.txt
```

Inicie o Ollama se ele ainda não estiver em execução. Se não tiver nenhum modelo instalado, baixe um. Para um teste local leve, use `ollama pull qwen2.5:0.5b`. Copie `config.example.json` para `config.json` para escolher o modelo e a personalidade de cada lugar e ajustar as configurações da partida. Com o ambiente Python ativo, execute:

```sh
python scripts/start_rainline.py
```

Para usar a iluminação do Forward+, inicie a mesma transmissão com `python scripts/start_rainline.py --rtx`. Omita `--rtx` para voltar ao modo Compatibility padrão.

Se o Godot não estiver no PATH, adicione `--godot "/path/to/Godot"` e substitua o caminho pelo da sua instalação. O inicializador inicia o motor, verifica se o fluxo de dados para espectadores está pronto e solicita uma janela do Godot de 1920×1080. Em uma área de trabalho de 1920×1080, ele usa tela cheia sem bordas para que a moldura da janela não reduza a área de captura. Use `--preview-720p` para uma prévia local menor. Ao fechar o Godot, o motor iniciado pelo inicializador é encerrado; um servidor já em execução nunca é substituído. Para verificar um fluxo já ativo, inclusive na configuração manual com dois terminais, execute `python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765`.

Para iniciar o motor e o visualizador manualmente, execute estes comandos em terminais separados:

```sh
python main.py --broadcast-3d
godot --resolution 1920x1080 --path godot-broadcast -- --live --capture-1080p
```

O primeiro comando inicia uma partida de Hold’em com quatro lugares. Os dados só ficam disponíveis no próprio computador, em `http://127.0.0.1:8765/state`. O ritmo dos cortes de câmera fica ativo e o visualizador antigo de navegador, desativado. Isso não inicia o OBS nem uma transmissão pública. No OBS, capture a janela do Godot como uma única fonte de 1920×1080. Comece com uma gravação local. A captura em 3D ainda não substitui o mixer de áudio do visualizador antigo nem o sistema opcional de vozes.

[Guia de ensaio 3D no OBS](docs/obs-3d.pt-BR.md)

[Prévia, diagnóstico e comandos de captura do Godot (em inglês)](godot-broadcast/README.md)

Para testar sob supervisão os pedidos de bebidas feitos pelos modelos locais e os jogos paralelos, inicie o motor assim:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Sem essas opções, a transmissão padrão em 3D fica no Hold’em. Consulte a [lista de verificação para o ensaio de gravação (em inglês)](godot-broadcast/README.md#combined-rehearsal-rail-orders-and-3d-side-games) antes de deixar os jogos adicionais rodando sem supervisão.

## Visualizador 2D legado

A fonte de navegador 2D do OBS está obsoleta para novas configurações. As cenas existentes ainda podem usar `python main.py --headless --continuous-play` com `http://127.0.0.1:8765/overlay`. O painel de controle em Qt (`python main.py`) continua disponível como ferramenta local. O [guia do visualizador 2D legado (em inglês)](docs/LEGACY_2D.md) descreve a configuração para navegador, o inicializador para Windows e o áudio exclusivo do navegador. Os dois modos usam a mesma porta: encerre um antes de iniciar o outro.

## Verificar e contribuir

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -m "not slow"
godot --headless --path godot-broadcast -- --smoke
python scripts/godot_feed_smoke.py
```

Implemente novos recursos do visualizador em `godot-broadcast/`. Mantenha as regras em `game.py` e as mudanças no fluxo de dados para espectadores no código Python compartilhado. Assim, há um único motor e o visualizador legado pode continuar lendo o mesmo estado.

Consulte as [orientações para contribuir](CONTRIBUTING.md), como [relatar problemas de segurança em particular](SECURITY.md) e a [licença e procedência dos recursos](docs/ASSET_PROVENANCE.md). Esses documentos estão em inglês.
