# Rainline 3D: ensaio local no OBS

[English](obs-3d.md) · [Español](obs-3d.es.md) · **Português (Brasil)** · [Français](obs-3d.fr.md) · [Deutsch](obs-3d.de.md)

## 1. Iniciar o Rainline

Instale Python, Ollama e Godot seguindo o [guia de instalação](../README.pt-BR.md). Na raiz do repositório, com o ambiente Python ativo e o Ollama em execução, inicie o Hold’em:

```sh
python scripts/start_rainline.py
```

Use `--godot "/path/to/Godot"` se o Godot não estiver no PATH e substitua o caminho pelo da sua instalação. Fechar a janela do Godot encerra apenas o motor que o inicializador abriu. Use `--preview-720p` para uma prévia menor, não para validar a captura a 1080p.

Para usar o perfil Vulkan Forward+ com iluminação arquitetônica pré-calculada, brilho e oclusão de ambiente, execute:

```sh
python scripts/start_rainline.py --rtx
```

Os dois perfis têm limite padrão de 30 FPS. Comece com esse limite se a GPU também rodar o OBS e o Ollama. Omita `--rtx` para comparar com o modo Compatibility; use `--rtx --no-baked-venue` para isolar a iluminação pré-calculada sem desligar os outros efeitos do Forward+. Altere um ajuste por vez. Os testes com renderização por software não medem o desempenho da sua GPU.

## 2. Capturar uma única janela do Godot

1. Configure a tela e a saída do OBS para 1920×1080 a 30 FPS para comparar em condições iguais.
2. Adicione uma fonte de **Captura de jogo** ou **Captura de janela**, conforme o que funcionar na sua instalação do OBS, e selecione a janela do Godot. Não é preciso criar uma fonte por câmera. Confira se a prévia preenche a tela sem cortes.
3. Escolha **Iniciar gravação**, não **Iniciar transmissão**. Deixe uma mão chegar até a revelação final. Ao assistir à gravação, confira se a mesa, as cartas fechadas, os indicadores de ação e o resultado ficam legíveis. Confira o áudio separadamente: a versão 3D não herda automaticamente as músicas nem as vozes do visualizador antigo de navegador.
4. Com o OBS ainda gravando, feche e abra o Rainline novamente. Se o OBS não capturar a nova janela do Godot sozinho, selecione-a novamente. Confirme que o fluxo de dados voltou e que a próxima mão aparece. Em **Estatísticas** do OBS, confira os quadros perdidos por atraso de renderização e os ignorados por atraso de codificação. Anote também o tempo de resposta do modelo.

## 3. Ensaiar os jogos paralelos opcionais

Quando o Hold’em estiver estável, comece outra sessão com os jogos paralelos e os pedidos de bebidas ativados:

```sh
python scripts/start_rainline.py --model-lounge-orders --3d-side-tables
```

Depois que a mão de Hold’em termina, é preciso uma maioria estrita dos assentos elegíveis para mudar de mesa. Mesmo se a proposta passar, o modelo escolhido ainda pode recusar a partida. Se houver troca, confira se o resultado do jogo paralelo fica legível e se a câmera volta para o Hold’em. Um ensaio curto não garante que a transmissão possa rodar sem supervisão.

## Solução de problemas

- **O fluxo de dados parece travado:** Confira se esta sessão usa a porta `8765`. O inicializador não substitui um servidor já em execução. Rode a verificação no fluxo ativo:

```sh
python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765
```

- **Quer testar sem OBS nem Ollama?** Libere a porta `8765` (feche o inicializador primeiro) e rode estas verificações locais do motor e do Godot. Elas usam decisões fixas, não inferência ao vivo, e não testam a captura do OBS nem o desempenho da GPU:

```sh
python scripts/godot_feed_smoke.py
python scripts/godot_rainline_rehearsal.py
```

[Referência completa do Godot (em inglês)](../godot-broadcast/README.md) · [Perfis e iluminação pré-calculada (em inglês)](rainline-light-bake.md)
