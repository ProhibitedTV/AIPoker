# Rainline: iluminação arquitetônica pré-calculada

[English](rainline-light-bake.md) · [Español](rainline-light-bake.es.md) · **Português (Brasil)**

O Forward+ (`python scripts/start_rainline.py --rtx`) aplica os dados do LightmapGI do Godot incluídos a 56 superfícies estáticas entre pisos, paredes e tetos. Obras instaladas, letreiros, caça-níqueis, cartas, mesas, personagens e suas luzes dinâmicas continuam funcionando como antes. As 20 luzes de preenchimento adicionais existem apenas no ambiente de pré-cálculo. A transmissão não cria essas luzes nem ativa iluminação global em tempo real. O corredor fica mais claro com preenchimento localizado, sem aumentar a exposição do cassino inteiro.

O renderizador Compatibility não muda. Use `--rtx --no-baked-venue` para comparar a iluminação arquitetônica sem o pré-cálculo, mantendo os outros efeitos do Forward+. Se faltarem os dados incluídos ou se eles não corresponderem à planta, o Forward+ exibe um aviso e continua com iluminação em tempo real. Os testes nativos de CI exigem que os dados incluídos sejam carregados.

## Refazer o pré-cálculo fora da transmissão ao vivo

1. Copie `scripts/rainline_bake_workshop` para um diretório temporário fora da cópia local do repositório. Não abra o modelo no local original.
2. Gere a cena usada apenas para o pré-cálculo e a impressão digital da planta com o Godot 4.7.2: `godot --headless --path godot-broadcast -- --stage-light-bake=/absolute/workshop/venue.tscn`.
3. Abra o ambiente de pré-cálculo no editor usando Vulkan: `godot --editor --disable-render-loop --rendering-method mobile --language en --path /absolute/workshop venue.tscn`. O ambiente ativa a ferramenta **Bake Lightmaps** do Godot. Se funcionar, a saída mostra `LIGHTMAP_BUNDLE: 0` e `venue.res` contém todos os dados necessários.
4. Coloque `venue.res` e `venue.sha256` em `godot-broadcast/local-bake/` (diretório ignorado pelo Git). Para visualizar o resultado, adicione `--preview-light-bake=res://local-bake/venue.res` depois de `--` no comando do Godot.
5. Compare Grand Concourse, The Pit e as salas com arte usando câmeras idênticas. Confira a exposição do piso, as junções, as passagens para áreas escuras, a legibilidade das mesas e se os letreiros animados continuam iguais. Depois da aprovação, copie esses mesmos arquivos para `godot-broadcast/lighting/rainline.res` e `godot-broadcast/lighting/rainline.sha256`.

O Vulkan por software permite verificar o resultado visual, mas não o desempenho da RTX 3060. A validação no Anubis ainda exige uma gravação local no OBS com um modelo do Ollama carregado na memória. Antes de considerar 60 FPS, compare os perfis limitados a 30 FPS, os quadros perdidos na renderização ou na codificação e o tempo de resposta do modelo.

[Planta de referência do cassino](rainline-floor-plan.pt-BR.md) · [Ensaio 3D no OBS](obs-3d.pt-BR.md)
