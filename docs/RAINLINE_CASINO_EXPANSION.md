# Rainline casino expansion program

Program tracking: [#99](https://github.com/ProhibitedTV/AIPoker/issues/99).

Rainline is a simulation-only, autonomous cyberpunk casino. All new games
use the native Godot scene and the existing Python engine/loopback feed
boundary. Preserve the primary four-seat Hold'em table, and do not extend
the deprecated browser renderer.

| Wave | Games | Tracking |
| --- | --- | --- |
| 1 | European roulette, craps, Sic Bo | #100, #103 |
| 2 | Pot-Limit Omaha, five-card draw, seven-card stud, short deck, open-face Chinese poker | #104 |
| 3 | Pai Gow poker, three-card poker, video poker | #105 |
| 4 | Mahjong, backgammon, holographic chess, dominoes | #106 |
| 5 | Zero Day, Black ICE, Protocol 21, Ghost Circuit, Data Heist, Overclock, Netrunner's Gambit | #107 |

## Acceptance for each vertical slice

1. Specify the ruleset, legal choices, bounded termination and deterministic
   replay before implementation; never invent rules inside the renderer.
2. Publish only authorized public state; private model inputs do not include
   another player's concealed cards or dice or a future outcome.
3. Add a distinct physical set, camera and readable in-world choreography.
   One active rendered camera; pool geometry and avoid unnecessary shadow passes.
4. Test rules, legal actions, timeouts, offline behavior, stale feed, and return
   to poker through the real local HTTP path. Never mutate poker stacks for
   independent side games.
5. Review native 1080p images, including pre/post reveal, and 320×180 contact
   sheets. Target 1080p60 on the RTX 3060, but only claim performance based on
   isolated native recording evidence. See [native review](rainline-native-review.md).
6. Integrate cast routes (#79), native audio (#65), and fictional records as
   separate reusable systems. No viewer wagering or external gambling service.

The venue grows into a poker club, table-game pit, Orbit arcade, Ghost Lounge,
Black Vault and Mira-7's synth bar. Avoid blocking existing aisles; expansion
may require a second room rather than adding ever more props to the first.
