# Rainline: planta de referência do cassino

[English](rainline-floor-plan.md) · [Español](rainline-floor-plan.es.md) · **Português (Brasil)**

Uma cena contínua e um único sistema de coordenadas. Incorpore nesse espaço os próximos jogos, personagens, sons e elementos de arquitetura. Não duplique o prédio nem crie uma versão separada só para adicionar uma sala ou um jogo.

A área de pôquer original e o bar da Mira-7 permanecem no lugar. The Pit, Orbit Arcade, Ghost Lounge, as obras instaladas e a rota aprovada do Atlas até o Orbit mantêm sua posição, rotação e escala no mundo. A antiga parede dos fundos agora dá acesso ao Grand Concourse e a cinco salas reservadas. A extensão tem cerca de 22 m de largura por 22 m de profundidade; a planta não pressupõe portas de acesso público nem elevadores.

![Esquema das salas, não uma captura do jogo](rainline-masterplan.svg)

| ID estável | Uso | O que funciona hoje |
| --- | --- | --- |
| Salão original | Hold’em, área de chegada e Mira-7 | Pôquer e serviço à mesa |
| `pit` | Área de jogos de mesa | Blackjack, bacará, roleta, craps e Sic Bo |
| `arcade` | Jogos eletrônicos | Orbit |
| `ghost` | Blefe e estratégia | Liar’s Dice |
| `salon` | Variantes de jogos de cartas | Dois espaços reservados para mesas de Omaha e pôquer de descarte |
| `switchyard` | Jogos rotativos e espaço de exposição | Dois espaços reservados |
| `vault` | Espaço para partidas competitivas e mesas privadas | Dois espaços reservados |
| `house` | Espaço para equipe, crupiês, clientes e serviço | Dois espaços reservados |
| `court` | Sala de convivência e eventos no fim do percurso | Dois espaços reservados |

As salas reservadas fazem parte do cenário e não são jogos selecionáveis. Os dois espaços para mesas em cada sala não acrescentam regras, personagens, navegação nem alterações de câmera. Atlas continua percorrendo a rota aprovada do Orbit. Os novos acessos são trajetos estáticos verificados, não novas animações de deslocamento.

## Onde encaixar o trabalho futuro

Use os IDs e índices de posição exatos de [`venue_masterplan.gd`](../godot-broadcast/venue_masterplan.gd). Toda tarefa que adicione um jogo, uma aproximação roteirizada, um recurso específico de uma sala ou áudio espacial deve indicar a sala, o espaço para a mesa e a área livre necessária. Não reutilize posições ocupadas por mesas ativas. Todas as dimensões são em metros. O eixo `x` cruza o cassino, `z` segue o corredor principal e `y` aponta para cima.

Mantenha contínuos o corredor original e as passagens das portas. Registre as dimensões do mobiliário antes de converter um acesso em rota de navegação. O teste nativo básico percorre toda a linha central de acesso a cada espaço reservado com um raio de 0,42 m, incluindo a junção das construções e a passagem perto das paredes e dos móveis existentes. Se uma tarefa exigir mudanças de geometria fora do perímetro, revise esta planta antes de mover algo já disponível.

Inspecione vistas reais no Godot com o conjunto de capturas `masterplan` de `scripts/rainline_capture_review.py`. O diretor ao vivo não usa essas câmeras de revisão. As salas novas não adicionam mapas de sombras dinâmicos e mantêm o limite de 30 FPS do visualizador e o perfil RTX opcional. Uma captura nativa não mede o desempenho da RTX 3060 nem do OBS.

[Iluminação arquitetônica pré-calculada](rainline-light-bake.pt-BR.md)
