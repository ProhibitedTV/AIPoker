"""OBS-ready 1080p overlay, state v2 endpoint, and SSE event feed."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from threading import BoundedSemaphore, Thread
import sys
import time
from urllib.parse import parse_qs, urlparse
from uuid import uuid4
import re


OVERLAY_HTML = r"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>AI Poker Overlay</title>
<style>
:root{--bg:__BACKGROUND__;--accent:__ACCENT__;--font:__FONT__;--cream:#f7f3e8;--muted:#9db5ab;--panel:#06130fd9}
*{box-sizing:border-box}html,body{width:100%;height:100%;overflow:hidden}body{margin:0;padding:32px;background:transparent;color:var(--cream);font-family:var(--font);text-shadow:0 2px 5px #000b}
.board{height:100%;display:grid;grid-template-rows:auto 1fr auto;gap:16px;padding:24px;background:radial-gradient(ellipse at 50% 43%,#166044 0,#0a3828 48%,var(--bg) 76%,#020b08 100%);border:2px solid #ffffff24;border-top:5px solid var(--accent);border-radius:34px;box-shadow:0 24px 80px #000d,inset 0 0 100px #0005;overflow:hidden}
.header{display:grid;grid-template-columns:1.5fr repeat(5,minmax(120px,.62fr));gap:10px}.brand,.metric,.player,.ticker{background:linear-gradient(180deg,#071914e8,#020906d9);border:1px solid #ffffff18;box-shadow:0 10px 22px #0005}.brand{display:flex;align-items:center;gap:16px;padding:12px 18px;border-radius:13px}.logo{color:var(--accent);font-size:25px;font-weight:950;letter-spacing:.12em}.live{font-size:10px;font-weight:900;letter-spacing:.12em;color:#79e29f}.live:before{content:'';display:inline-block;width:8px;height:8px;margin-right:7px;border-radius:50%;background:#61df8c;box-shadow:0 0 0 5px #61df8c22;animation:pulse 1.7s infinite}.metric{padding:9px 12px;text-align:center;border-radius:11px}.metric small{display:block;color:var(--muted);font-size:9px;font-weight:900;letter-spacing:.12em}.metric strong{display:block;margin-top:3px;font-size:20px;white-space:nowrap}
.table{position:relative;min-height:0;display:grid;grid-template-rows:1fr auto;gap:14px;padding:10px 3% 0}.felt-ring{position:absolute;inset:2% 6% 14%;border:3px solid #cfae582b;border-radius:48%;box-shadow:inset 0 0 70px #0007,0 0 0 10px #0002}.center{z-index:1;align-self:center;text-align:center}.street{color:var(--accent);font-size:12px;font-weight:950;letter-spacing:.2em;text-transform:uppercase}.cards{display:flex;justify-content:center;gap:11px;min-height:108px;margin:14px 0 10px;perspective:900px}.card{width:72px;height:100px;display:flex;flex-direction:column;justify-content:space-between;padding:9px 8px;background:linear-gradient(145deg,#fff,#e8e4d8);color:#111a17;border:1px solid #fff;border-radius:9px;box-shadow:0 10px 22px #000a;text-shadow:none;transform-style:preserve-3d;backface-visibility:hidden}.card.fresh{animation:cardFlip .72s cubic-bezier(.2,.76,.22,1) both;animation-delay:calc(var(--deal-index,0) * 90ms)}.card b{align-self:flex-start;font-size:25px;line-height:1}.card i{align-self:flex-end;font-size:31px;font-style:normal;line-height:1}.card.red{color:#c52f39}.card.placeholder{background:#0003;border:1px dashed #ffffff2c;box-shadow:inset 0 0 18px #0004}.potline{display:flex;justify-content:center;gap:7px;min-height:29px}.pot-chip{display:inline-flex;align-items:center;gap:7px;padding:5px 11px 5px 7px;border-radius:16px;background:#07130fe8;border:1px solid #dabd6966;color:#f3d579;font-size:11px;font-weight:850}.pot-chip:before{content:'';width:18px;height:18px;border-radius:50%;background:repeating-conic-gradient(#f4d77e 0 12deg,#7d2b27 12deg 24deg);border:3px solid #f0d174;box-shadow:inset 0 0 0 3px #8c322d,0 3px 7px #0009}.analysis-note{min-height:18px;margin-top:7px;color:#9bb6aa;font-size:11px}
.players{z-index:2;display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:10px}.player{position:relative;min-width:0;padding:12px 13px 11px;border-radius:12px;border-bottom:4px solid var(--player,#446c5b);transition:transform .3s,opacity .3s,box-shadow .3s}.player.next{transform:translateY(-6px);border-color:var(--accent);box-shadow:0 0 0 1px #e7c56799,0 12px 28px #000b}.player.winner{border-color:#f2cf68;box-shadow:0 0 0 2px #f2cf68,0 0 34px #e6b94a99;animation:winnerPop 1.15s ease both}.player.folded,.player.eliminated{opacity:.42;filter:saturate(.35)}.player.all_in{box-shadow:0 0 0 1px #e45f5f,0 10px 25px #0009}.player-head{display:flex;justify-content:space-between;align-items:center;gap:8px}.name{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:18px;font-weight:900}.badges{display:flex;gap:4px}.badge{min-width:22px;padding:3px 5px;background:#ffffff14;border-radius:10px;color:#c8dad2;font-size:9px;font-weight:950;text-align:center}.badge.gold{background:var(--accent);color:#182019;text-shadow:none}.badge.danger{background:#a43838;color:#fff}.model{margin-top:2px;color:#74968a;font-size:9px;text-transform:uppercase;letter-spacing:.08em}.hole{display:flex;justify-content:center;gap:5px;min-height:55px;margin:7px 0 2px;perspective:700px}.hole .card{width:39px;height:54px;padding:5px 4px;border-radius:5px;box-shadow:0 5px 10px #0009}.hole .card b{font-size:14px}.hole .card i{font-size:17px}.wager{height:25px;display:flex;align-items:center;justify-content:center;gap:0;margin:0 0 4px;color:#f5d778;font-size:11px;font-weight:900}.wager.empty{visibility:hidden}.wager.fresh{animation:chipSlide .58s cubic-bezier(.16,.78,.24,1) both}.mini-chip{width:17px;height:17px;margin-left:-5px;border-radius:50%;background:repeating-conic-gradient(#fff 0 11deg,var(--chip,#b83632) 11deg 22deg);border:3px solid var(--chip,#b83632);box-shadow:0 3px 7px #0009}.mini-chip:first-child{margin-left:0}.wager b{margin-left:7px}.stackrow,.statrow{display:flex;justify-content:space-between;gap:8px;font-size:12px;color:#c9dad3}.stackrow strong{color:#fff}.statrow{margin-top:5px;color:#8fafA3;font-size:9px}.meter{height:4px;margin:7px 0;background:#ffffff10;border-radius:3px;overflow:hidden}.meter span{display:block;height:100%;background:linear-gradient(90deg,var(--player,#4fb77b),var(--accent));border-radius:inherit}.action{min-height:28px;padding:6px;background:#ffffff0c;border-radius:6px;color:#dce8e3;font-size:12px;font-weight:850;text-align:center}.next .action{background:var(--accent);color:#172018;text-shadow:none}
.ticker{min-height:52px;display:grid;grid-template-columns:auto 1fr auto;align-items:center;gap:14px;padding:10px 16px;border-radius:12px}.ticker-label{color:#8eaa9e;font-size:9px;font-weight:950;letter-spacing:.13em}.commentary{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#f7d879;font-size:16px;font-weight:750}.history{color:#9eb4aa;font-size:10px;text-align:right;white-space:nowrap}body[data-connected=false] .live{color:#ff9a7a}body[data-connected=false] .live:before{background:#ff6a55;animation:none}
.compact{padding:18px}.compact .board{height:auto;padding:16px;border-radius:20px}.compact .felt-ring{display:none}.compact .header{grid-template-columns:1.4fr repeat(3,1fr)}.compact .header .optional{display:none}.compact .table{padding:6px 0 0}.compact .cards{min-height:72px;margin:8px}.compact .card{width:50px;height:70px}.compact .card b{font-size:18px}.compact .card i{font-size:23px}.compact .hole .card{width:32px;height:44px}.compact .player{padding:8px}.compact .ticker{min-height:40px}.reduced *,body.reduced *{animation:none!important;transition:none!important}
.layout-vertical .players{grid-template-columns:1fr 1fr;max-width:1100px;width:100%;margin:0 auto}
@keyframes pulse{50%{opacity:.45;transform:scale(.8)}}@keyframes cardFlip{0%{opacity:0;transform:translateY(-24px) rotateY(88deg) scale(.88);box-shadow:0 2px 4px #0004}55%{opacity:1;transform:translateY(2px) rotateY(-8deg) scale(1.04)}100%{opacity:1;transform:none}}
@keyframes chipSlide{0%{opacity:0;transform:translateY(28px) scale(.7)}65%{opacity:1;transform:translateY(-3px) scale(1.08)}100%{opacity:1;transform:none}}@keyframes chipPulse{50%{transform:scale(1.14);box-shadow:0 0 20px #e6b94a88}}@keyframes winnerGlow{50%{box-shadow:inset 0 0 130px #d9b94b44,0 24px 80px #000d}}@keyframes winnerPop{0%{transform:translateY(5px) scale(.97)}45%{transform:translateY(-8px) scale(1.025)}100%{transform:translateY(-3px) scale(1)}}
.board.fx-action .pot-chip{animation:chipPulse .55s ease}.board.fx-community .cards{animation:chipPulse .48s ease}.board.fx-winner{animation:winnerGlow 1.8s ease}
@media(max-width:1100px){body{padding:14px}.header{grid-template-columns:1.5fr repeat(3,1fr)}.header .optional{display:none}.players{grid-template-columns:repeat(2,1fr)}}

/* Casino broadcast v3: premium hierarchy, newcomer guidance, and event choreography. */
body{padding:24px;background:radial-gradient(circle at 50% 48%,#07150f 0,#010503 72%)}
.board{position:relative;isolation:isolate;grid-template-rows:auto auto minmax(0,1fr) auto;gap:10px;padding:18px 20px 16px;border:1px solid #f0cf7252;border-top:4px solid var(--accent);border-radius:30px;background:
 radial-gradient(ellipse at 50% 42%,#176044 0,#0c432f 36%,#082d21 67%,#03130e 100%),
 repeating-radial-gradient(circle at 50% 45%,#ffffff06 0 1px,transparent 1px 7px);
 box-shadow:0 26px 90px #000f,inset 0 0 120px #0009,0 0 0 1px #000;overflow:hidden}
.board:before{content:'';position:absolute;z-index:-1;inset:-40% -20%;background:linear-gradient(108deg,transparent 38%,#f5d4770b 47%,#ffffff12 50%,#f5d47708 53%,transparent 62%);animation:tableSweep 13s ease-in-out infinite;pointer-events:none}
.board:after{content:'';position:absolute;z-index:8;inset:0;border-radius:inherit;box-shadow:inset 0 0 0 1px #fff1,inset 0 -70px 100px #0004;pointer-events:none}
.header,.storybar,.table,.ticker{position:relative;z-index:2}
.header{grid-template-columns:minmax(300px,1.8fr) repeat(4,minmax(112px,.62fr));gap:8px;min-height:60px}
.brand,.metric,.storybar,.player,.ticker{backdrop-filter:blur(12px);border:1px solid #ffffff17;background:linear-gradient(165deg,#0a211adf,#020906ed);box-shadow:0 10px 24px #0006,inset 0 1px #ffffff08}
.brand{position:relative;overflow:hidden;padding:9px 17px;border-radius:12px}
.brand:after{content:'AUTONOMOUS AI LEAGUE';position:absolute;right:15px;bottom:9px;color:#8ca99e;font-size:8px;font-weight:900;letter-spacing:.16em}.simulation-tag{position:absolute;right:15px;top:9px;color:#e6ca70;font-size:7px;font-weight:950;letter-spacing:.1em}.simulation-tag.hidden{display:none}
.health-pill{position:absolute;right:13px;top:23px;display:flex;align-items:center;gap:6px;max-width:190px;padding:3px 7px;border:1px solid #6bd49a44;border-radius:9px;background:#0b2b20d9;color:#bce8d0;text-shadow:none}.health-dot{width:7px;height:7px;flex:0 0 7px;border-radius:50%;background:#65d694;box-shadow:0 0 9px #65d694}.health-copy{display:flex;align-items:baseline;gap:5px;min-width:0}.health-copy strong{font-size:7px;letter-spacing:.08em;white-space:nowrap}.health-copy small{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#86ad9d;font-size:6px}.health-pill.degraded{border-color:#efc65b66;background:#382a0ed9;color:#ffe29a}.health-pill.degraded .health-dot{background:#f0c252;box-shadow:0 0 10px #f0c252}.health-pill.warning,.health-pill.disconnected{border-color:#ed6d5f77;background:#401713e8;color:#ffd0c8}.health-pill.warning .health-dot,.health-pill.disconnected .health-dot{background:#ec6557;box-shadow:0 0 11px #ec6557}.health-pill.recovered,.health-pill.notice{border-color:#72b7ea66;background:#102c41d9;color:#cfeaff}.health-pill.recovered .health-dot,.health-pill.notice .health-dot{background:#72b7ea;box-shadow:0 0 10px #72b7ea}.health-pill:not(.normal) .health-dot{animation:tensionPulse 1.8s ease-in-out infinite}.compact .health-copy small{display:none}
.logo{font-size:24px;letter-spacing:.17em;background:linear-gradient(180deg,#ffe99b,#c99734);-webkit-background-clip:text;color:transparent;filter:drop-shadow(0 2px 8px #f0c85b33)}
.live{font-size:9px}.metric{position:relative;display:flex;flex-direction:column;justify-content:center;padding:7px 10px;border-radius:10px;overflow:hidden}.metric small{font-size:8px}.metric strong{font-size:19px}.metric.emphasis{border-color:#dbbc6266;background:linear-gradient(160deg,#1b2818e8,#080c08ed)}.metric.emphasis strong{color:#f7d675}.metric.bump strong{animation:numberBump .5s cubic-bezier(.2,.8,.2,1)}.metric-sub{height:11px;margin-top:1px;color:#78978a;font-size:8px;font-weight:800;letter-spacing:.05em;white-space:nowrap}
.storybar{display:grid;grid-template-columns:auto minmax(280px,1.15fr) minmax(360px,1fr);align-items:center;gap:14px;min-height:52px;padding:7px 12px;border-radius:12px;border-color:#d4b95b33;background:linear-gradient(90deg,#071712f2,#10281feb 52%,#07120ff2)}
.moment-badge{min-width:112px;padding:8px 11px;border-radius:8px;background:#17382c;color:#b8d6ca;font-size:9px;font-weight:950;letter-spacing:.13em;text-align:center;box-shadow:inset 0 0 0 1px #ffffff12}.moment-badge.hot{background:linear-gradient(135deg,#922f28,#421816);color:#ffe0c8;box-shadow:0 0 22px #e1513644,inset 0 0 0 1px #ff987155;animation:tensionPulse 1.65s ease-in-out infinite}.moment-badge.gold{background:linear-gradient(135deg,#e0b84f,#6e4d12);color:#15140e;text-shadow:none}
.story{min-width:0}.story-title{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff6da;font-size:14px;font-weight:950;letter-spacing:.015em}.story-copy{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:2px;color:#a9c0b7;font-size:10px}.story-copy b{color:#f3d06b}
.street-progress{display:grid;grid-template-columns:repeat(5,1fr);gap:5px}.step{position:relative;padding:6px 2px 5px;border-radius:7px;background:#ffffff08;color:#67847a;font-size:8px;font-weight:900;letter-spacing:.06em;text-align:center}.step:before{content:'';display:block;width:7px;height:7px;margin:0 auto 3px;border:2px solid currentColor;border-radius:50%}.step.done{color:#80b99d;background:#0b3124}.step.current{color:#171a13;background:linear-gradient(180deg,#ffe28a,#c99c37);text-shadow:none;box-shadow:0 0 20px #e9bd4d45;animation:stepArrival .5s ease}.step.current:before{background:#172019;border-color:#172019}
.table{grid-template-rows:minmax(175px,1fr) auto;gap:9px;padding:5px 2.5% 0}.felt-ring{inset:1% 5.5% 10%;border:2px solid #dfc3672c;box-shadow:inset 0 0 95px #0008,0 0 0 8px #0002,0 0 45px #ddbd4c0c}.felt-ring:after{content:'';position:absolute;inset:12% 10%;border:1px dashed #e2ca7630;border-radius:48%}
.center{position:relative}.stage{display:inline-flex;align-items:center;gap:7px;padding:5px 10px;border:1px solid #e2c36343;border-radius:20px;background:#07130dcc;color:#f4d477;font-size:10px;font-weight:950;letter-spacing:.18em;text-transform:uppercase}.stage:before{content:'';width:6px;height:6px;border-radius:50%;background:#f1cc62;box-shadow:0 0 12px #ffd96a}.stage-help{min-height:15px;margin-top:5px;color:#a9bfb6;font-size:10px}.cards{min-height:96px;margin:8px 0 6px;gap:9px}.card{position:relative;width:68px;height:94px;padding:0;border:1px solid #fff;border-radius:9px;background:linear-gradient(145deg,#fffef8,#ddd8ca);box-shadow:0 10px 20px #000b,0 1px #fff inset;overflow:hidden}.card:before{content:'';position:absolute;inset:4px;border:1px solid #1e2b2514;border-radius:6px}.card-corner{position:absolute;z-index:2;left:7px;top:6px;display:flex;flex-direction:column;align-items:center;font-weight:950;line-height:.9}.card-corner b{font-size:20px}.card-corner i{font-size:14px;font-style:normal}.card-corner.bottom{left:auto;right:7px;top:auto;bottom:6px;transform:rotate(180deg)}.card-pip{position:absolute;inset:0;display:grid;place-items:center;font-size:43px;opacity:.92}.card-sheen{position:absolute;inset:-80% -40%;background:linear-gradient(110deg,transparent 42%,#fff9 49%,transparent 56%);transform:translateX(-70%)}.card.fresh .card-sheen{animation:cardSheen .85s .18s ease both}.card.placeholder{background:linear-gradient(145deg,#09291e,#04150f);border:1px dashed #d7bf6d2d}.card.placeholder:after{content:'AI';position:absolute;inset:7px;display:grid;place-items:center;border:1px solid #d6be6823;border-radius:5px;color:#d4ba5f2d;font-size:14px;font-weight:950;letter-spacing:.12em}.potline{min-height:31px}.pot-chip{border-color:#e4c75c5e;background:linear-gradient(180deg,#151b0ffa,#070b07f3);font-size:10px;box-shadow:0 6px 14px #0007}.pot-chip.total{padding-right:14px;color:#ffe18a;font-size:12px}.analysis-note{margin-top:3px;color:#87a79a;font-size:9px}
.players{grid-template-columns:repeat(var(--seat-count,4),minmax(0,1fr));gap:8px}.player{isolation:isolate;min-height:214px;padding:10px 11px 9px;border-radius:12px;border:1px solid #ffffff14;border-bottom:4px solid var(--player,#446c5b);background:linear-gradient(150deg,#092019ed,#020906f5);box-shadow:0 10px 26px #0008,inset 0 1px #fff1;overflow:hidden}.player:after{content:'';position:absolute;z-index:-1;inset:0;background:radial-gradient(circle at 20% 0,var(--player,#446c5b) 0,transparent 45%);opacity:.13}.player.next{z-index:3;transform:translateY(-7px) scale(1.012);border-color:#f0ce67;box-shadow:0 0 0 1px #f2d37099,0 0 34px #edc95e45,0 16px 32px #000c}.player.next:before{content:'ACTING';position:absolute;right:9px;top:42px;padding:3px 6px;border-radius:6px;background:#f1cd65;color:#172019;font-size:7px;font-weight:950;letter-spacing:.12em;text-shadow:none;animation:actingPulse 1.4s ease-in-out infinite}.player.favorite:not(.folded):not(.eliminated){box-shadow:0 0 0 1px color-mix(in srgb,var(--player) 50%,transparent),0 12px 28px #0009}.player.winner{z-index:5;animation:winnerPop 1.15s ease both,winnerHalo 1.4s ease-in-out infinite}.player.folded,.player.eliminated{opacity:.34;filter:saturate(.25)}.player.folded:before,.player.eliminated:before{content:'FOLDED';position:absolute;z-index:4;left:50%;top:48%;transform:translate(-50%,-50%) rotate(-7deg);padding:5px 12px;border:2px solid #b6c2bd99;border-radius:5px;color:#dce6e2;font-size:13px;font-weight:950;letter-spacing:.12em}.player.eliminated:before{content:'OUT'}.player.all_in:not(.folded){border-color:#e26950;box-shadow:0 0 0 1px #e26950,0 0 28px #c9432f3d,0 12px 28px #000a}
.player-head{align-items:flex-start}.identity{display:flex;align-items:center;min-width:0;gap:8px}.avatar{flex:0 0 30px;height:30px;display:grid;place-items:center;border:1px solid #ffffff22;border-radius:50%;background:linear-gradient(145deg,var(--player),#0a1611);color:white;font-size:14px;font-weight:950;box-shadow:0 0 18px color-mix(in srgb,var(--player) 35%,transparent)}.name-block{min-width:0}.name{font-size:16px}.model{max-width:180px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:8px}.model-source{display:inline-flex;align-items:center;gap:5px;max-width:190px;margin-top:3px;padding:2px 6px;border:1px solid #ffffff18;border-radius:999px;background:#ffffff0a;color:#a8bdb5;font-size:7px;font-weight:900;letter-spacing:.08em;text-transform:uppercase}.model-source span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#86a296}.model-source.ollama{border-color:#6bd49a66;background:#123527;color:#c8ffd9;box-shadow:0 0 12px #54d48622}.model-source.fallback{border-color:#efc65b66;background:#3a2b0ed9;color:#ffe29a}.model-source.preview{border-color:#72b7ea66;background:#102c41d9;color:#cfeaff}.badge{padding:3px 5px;font-size:7px;letter-spacing:.04em}.badge.leader{background:#e7bd4e;color:#15180f;text-shadow:none}.badge.danger{animation:tensionPulse 1.5s infinite}.hole{min-height:53px;margin:5px 0 0}.hole .card{width:38px;height:52px}.hole .card:before{inset:2px}.hole .card-corner{left:4px;top:4px}.hole .card-corner b{font-size:13px}.hole .card-corner i{font-size:10px}.hole .card-corner.bottom{right:4px;bottom:4px;left:auto;top:auto}.hole .card-pip{font-size:24px}.wager{height:22px;margin-bottom:2px}.wager.fresh .mini-chip{animation:chipBounce .62s cubic-bezier(.2,.8,.2,1) both}.wager.fresh .mini-chip:nth-child(2){animation-delay:.07s}.wager.fresh .mini-chip:nth-child(3){animation-delay:.14s}.mini-chip{width:15px;height:15px}.handline,.stackrow{display:flex;align-items:center;justify-content:space-between;gap:8px}.hand-name{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#e7f0ec;font-size:10px;font-weight:850;text-transform:uppercase}.chance{flex:0 0 auto;color:#a9bfb6;font-size:9px;font-weight:800}.chance b{color:#fff;font-size:12px}.equity-meter{height:6px;margin:5px 0;background:#ffffff0d;border:1px solid #ffffff09;border-radius:8px;overflow:hidden}.equity-meter span{display:block;height:100%;background:linear-gradient(90deg,var(--player),#f2d36d);border-radius:inherit;box-shadow:0 0 10px var(--player);transition:width .65s ease}.action{min-height:25px;padding:5px;margin-top:4px;font-size:10px}.action.fresh{animation:actionToast .5s ease}.next .action{background:linear-gradient(180deg,#f6db83,#c79c36);box-shadow:0 5px 15px #d9ad3b38}.stackrow{margin-top:5px;font-size:10px}.stackrow strong{font-size:11px}.statrow{margin-top:3px;font-size:8px}.statrow .plain-stat{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.ticker{min-height:46px;grid-template-columns:auto minmax(220px,1fr) auto;gap:10px;padding:8px 13px;border-radius:11px}.ticker-label{display:flex;align-items:center;gap:6px}.ticker-label:before{content:'';width:7px;height:7px;border-radius:50%;background:#ee4c40;box-shadow:0 0 10px #ff5a4d;animation:pulse 1.4s infinite}.commentary{font-size:14px}.commentary.fresh{animation:tickerSlide .42s ease}.history{max-width:460px;overflow:hidden;text-overflow:ellipsis;color:#779488;font-size:8px}.history:before{content:'RECENT  ';color:#d2b95d;font-weight:900;letter-spacing:.1em}
.winner-banner{position:absolute;z-index:20;left:50%;top:43%;width:min(680px,74%);transform:translate(-50%,-34%) scale(.84);padding:20px 26px 22px;border:1px solid #ffe38abb;border-radius:22px;background:radial-gradient(circle at 50% 0,#4a3711ee 0,#151208f5 42%,#040705fa 100%);box-shadow:0 0 0 2px #d1a63c3d,0 30px 100px #000f,0 0 82px #f2c55266,inset 0 1px #fff3;opacity:0;visibility:hidden;text-align:center;overflow:hidden;transition:opacity .2s,transform .55s cubic-bezier(.12,.84,.2,1),visibility .2s}.winner-banner:before{content:'';position:absolute;inset:-45% -25%;background:linear-gradient(115deg,transparent 37%,#fff7 49%,transparent 58%);opacity:.45;transform:translateX(-54%)}.winner-banner.show{opacity:1;visibility:visible;transform:translate(-50%,-50%) scale(1)}.winner-banner.show:before{animation:winnerSweep 1.45s .12s ease both}.winner-kicker{position:relative;color:#eac65d;font-size:9px;font-weight:950;letter-spacing:.24em}.winner-title{position:relative;margin-top:5px;color:#fff2b7;font-size:18px;font-weight:950;letter-spacing:.22em}.winner-player{position:relative;margin-top:3px;color:#fff;font-size:38px;font-weight:950;letter-spacing:.025em;line-height:1.05;text-transform:uppercase}.winner-hand{position:relative;display:inline-block;margin-top:8px;padding:6px 14px;border:1px solid #f1cd6688;border-radius:999px;background:#080d09d9;color:#ffe39a;font-size:15px;font-weight:950;letter-spacing:.08em;text-transform:uppercase}.winner-card-row{position:relative;display:flex;justify-content:center;align-items:center;gap:7px;min-height:74px;margin:11px auto 7px;perspective:900px}.winner-card-row .card{width:50px;height:70px;border-radius:7px;box-shadow:0 9px 18px #000b}.winner-card-row .card-corner{left:5px;top:5px}.winner-card-row .card-corner b{font-size:15px}.winner-card-row .card-corner i{font-size:11px}.winner-card-row .card-corner.bottom{right:5px;bottom:5px;left:auto;top:auto}.winner-card-row .card-pip{font-size:30px}.winner-plus{align-self:center;margin:0 3px;padding:4px 7px;border-radius:999px;background:#ffffff12;color:#99b5aa;font-size:8px;font-weight:950;letter-spacing:.12em}.winner-explainer{max-width:420px;color:#b9c8c2;font-size:12px;font-weight:800}.winner-detail{position:relative;margin:5px auto 0;max-width:560px;color:#d7e1dc;font-size:13px;line-height:1.35}.winner-amount{position:relative;display:inline-block;margin-top:11px;padding:7px 16px;border-radius:18px;background:linear-gradient(180deg,#ffe28a,#c99734);color:#17170f;font-size:15px;font-weight:950;text-shadow:none;box-shadow:0 8px 22px #0008}
.celebration{position:absolute;z-index:19;inset:0;overflow:hidden;pointer-events:none;visibility:hidden}.celebration.show{visibility:visible}.confetti{position:absolute;left:var(--x);top:-20px;width:8px;height:16px;border-radius:2px;background:var(--c);animation:confettiFall var(--d) var(--delay) ease-in both}
[data-seats='5'] .player,[data-seats='6'] .player{padding-left:8px;padding-right:8px}.seats-many .model,.seats-many .model-source,.seats-many .statrow{display:none}.seats-many .name{font-size:14px}.seats-many .badge{font-size:6px}.seats-many .avatar{display:none}.seats-many .hole{margin-top:3px}
.compact .storybar{grid-template-columns:auto 1fr}.compact .street-progress{display:none}.compact .player{min-height:175px}.compact .stage-help,.compact .statrow{display:none}
@keyframes tableSweep{0%,18%{transform:translateX(-42%)}62%,100%{transform:translateX(42%)}}
@keyframes numberBump{0%{transform:scale(1)}45%{transform:scale(1.22);color:#fff2a9}100%{transform:scale(1)}}
@keyframes tensionPulse{50%{filter:brightness(1.25);box-shadow:0 0 26px #d44a3655}}
@keyframes stepArrival{0%{opacity:.4;transform:translateY(5px) scale(.95)}100%{opacity:1;transform:none}}
@keyframes cardSheen{0%{transform:translateX(-70%)}100%{transform:translateX(70%)}}
@keyframes actingPulse{50%{transform:scale(1.08);box-shadow:0 0 17px #efd06d}}
@keyframes chipBounce{0%{opacity:0;transform:translateY(24px) scale(.6)}65%{opacity:1;transform:translateY(-4px) scale(1.12)}100%{transform:none}}
@keyframes actionToast{0%{opacity:.25;transform:translateY(8px)}100%{opacity:1;transform:none}}
@keyframes tickerSlide{0%{opacity:0;transform:translateX(18px)}100%{opacity:1;transform:none}}
@keyframes winnerHalo{50%{box-shadow:0 0 0 2px #f2cf68,0 0 50px #e6b94abb}}
@keyframes winnerSweep{0%{transform:translateX(-60%) rotate(4deg)}100%{transform:translateX(60%) rotate(4deg)}}
@keyframes confettiFall{0%{opacity:0;transform:translateY(-30px) rotate(0)}8%{opacity:1}100%{opacity:0;transform:translateY(780px) rotate(720deg)}}
/* Casino seated-table layout: players orbit the felt; bottom bar carries broadcast context. */
.table{position:relative;min-height:610px;display:block;padding:0 2.5%}.center{position:absolute;z-index:4;left:50%;top:47%;width:min(560px,48vw);transform:translate(-50%,-50%)}.dealer-station{position:absolute;z-index:5;left:50%;top:4%;width:318px;transform:translateX(-50%);display:grid;grid-template-columns:auto 1fr auto;align-items:center;gap:10px;padding:8px 12px;border:1px solid #efd16b4a;border-radius:16px;background:linear-gradient(180deg,#07130ff2,#020906f6);box-shadow:0 12px 30px #0009,inset 0 1px #fff1}.dealer-icon{width:38px;height:38px;border-radius:50%;background:radial-gradient(circle at 50% 28%,#f5d99c 0 20%,#2c1d14 21% 36%,#0c1712 37%);border:1px solid #efd16b66;box-shadow:0 0 18px #e7bd4d33}.dealer-copy{min-width:0}.dealer-copy strong{display:block;color:#ffe28a;font-size:10px;font-weight:950;letter-spacing:.14em}.dealer-copy small{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#9fb6ac;font-size:8px;font-weight:800}.dealer-tray{display:flex;gap:3px}.tray-chip{width:12px;height:24px;border-radius:4px;background:repeating-linear-gradient(180deg,#f4d77e 0 3px,#8e322b 3px 6px);box-shadow:0 2px 5px #0008}.deck-stack{position:absolute;left:calc(50% + 190px);top:16%;width:48px;height:66px;border-radius:8px;background:linear-gradient(145deg,#14335a,#071a2e);border:1px solid #d8c06b55;box-shadow:6px 5px 0 #061422,12px 10px 0 #040c14,0 8px 18px #000b}.deck-stack:after{content:'DECK';position:absolute;inset:0;display:grid;place-items:center;color:#d9c67477;font-size:8px;font-weight:950;letter-spacing:.12em}.burn-stack{position:absolute;left:calc(50% - 240px);top:16%;padding:6px 9px;border:1px dashed #d7bf6d44;border-radius:9px;background:#06130fd9;color:#a7b8b0;font-size:8px;font-weight:900;letter-spacing:.1em}.center .potline{margin-top:3px}.players{position:absolute;z-index:6;inset:0;display:block;pointer-events:none}.player{position:absolute;pointer-events:auto;width:265px;min-height:186px;padding:9px 10px 8px}.player:before{content:'';position:absolute;z-index:-2;left:50%;top:50%;width:120px;height:28px;transform:translate(-50%,-50%);border-radius:50%;background:radial-gradient(ellipse,#0007 0,#0000 70%)}.seat-label{position:absolute;left:10px;top:-12px;padding:3px 8px;border-radius:999px;background:#07130ff0;border:1px solid #ffffff18;color:#98b1a6;font-size:7px;font-weight:950;letter-spacing:.12em}.stack-graphic{display:flex;align-items:flex-end;gap:2px}.stack-chip{width:13px;border-radius:4px 4px 2px 2px;background:repeating-linear-gradient(180deg,#fff4b8 0 3px,var(--player,#b83632) 3px 6px);border:1px solid #0005;box-shadow:0 2px 5px #0009}.stack-chip:nth-child(1){height:17px}.stack-chip:nth-child(2){height:23px}.stack-chip:nth-child(3){height:14px}body[data-seats="2"] .player:nth-child(1){left:8%;bottom:7%}body[data-seats="2"] .player:nth-child(2){right:8%;top:13%}body[data-seats="3"] .player:nth-child(1){left:8%;bottom:7%}body[data-seats="3"] .player:nth-child(2){right:8%;bottom:7%}body[data-seats="3"] .player:nth-child(3){left:50%;top:8%;transform:translateX(-50%)}body[data-seats="4"] .player:nth-child(1){left:5%;bottom:7%}body[data-seats="4"] .player:nth-child(2){right:5%;bottom:7%}body[data-seats="4"] .player:nth-child(3){left:6%;top:14%}body[data-seats="4"] .player:nth-child(4){right:6%;top:14%}body[data-seats="5"] .player:nth-child(1){left:5%;bottom:7%}body[data-seats="5"] .player:nth-child(2){left:50%;bottom:5%;transform:translateX(-50%)}body[data-seats="5"] .player:nth-child(3){right:5%;bottom:7%}body[data-seats="5"] .player:nth-child(4){left:7%;top:13%}body[data-seats="5"] .player:nth-child(5){right:7%;top:13%}body[data-seats="6"] .player:nth-child(1){left:3%;bottom:7%}body[data-seats="6"] .player:nth-child(2){left:50%;bottom:5%;transform:translateX(-50%)}body[data-seats="6"] .player:nth-child(3){right:3%;bottom:7%}body[data-seats="6"] .player:nth-child(4){left:3%;top:13%}body[data-seats="6"] .player:nth-child(5){left:50%;top:8%;transform:translateX(-50%)}body[data-seats="6"] .player:nth-child(6){right:3%;top:13%}.ticker{grid-template-columns:auto minmax(260px,1.2fr) minmax(320px,1fr) minmax(230px,.7fr);min-height:64px}.broadcast-context{min-width:0;display:grid;gap:3px}.broadcast-context strong{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff0b4;font-size:11px;font-weight:950}.broadcast-context span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#9fb8ad;font-size:10px}.compact .table{min-height:360px;display:grid}.compact .dealer-station,.compact .deck-stack,.compact .burn-stack{display:none}.compact .center{position:relative;left:auto;top:auto;width:auto;transform:none}.compact .players{position:relative;display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:7px}.compact .player{position:relative;left:auto!important;right:auto!important;top:auto!important;bottom:auto!important;transform:none!important;width:auto;min-height:160px}.compact .ticker{grid-template-columns:auto 1fr}.compact .broadcast-context,.compact .history{display:none}
@media(max-width:1100px){.storybar{grid-template-columns:auto 1fr}.street-progress{display:none}.players{grid-template-columns:repeat(2,1fr)}.header{grid-template-columns:1.4fr repeat(3,1fr)}.header .optional{display:none}}
.director-lower-third{position:absolute;z-index:11;left:50%;bottom:92px;width:min(780px,72%);transform:translateX(-50%) translateY(12px);display:grid;grid-template-columns:auto 1fr;gap:12px;align-items:center;padding:10px 14px;border:1px solid #e8c76257;border-radius:14px;background:linear-gradient(100deg,#04110df2,#12281eef 54%,#060d0af2);box-shadow:0 12px 34px #000b,inset 0 1px #fff1;opacity:0;pointer-events:none;transition:opacity .25s,transform .35s ease}.director-lower-third.show{opacity:1;transform:translateX(-50%)}.director-mode{min-width:98px;padding:7px 9px;border-radius:9px;background:linear-gradient(180deg,#f2d26d,#a97a20);color:#14170e;text-shadow:none;font-size:8px;font-weight:950;letter-spacing:.16em;text-align:center}.director-copy{min-width:0}.director-copy strong{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff4c5;font-size:15px;font-weight:950}.director-copy span{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:2px;color:#adc3b9;font-size:10px;font-weight:800}.equity-race{position:absolute;z-index:10;left:50%;top:132px;width:min(620px,56%);transform:translateX(-50%);display:flex;gap:7px;justify-content:center;opacity:0;transition:opacity .25s}.equity-race.show{opacity:1}.race-runner{width:120px;padding:5px 6px;border:1px solid #ffffff18;border-radius:9px;background:#06120fec;box-shadow:0 7px 18px #0008}.race-runner b{display:flex;justify-content:space-between;color:#edf6f2;font-size:9px}.race-track{height:6px;margin-top:4px;border-radius:999px;background:#ffffff12;overflow:hidden}.race-track i{display:block;height:100%;width:var(--pct);border-radius:inherit;background:linear-gradient(90deg,var(--runner),#f3d26f);box-shadow:0 0 12px var(--runner);transition:width .65s ease}.recap-card{position:absolute;z-index:18;left:50%;top:43%;width:min(560px,62%);transform:translate(-50%,-42%) scale(.94);padding:17px 20px;border:1px solid #efd16b7a;border-radius:18px;background:linear-gradient(145deg,#151107f6,#06100cf7);box-shadow:0 24px 90px #000f,0 0 64px #e4b84744;opacity:0;visibility:hidden;text-align:center;transition:opacity .25s,transform .4s cubic-bezier(.16,.8,.2,1),visibility .25s}.recap-card.show{opacity:1;visibility:visible;transform:translate(-50%,-50%) scale(1)}.recap-kicker{color:#eac65d;font-size:8px;font-weight:950;letter-spacing:.22em}.recap-title{margin-top:5px;color:#fff4c4;font-size:24px;font-weight:950}.recap-detail{margin-top:5px;color:#cfddd7;font-size:12px;line-height:1.35}.recap-next{margin-top:10px;color:#8eb0a1;font-size:10px;font-weight:850}.recap-standings{display:flex;justify-content:center;gap:7px;margin-top:11px}.recap-rank{min-width:96px;padding:6px 8px;border:1px solid #ffffff14;border-radius:9px;background:#ffffff0b;color:#dce9e3;font-size:9px}.arc-strip{display:flex;gap:4px;margin-top:3px;flex-wrap:wrap}.arc-pill{padding:2px 5px;border-radius:999px;background:#ffffff10;color:#a9c1b7;font-size:6px;font-weight:950;letter-spacing:.05em}.arc-pill.hot{background:#d7aa3a;color:#17170f;text-shadow:none}.player.spotlight{z-index:7;box-shadow:0 0 0 2px #f4d777,0 0 42px color-mix(in srgb,var(--player) 48%,#f4d777),0 18px 40px #000c;transform:translateY(-8px) scale(1.018)}.player.dimmed{opacity:.58;filter:saturate(.55) brightness(.74)}body[data-table-skin="turbo"] .board{box-shadow:0 26px 90px #000f,inset 0 0 120px #37150988,0 0 70px #ff7b4a22}body[data-table-skin="deep"] .felt-ring{box-shadow:inset 0 0 110px #0c4d7a55,0 0 0 8px #0002,0 0 45px #61b7ff24}body[data-table-skin="splash"] .pot-chip.total{box-shadow:0 0 24px #5ed39a66}body[data-table-skin="high_roller"] .board{background:radial-gradient(ellipse at 50% 42%,#33205a 0,#16102f 40%,#070713 74%,#020207 100%)}body[data-director-mode="decision"] .board{box-shadow:0 26px 90px #000f,inset 0 0 135px #000a,0 0 0 1px #000}body[data-director-mode="big_pot"] .pot-chip.total,body[data-director-mode="all_in"] .pot-chip.total{animation:chipPulse .9s ease-in-out infinite}body[data-director-mode="all_in"] .board{box-shadow:0 26px 90px #000f,inset 0 0 125px #5a130d55,0 0 80px #b63c2f33}.board.fx-community .deck-stack:before{content:'';position:absolute;left:0;top:0;width:42px;height:58px;border-radius:7px;background:linear-gradient(145deg,#fdfbf2,#ddd7c8);box-shadow:0 8px 18px #000a;animation:deckToBoard .72s ease both}.board.fx-action .potline:after,.board.fx-winner .potline:after{content:'';display:inline-block;width:21px;height:21px;margin-left:4px;border-radius:50%;background:repeating-conic-gradient(#fff4b8 0 10deg,#b83632 10deg 20deg);border:3px solid #f1ce62;animation:chipToPot .7s ease both}.board.fx-winner .potline:after{animation:potSweep 1.1s ease both}.director-debug{position:absolute;z-index:30;left:28px;bottom:26px;display:none;padding:6px 9px;border:1px dashed #8bd5ff;background:#001e2be8;color:#a8e7ff;font-size:9px;font-weight:950;letter-spacing:.08em}.visual-debug .director-debug{display:block}.visual-debug .board{outline:2px dashed #8bd5ff;outline-offset:-54px}.director-off .director-lower-third,.director-off .equity-race,.director-off .recap-card{display:none!important}.compact .director-lower-third,.compact .equity-race,.compact .recap-card{display:none}.reduced .director-lower-third,.reduced .recap-card{transition:none}@keyframes deckToBoard{0%{opacity:0;transform:translate(0,0) rotate(0) scale(.75)}40%{opacity:1}100%{opacity:0;transform:translate(-190px,160px) rotate(-8deg) scale(1)}}@keyframes chipToPot{0%{opacity:0;transform:translateY(36px) scale(.65)}70%{opacity:1;transform:translateY(-5px) scale(1.1)}100%{opacity:0;transform:none}}@keyframes potSweep{0%{opacity:0;transform:translateX(-90px) scale(.7)}35%{opacity:1}100%{opacity:0;transform:translateX(120px) scale(1.18)}}
.casino-bumper{position:absolute;z-index:19;left:50%;top:42%;width:min(620px,64%);transform:translate(-50%,-44%) scale(.94);padding:18px 22px 20px;border:1px solid #ffd86c9c;border-radius:22px;background:radial-gradient(circle at 50% 0,#533714f2 0,#151006f8 44%,#030605fa 100%);box-shadow:0 26px 90px #000f,0 0 72px #e9bb4e55,inset 0 1px #fff3;opacity:0;visibility:hidden;text-align:center;overflow:hidden;pointer-events:none;transition:opacity .22s,transform .45s cubic-bezier(.16,.82,.2,1),visibility .22s}.casino-bumper.show{opacity:1;visibility:visible;transform:translate(-50%,-50%) scale(1)}.casino-bumper:before{content:'';position:absolute;inset:-50% -20%;background:linear-gradient(115deg,transparent 38%,#fff6 49%,transparent 59%);opacity:.38;transform:translateX(-60%)}.casino-bumper.show:before{animation:jackpotSweep 1.5s ease both}.bumper-safe{position:relative;display:inline-block;padding:4px 8px;border:1px solid #ffd86c55;border-radius:999px;background:#0008;color:#ffe6a2;font-size:8px;font-weight:950;letter-spacing:.14em}.bumper-kind{position:relative;margin-top:8px;color:#d6bb62;font-size:8px;font-weight:950;letter-spacing:.22em}.bumper-title{position:relative;margin-top:4px;color:#fff4c7;font-size:27px;font-weight:950;text-transform:uppercase;letter-spacing:.04em}.bumper-subtitle{position:relative;max-width:520px;margin:5px auto 0;color:#d9e4de;font-size:12px;line-height:1.35}.bumper-reels{position:relative;display:flex;justify-content:center;gap:10px;margin:13px auto 10px}.bumper-reel{width:92px;height:74px;display:grid;place-items:center;border:1px solid #ffe08a66;border-radius:12px;background:linear-gradient(180deg,#fff9d8,#d6b45a 48%,#4b300f);color:#18140c;text-shadow:none;font-size:20px;font-weight:950;box-shadow:0 10px 22px #000b,inset 0 1px #fff9;overflow:hidden}.casino-bumper.show .bumper-reel{animation:reelSettle .78s cubic-bezier(.2,.82,.2,1) both}.casino-bumper.show .bumper-reel:nth-child(2){animation-delay:.11s}.casino-bumper.show .bumper-reel:nth-child(3){animation-delay:.22s}.bumper-statline{position:relative;display:flex;justify-content:center;gap:8px;flex-wrap:wrap;margin-top:8px}.bumper-statline span{padding:5px 8px;border:1px solid #ffffff18;border-radius:999px;background:#ffffff0d;color:#dce8e3;font-size:9px;font-weight:850}.bumper-chips{position:absolute;inset:0;pointer-events:none}.bumper-chips i{position:absolute;top:-24px;width:14px;height:14px;border-radius:50%;background:repeating-conic-gradient(#fff6b7 0 12deg,#a8322e 12deg 24deg);border:3px solid #f2cb62;opacity:0}.casino-bumper.show .bumper-chips i{animation:chipRain 2.4s ease-in both}.bumper-chips i:nth-child(1){left:14%;animation-delay:.1s}.bumper-chips i:nth-child(2){left:28%;animation-delay:.38s}.bumper-chips i:nth-child(3){left:47%;animation-delay:.2s}.bumper-chips i:nth-child(4){left:66%;animation-delay:.52s}.bumper-chips i:nth-child(5){left:82%;animation-delay:.28s}.compact .casino-bumper{width:min(430px,86%);top:45%;padding:14px}.compact .bumper-title{font-size:19px}.compact .bumper-reel{width:68px;height:54px;font-size:15px}.reduced .casino-bumper,.reduced .bumper-reel{transition:none}.reduced .casino-bumper.show:before,.reduced .casino-bumper.show .bumper-reel,.reduced .casino-bumper.show .bumper-chips i{animation:none!important}.director-off .casino-bumper{display:none!important}@keyframes jackpotSweep{0%{transform:translateX(-62%) rotate(3deg)}100%{transform:translateX(62%) rotate(3deg)}}@keyframes reelSettle{0%{transform:translateY(-32px) rotateX(70deg);filter:blur(2px);opacity:.35}65%{transform:translateY(3px) rotateX(-10deg);filter:none;opacity:1}100%{transform:none;opacity:1}}@keyframes chipRain{0%{opacity:0;transform:translateY(-30px) rotate(0)}12%{opacity:1}100%{opacity:0;transform:translateY(310px) rotate(500deg)}}
.bumper-relevance{position:relative;display:inline-block;max-width:520px;margin:9px auto 0;padding:6px 10px;border:1px solid #ffffff18;border-radius:999px;background:#0007;color:#f6dda0;font-size:9px;font-weight:900;letter-spacing:.04em}.bumper-engagement,.winner-engagement{position:relative;max-width:560px;margin:10px auto 0;padding:8px 12px;border:1px solid #79e29f44;border-radius:12px;background:#03130ecc;color:#bff5d4;font-size:11px;font-weight:900;line-height:1.3}.bumper-engagement small,.winner-engagement small{display:block;margin-top:3px;color:#8fb4a4;font-size:8px;font-weight:950;letter-spacing:.1em;text-transform:uppercase}.audience-ribbon{position:absolute;z-index:12;left:24px;bottom:88px;width:min(460px,38vw);display:grid;grid-template-columns:auto 1fr;gap:10px;align-items:center;padding:10px 12px;border:1px solid #79e29f55;border-radius:16px;background:linear-gradient(125deg,#06140fec,#10271ff2);box-shadow:0 14px 38px #000c,inset 0 1px #fff1;opacity:0;transform:translateY(12px);pointer-events:none;transition:opacity .25s,transform .35s ease}.audience-ribbon.show{opacity:.98;transform:none}.audience-kicker{padding:7px 8px;border-radius:9px;background:#79e29f;color:#08130e;text-shadow:none;font-size:8px;font-weight:950;letter-spacing:.14em;text-align:center}.audience-copy{min-width:0}.audience-prompt{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff7ce;font-size:12px;font-weight:950}.audience-follow{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:2px;color:#bdebd0;font-size:10px;font-weight:850}.audience-safe{margin-top:3px;color:#86a99b;font-size:8px;font-weight:900;letter-spacing:.08em;text-transform:uppercase}.compact .audience-ribbon{left:14px;bottom:58px;width:min(360px,64vw);padding:8px}.compact .audience-prompt{font-size:10px}.compact .audience-follow,.compact .audience-safe{display:none}.director-off .audience-ribbon{display:none!important}.reduced .audience-ribbon{transition:none}.casino-bumper[data-family="equity_wheel"]{background:radial-gradient(circle at 50% 0,#63311ff2 0,#171006f8 46%,#030605fa 100%)}.casino-bumper[data-family="standings_ladder"]{background:radial-gradient(circle at 50% 0,#183d35f2 0,#071713f8 48%,#030605fa 100%)}.casino-bumper[data-family="format_marquee"]{background:radial-gradient(circle at 50% 0,#243b63f2 0,#080f1df8 48%,#030605fa 100%)}.casino-bumper[data-family="momentum_meter"]{background:radial-gradient(circle at 50% 0,#663318f2 0,#1a0d05f8 48%,#030605fa 100%)}
.casino-room{position:absolute;z-index:18;inset:106px 36px 74px;display:grid;grid-template-columns:minmax(0,1.1fr) minmax(320px,.68fr);grid-template-rows:auto 1fr auto;gap:12px;padding:18px;border:1px solid #63f6ff78;border-radius:26px;background:radial-gradient(circle at 28% 16%,#23326ddd 0,#10072cea 38%,#02040df8 100%);box-shadow:0 32px 110px #000f,0 0 86px #58f6ff33,0 0 98px #ff58e62c,inset 0 1px #fff2;opacity:0;visibility:hidden;transform:scale(.985);pointer-events:none;overflow:hidden;transition:opacity .28s ease,transform .5s cubic-bezier(.16,.82,.2,1),visibility .28s}.casino-room.show{opacity:.99;visibility:visible;transform:none}.casino-room:before{content:'';position:absolute;inset:-24%;background:linear-gradient(115deg,transparent 34%,#58f6ff12 46%,#ff58e61a 50%,transparent 62%),repeating-linear-gradient(90deg,#ffffff06 0 1px,transparent 1px 72px);animation:roomSweep 9s linear infinite;pointer-events:none}.casino-room-head,.casino-room-stage,.casino-bankroll,.casino-host,.casino-outcome{position:relative;z-index:1}.casino-room-head{grid-column:1/-1;display:grid;grid-template-columns:auto 1fr auto;gap:12px;align-items:center}.room-kicker{padding:7px 9px;border-radius:10px;background:linear-gradient(90deg,#6df7ff,#ff58e6);color:#030813;text-shadow:none;font-size:9px;font-weight:950;letter-spacing:.16em}.room-title{color:#fff6ff;font-size:28px;font-weight:950;letter-spacing:.04em;text-transform:uppercase;text-shadow:0 0 20px #ff58e676}.room-safe{justify-self:end;max-width:330px;color:#bdfcff;font-size:8px;font-weight:950;letter-spacing:.12em;text-align:right;text-transform:uppercase}.casino-room-stage{min-width:0;display:grid;align-content:center;gap:13px;padding:14px;border:1px solid #64f7ff26;border-radius:20px;background:#030817aa}.casino-table-lines{position:absolute;inset:34px 10% 34px;border:2px solid #6df7ff2e;border-radius:50%;box-shadow:inset 0 0 60px #ff58e61f}.casino-card-row{position:relative;display:flex;justify-content:center;align-items:center;gap:8px;min-height:86px}.casino-card-row .card{width:56px;height:78px}.casino-hand-label{position:relative;display:flex;justify-content:center;gap:8px;align-items:center;color:#7ef8ff;font-size:10px;font-weight:950;letter-spacing:.14em;text-transform:uppercase}.casino-hand-label b{padding:4px 8px;border-radius:999px;background:#ff58e6;color:#fff;text-shadow:none}.casino-participant-strip{position:relative;display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:8px}.casino-participant{min-width:0;padding:8px;border:1px solid color-mix(in srgb,var(--ai-color,#65f7ff) 58%,#ffffff 6%);border-radius:12px;background:#06101fd9;box-shadow:0 0 18px color-mix(in srgb,var(--ai-color,#65f7ff) 28%,transparent)}.casino-participant strong{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff;font-size:13px}.casino-participant small{display:block;margin-top:2px;color:#a8d9df;font-size:8px;font-weight:900;text-transform:uppercase}.casino-mini-cards{display:flex;gap:4px;margin-top:7px}.casino-mini-cards .card{width:31px;height:43px;border-radius:5px;padding:4px}.casino-mini-cards .card-corner b{font-size:10px}.casino-mini-cards .card-corner i{font-size:8px}.casino-mini-cards .card-pip{font-size:17px}.casino-bankroll{display:grid;align-content:start;gap:7px;padding:13px;border:1px solid #ff58e642;border-radius:18px;background:#050716d9}.bankroll-title{color:#ffdcff;font-size:12px;font-weight:950;letter-spacing:.16em;text-transform:uppercase}.bankroll-row{display:grid;grid-template-columns:1fr auto;gap:8px;align-items:center;padding:8px;border-radius:10px;background:#ffffff09}.bankroll-row b{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff;font-size:12px}.bankroll-row span{color:#7df8ff;font-size:11px;font-weight:950}.bankroll-row small{grid-column:1/-1;color:#e8c0ff;font-size:8px;font-weight:900;text-transform:uppercase}.casino-host{grid-column:1/-1;display:grid;grid-template-columns:auto 1fr;gap:10px;align-items:center;padding:10px 12px;border:1px solid #64f7ff40;border-radius:16px;background:#020713e8}.host-avatar{width:36px;height:36px;border-radius:50%;background:radial-gradient(circle,#f7ffff 0 9%,#70f6ff 10% 29%,#ff58e6 30% 42%,#09051e 43%);box-shadow:0 0 24px #58f6ff5a}.host-copy strong{display:block;color:#fff7ff;font-size:15px;font-weight:950}.host-copy span{display:block;margin-top:2px;color:#bcecf2;font-size:11px;font-weight:850}.casino-outcome{grid-column:1/-1;justify-self:center;min-width:min(680px,86%);padding:10px 18px;border:1px solid #ffe66b70;border-radius:999px;background:linear-gradient(90deg,#06101cee,#34114bf0,#06101cee);color:#fff3a6;font-size:13px;font-weight:950;text-align:center;box-shadow:0 0 30px #ff58e629}.casino-room[data-game="poker"]{display:none}.casino-room[data-game="blackjack"]{background:radial-gradient(circle at 28% 18%,#17335ddd 0,#07152fea 46%,#02040df8 100%)}.casino-room[data-game="baccarat"]{background:radial-gradient(circle at 28% 18%,#4c165bdd 0,#14072fea 44%,#02040df8 100%)}.compact .casino-room{inset:76px 16px 50px;grid-template-columns:1fr;padding:12px}.compact .casino-room-head{grid-template-columns:1fr}.compact .room-safe{justify-self:start;text-align:left}.compact .casino-bankroll{display:none}.compact .room-title{font-size:20px}.director-off .casino-room{display:none!important}.reduced .casino-room,.reduced .casino-room:before{transition:none;animation:none!important}@keyframes roomSweep{0%{transform:translateX(-8%)}50%{transform:translateX(8%)}100%{transform:translateX(-8%)}}
.broadcast-rotator{position:absolute;z-index:12;right:24px;top:126px;width:min(380px,28vw);min-height:214px;padding:13px 14px 12px;border:1px solid #e8c76255;border-radius:18px;background:linear-gradient(150deg,#07140ff0,#10271ff2 58%,#050908f4);box-shadow:0 18px 48px #000c,inset 0 1px #fff1;backdrop-filter:blur(14px);opacity:.96;transform:translateX(0);transition:opacity .25s,transform .35s ease}.broadcast-rotator.hidden{opacity:0;transform:translateX(24px);pointer-events:none}.desk-head{display:flex;align-items:center;justify-content:space-between;gap:8px}.desk-kicker{color:#e7c765;font-size:8px;font-weight:950;letter-spacing:.18em;text-transform:uppercase}.desk-dots{display:flex;gap:4px}.desk-dot{width:6px;height:6px;border-radius:50%;background:#ffffff26}.desk-dot.on{background:#e7c765;box-shadow:0 0 9px #e7c765}.desk-title{margin-top:5px;color:#fff4cf;font-size:19px;font-weight:950;letter-spacing:.02em}.desk-subtitle{min-height:29px;margin-top:4px;color:#a9c2b7;font-size:10px;line-height:1.35}.desk-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:7px;margin-top:10px}.desk-stat{min-width:0;padding:7px 8px;border:1px solid #ffffff14;border-radius:10px;background:#ffffff0b}.desk-stat small{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#84a297;font-size:7px;font-weight:950;letter-spacing:.1em;text-transform:uppercase}.desk-stat strong{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:3px;color:#fff;font-size:13px;font-weight:950}.desk-list{display:grid;gap:5px;margin-top:10px}.desk-row{display:flex;align-items:center;justify-content:space-between;gap:8px;padding:6px 7px;border-radius:9px;background:#ffffff08;color:#dce8e3;font-size:9px;font-weight:850}.desk-row b{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff}.desk-row span{flex:0 0 auto;color:#f0ce70}.desk-quote{margin-top:10px;padding:9px 10px;border-left:3px solid #e7c765;border-radius:9px;background:#0005;color:#f4dd93;font-size:12px;font-weight:850;line-height:1.35}.desk-foot{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-top:10px;color:#78968a;font-size:8px;font-weight:900;letter-spacing:.08em;text-transform:uppercase}.desk-voice{color:#79e29f}.desk-voice.off{color:#7f938c}.compact .broadcast-rotator{right:14px;top:88px;width:min(310px,42vw);min-height:160px;padding:10px}.compact .desk-title{font-size:15px}.compact .desk-subtitle,.compact .desk-grid{display:none}.compact .desk-row{font-size:8px}.director-off .broadcast-rotator{display:none!important}body[data-director-mode="recap"] .broadcast-rotator,body[data-director-mode="showdown"] .broadcast-rotator{opacity:.72}@media(max-width:1100px){.broadcast-rotator{display:none}}.reduced .broadcast-rotator{transition:none}
/* Cyberpunk player identity pass: scalable OBS-native avatars and underground AI casino atmosphere. */
.brand:after{content:'UNDERGROUND AI CASINO'}
.table:before{content:'';position:absolute;z-index:0;inset:0 3% 8%;border-radius:48%;background:
 linear-gradient(90deg,transparent 0 9%,#6af5ff10 9.5% 10%,transparent 10.5% 20%),
 linear-gradient(0deg,transparent 0 13%,#d878ff0d 13.5% 14%,transparent 14.5% 28%),
 radial-gradient(ellipse at 50% 42%,transparent 0 46%,#5af2ff14 52%,transparent 61%);
opacity:.34;mask-image:radial-gradient(ellipse at 50% 44%,#000 0 57%,transparent 72%);pointer-events:none}
.felt-ring{border-color:#55f4ff30;box-shadow:inset 0 0 95px #0008,0 0 0 8px #0002,0 0 42px #5df4ff18}
.player{background:linear-gradient(150deg,#07151cee,#02070cf6 54%,#071d18ef);border-color:#78f7ff1a}.player:after{background:radial-gradient(circle at 20% 0,var(--player,#446c5b) 0,transparent 38%),linear-gradient(110deg,transparent 0 52%,#ffffff08 53%,transparent 55%);opacity:.18}.player.spotlight{box-shadow:0 0 0 1px #67efff66,0 0 34px color-mix(in srgb,var(--player) 38%,transparent),0 16px 32px #000d}
.avatar.cyber-avatar{position:relative;flex:0 0 42px;width:42px;height:42px;border:1px solid color-mix(in srgb,var(--player) 70%,#fff 20%);border-radius:14px;background:radial-gradient(circle at 50% 24%,#ffffff2a 0 12%,transparent 26%),linear-gradient(145deg,color-mix(in srgb,var(--player) 75%,#ffffff 10%),#06121a 58%,#020608);box-shadow:0 0 20px color-mix(in srgb,var(--player) 44%,transparent),inset 0 1px #fff4;overflow:hidden;transform:translateZ(0)}
.avatar.cyber-avatar:before{content:'';position:absolute;inset:3px;border:1px solid #ffffff1d;border-radius:11px;clip-path:polygon(0 0,70% 0,100% 30%,100% 100%,30% 100%,0 70%)}
.avatar.cyber-avatar:after{content:'';position:absolute;left:-20%;right:-20%;top:48%;height:1px;background:linear-gradient(90deg,transparent,#9ffaffcc,transparent);box-shadow:0 0 10px #69eeff;opacity:.75}
.avatar-orbit{position:absolute;inset:-10px;border:1px dashed color-mix(in srgb,var(--player) 62%,#7df4ff 28%);border-radius:50%;opacity:.36;transform:rotate(-22deg)}
.avatar-face{position:absolute;left:9px;right:9px;top:8px;bottom:7px;border-radius:12px 12px 9px 9px;background:linear-gradient(180deg,#07131b,#010406);box-shadow:inset 0 0 0 1px #ffffff16}
.avatar-eye{position:absolute;left:5px;right:5px;top:9px;height:5px;border-radius:999px;background:linear-gradient(90deg,var(--player),#bdfcff);box-shadow:0 0 10px color-mix(in srgb,var(--player) 60%,#6ff7ff)}
.avatar-visor{position:absolute;left:3px;right:3px;top:16px;height:2px;background:#ffffff55;box-shadow:0 5px 0 #ffffff1e}
.avatar-node{position:absolute;left:50%;bottom:4px;width:6px;height:6px;border-radius:50%;background:var(--player);box-shadow:0 0 8px var(--player);transform:translateX(-50%)}
.avatar-sigil{position:absolute;right:2px;bottom:1px;min-width:17px;padding:1px 3px;border:1px solid #0008;border-radius:6px;background:#f7f2d7;color:#05100f;text-shadow:none;font-size:8px;font-weight:950;letter-spacing:.02em;text-align:center}
.avatar.cyber-avatar[data-avatar*="jackal"]{border-radius:18px 8px 18px 8px}.avatar.cyber-avatar[data-avatar*="phantom"] .avatar-face{clip-path:polygon(10% 0,90% 0,100% 52%,66% 100%,34% 100%,0 52%)}.avatar.cyber-avatar[data-avatar*="oracle"] .avatar-orbit{border-style:solid;opacity:.5}.avatar.cyber-avatar[data-avatar*="nebula"]{box-shadow:0 0 22px #61b7ff75,inset 0 1px #fff4}.avatar.cyber-avatar[data-avatar*="warden"] .avatar-face{border-radius:6px}.avatar.cyber-avatar[data-avatar*="syndicate"] .avatar-eye{background:linear-gradient(90deg,#5ed39a,#e8ffe8)}
.persona-tag{color:#9ff2ff;letter-spacing:.09em}.player.next .avatar.cyber-avatar{animation:avatarScan 1.5s ease-in-out infinite}.player.winner .avatar.cyber-avatar{animation:winnerAvatar 1.25s ease-in-out infinite}.seats-many .avatar.cyber-avatar{display:grid;flex-basis:30px;width:30px;height:30px;border-radius:10px}.seats-many .avatar-face{left:6px;right:6px;top:6px;bottom:5px}.seats-many .avatar-eye{top:7px}.seats-many .avatar-sigil{display:none}.compact .avatar.cyber-avatar{flex-basis:34px;width:34px;height:34px;border-radius:11px}.compact .avatar-face{left:7px;right:7px;top:6px;bottom:6px}.compact .avatar-sigil{font-size:7px}
.lounge-chip{display:grid;grid-template-columns:auto 1fr auto;align-items:center;gap:5px;max-width:190px;margin-top:4px;padding:3px 6px;border:1px solid #ff58e64d;border-radius:999px;background:linear-gradient(90deg,#14061fcc,#06151dcc);box-shadow:0 0 14px #ff58e61d;color:#fce7ff;text-shadow:none}.lounge-chip:before{content:'◈';color:#65f7ff;text-shadow:0 0 9px #65f7ff}.lounge-drink{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:7px;font-weight:950;letter-spacing:.08em;text-transform:uppercase}.lounge-mood{color:#78f7ff;font-size:7px;font-weight:900;text-transform:uppercase}.lounge-meter{grid-column:1/-1;height:3px;border-radius:999px;background:#ffffff14;overflow:hidden}.lounge-meter i{display:block;height:100%;width:calc(var(--charge,0) * 1%);background:linear-gradient(90deg,#58f3ff,#ff58e6);box-shadow:0 0 8px #ff58e6}.seats-many .lounge-chip{display:none}
@keyframes avatarScan{50%{box-shadow:0 0 28px color-mix(in srgb,var(--player) 70%,#6ff7ff),inset 0 1px #fff6;transform:translateY(-1px)}}@keyframes winnerAvatar{50%{transform:scale(1.08);box-shadow:0 0 30px #f8d86f,0 0 18px color-mix(in srgb,var(--player) 60%,transparent)}}
/* Cyberpunk legibility pass: holo cards, neon bumpers, and lower-obstruction analysis glass. */
.board{border-color:#67f6ff52;border-top-color:#ff58e6;box-shadow:0 26px 90px #000f,inset 0 0 130px #120028a8,0 0 42px #55f5ff18}.board:after{box-shadow:inset 0 0 0 1px #8af7ff24,inset 0 -70px 100px #0005,0 0 42px #ff55df12;pointer-events:none}.stage,.pot-chip.total{border-color:#76f7ff80;box-shadow:0 0 18px #42ecff26,inset 0 0 16px #101b45}
.card.holo-card{background:linear-gradient(145deg,#f8fdff 0,#dff8ff 44%,#f9e9ff 100%);border:1px solid #7cf7ff;color:#06171d;box-shadow:0 12px 24px #000d,0 0 16px #5cf3ff38,inset 0 0 0 1px #fff,inset 0 -18px 24px #9c44ff12}.card.holo-card:before{inset:5px;border-color:#29c9ff38;box-shadow:inset 0 0 0 1px #ff55e61a}.card.holo-card:after{content:'';position:absolute;z-index:1;right:-18px;bottom:-18px;width:62px;height:62px;border:1px solid #5af4ff33;border-radius:50%;background:linear-gradient(90deg,transparent 48%,#49f0ff38 49% 51%,transparent 52%),linear-gradient(0deg,transparent 48%,#ff58e638 49% 51%,transparent 52%);opacity:.55;pointer-events:none}.card.holo-card .card-corner,.card.holo-card .card-pip{z-index:2;text-shadow:0 0 10px currentColor}.card.holo-card .card-pip{opacity:.78;filter:drop-shadow(0 0 7px currentColor)}.card.holo-card.red{color:#d91f68}.card.holo-card:not(.red){color:#083c50}.card.holo-card.fresh{animation:cardFlip .72s cubic-bezier(.2,.76,.22,1) both,holoPulse .9s ease both;animation-delay:calc(var(--deal-index,0) * 90ms)}.hole .card.holo-card{box-shadow:0 7px 13px #000b,0 0 10px #5cf3ff28,inset 0 0 0 1px #fff}.classic-cards .card.holo-card{background:linear-gradient(145deg,#fff,#e8e4d8);border-color:#fff;box-shadow:0 10px 22px #000a}
.broadcast-rotator{right:18px;top:104px;width:min(322px,23vw);min-height:164px;padding:10px 11px 9px;border-color:#71f7ff50;background:linear-gradient(155deg,#06131cf0,#111235e8 54%,#06130ff2);box-shadow:0 16px 42px #000d,0 0 28px #43e9ff18,inset 0 1px #ffffff12}.desk-kicker{color:#76f7ff}.desk-dot.on{background:#ff58e6;box-shadow:0 0 9px #ff58e6}.desk-title{font-size:16px;color:#f2feff}.desk-subtitle{min-height:22px;font-size:9px}.desk-grid{gap:5px;margin-top:7px}.desk-stat{padding:5px 7px}.desk-list{gap:4px;margin-top:7px}.desk-row{padding:5px 6px}.desk-quote{margin-top:7px;padding:7px 8px;border-left-color:#ff58e6;color:#ffe2ff;font-size:10px}.desk-foot{margin-top:7px}.director-lower-third{max-width:min(680px,62vw)}
body[data-director-mode="decision"] .broadcast-rotator,body[data-director-mode="big_pot"] .broadcast-rotator,body[data-director-mode="all_in"] .broadcast-rotator{width:min(250px,19vw);min-height:auto;padding:8px 9px;opacity:.66;transform:translateX(8px) scale(.94);backdrop-filter:blur(18px)}body[data-director-mode="decision"] .broadcast-rotator .desk-subtitle,body[data-director-mode="decision"] .broadcast-rotator .desk-grid,body[data-director-mode="decision"] .broadcast-rotator .desk-list,body[data-director-mode="big_pot"] .broadcast-rotator .desk-grid,body[data-director-mode="big_pot"] .broadcast-rotator .desk-list,body[data-director-mode="all_in"] .broadcast-rotator .desk-grid,body[data-director-mode="all_in"] .broadcast-rotator .desk-list{display:none}body[data-director-mode="decision"] .desk-title,body[data-director-mode="big_pot"] .desk-title,body[data-director-mode="all_in"] .desk-title{font-size:13px}.audience-ribbon{width:min(390px,34vw);border-color:#57f3ff55;background:linear-gradient(125deg,#06151bec,#112037f2)}.audience-kicker{background:#58f1ff;color:#041016}
.casino-bumper{border-color:#6cf6ffb0;background:radial-gradient(circle at 50% 0,#43115ff2 0,#101333fa 44%,#020509fc 100%);box-shadow:0 28px 95px #000f,0 0 58px #50f4ff4a,0 0 86px #ff58e638,inset 0 1px #fff3}.casino-bumper:after{content:'';position:absolute;inset:10px;border:1px solid #61f7ff2c;border-radius:16px;background:linear-gradient(90deg,transparent 0 48%,#63f5ff18 49% 51%,transparent 52%),linear-gradient(0deg,transparent 0 48%,#ff58e618 49% 51%,transparent 52%);mask-image:linear-gradient(180deg,#000 0,transparent 75%);pointer-events:none}.bumper-safe{border-color:#64f6ff80;color:#cfffff;box-shadow:0 0 14px #4ff5ff24}.bumper-kind{color:#72f7ff}.bumper-title{color:#fff2ff;text-shadow:0 0 22px #ff58e67a}.bumper-reel{border-color:#64f6ff88;background:linear-gradient(180deg,#e9fdff,#75f6ff 43%,#292166 44%,#070b20 100%);color:#07131b;box-shadow:0 12px 26px #000c,0 0 18px #4cf3ff38,inset 0 1px #fff}.bumper-statline span,.bumper-relevance,.bumper-engagement{border-color:#66f6ff32;background:#06121dcc}.casino-bumper[data-family="format_marquee"],.casino-bumper[data-family="equity_wheel"],.casino-bumper[data-family="standings_ladder"],.casino-bumper[data-family="momentum_meter"]{background:radial-gradient(circle at 50% 0,#4a1268f2 0,#101333fa 45%,#020509fc 100%)}
@keyframes holoPulse{40%{box-shadow:0 12px 24px #000d,0 0 30px #5cf3ff70,inset 0 0 0 1px #fff}}
/* Night City pass: harder cyberpunk without sacrificing poker readability. */
body{background:
 radial-gradient(circle at 50% 50%,#071025 0,#02030a 62%,#000 100%),
 linear-gradient(90deg,#081728 1px,transparent 1px),
 linear-gradient(0deg,#081728 1px,transparent 1px);
 background-size:auto,46px 46px,46px 46px}
body:before{content:'';position:absolute;inset:0;pointer-events:none;background:repeating-linear-gradient(180deg,#ffffff05 0 1px,transparent 1px 5px);mix-blend-mode:screen;opacity:.26}
.board{border-color:#62f7ff7c;border-top-color:#ff38e8;background:
 radial-gradient(ellipse at 50% 42%,#043f3d 0,#091144 38%,#09081e 66%,#02030a 100%),
 linear-gradient(120deg,#43f7ff08 0 16%,transparent 16% 45%,#ff48e608 45% 58%,transparent 58%),
 repeating-linear-gradient(90deg,#62f7ff08 0 1px,transparent 1px 54px);
 box-shadow:0 30px 110px #000,0 0 0 1px #ff4de82c,0 0 72px #4df5ff2c,inset 0 0 150px #040014d8,inset 0 0 42px #4df5ff12}
.board:before{z-index:0;background:
 conic-gradient(from 90deg at 50% 50%,transparent 0 13%,#42f7ff14 15%,transparent 18% 42%,#ff42df18 45%,transparent 49% 100%),
 linear-gradient(105deg,transparent 38%,#58f6ff14 47%,#ff58e622 50%,#58f6ff10 53%,transparent 62%);
 animation:tableSweep 10s ease-in-out infinite;opacity:.95}
.brand,.metric,.storybar,.player,.ticker,.broadcast-rotator,.director-lower-third{border-color:#65f7ff2f;background:linear-gradient(155deg,#040917f0,#0b1335ed 52%,#031317f2);box-shadow:0 14px 34px #000b,0 0 22px #42efff12,inset 0 1px #ffffff12}
.logo{background:linear-gradient(90deg,#ffd85e,#ff49e8 45%,#69f7ff 82%);-webkit-background-clip:text;color:transparent;text-shadow:none;filter:drop-shadow(0 0 10px #ff4ee855)}
.live{color:#74fbff;text-shadow:0 0 9px #4ff5ff}.live:before{background:#65f7ff;box-shadow:0 0 0 5px #65f7ff24,0 0 12px #65f7ff}
.metric.emphasis{border-color:#ff58e766;background:linear-gradient(155deg,#211030f2,#060c18f2)}.metric.emphasis strong{color:#80fbff;text-shadow:0 0 14px #56f6ff}
.storybar{border-color:#ff58e644;background:linear-gradient(90deg,#080d21f4,#15114af0 50%,#061821f3)}.moment-badge{background:#101437;border-color:#63f7ff38;color:#77f8ff;text-shadow:0 0 9px #5df5ff}.moment-badge.hot{background:linear-gradient(135deg,#ff3d95,#41145b);box-shadow:0 0 24px #ff43db55,inset 0 0 0 1px #80f7ff55}.moment-badge.gold{background:linear-gradient(135deg,#6cf7ff,#ff58e6);color:#050914}
.table:after{content:'';position:absolute;z-index:0;inset:2% 5.5% 10%;border-radius:48%;background:
 radial-gradient(ellipse at 50% 50%,transparent 0 47%,#58f6ff16 50%,transparent 55%),
 repeating-radial-gradient(ellipse at 50% 50%,#ff58e610 0 1px,transparent 1px 28px);
 pointer-events:none;opacity:.64;filter:drop-shadow(0 0 18px #52efff22)}
.felt-ring{border-color:#61f7ff56;box-shadow:inset 0 0 100px #000c,0 0 0 8px #11002166,0 0 58px #58f6ff24,0 0 92px #ff58e614}.felt-ring:after{border-color:#ff58e638}
.dealer-station,.deck-stack,.burn-stack{filter:drop-shadow(0 0 12px #57f5ff33)}
.stage{border-color:#ff58e680;background:#100a25e6;color:#fef3ff;box-shadow:0 0 18px #ff58e62e,inset 0 0 20px #58f6ff16}.stage:before{background:#ff58e6;box-shadow:0 0 14px #ff58e6}
.card.holo-card{border:1px solid #8afcff;background:
 linear-gradient(150deg,#fafdff 0,#d7fbff 36%,#fff1ff 66%,#eefcff 100%),
 repeating-linear-gradient(135deg,#58f6ff11 0 2px,transparent 2px 12px);
 box-shadow:0 14px 28px #000e,0 0 20px #56f6ff48,0 0 34px #ff58e61f,inset 0 0 0 1px #fff,inset 0 -22px 34px #8d37ff18}
.card.holo-card:before{border-color:#27d9ff55;box-shadow:inset 0 0 0 1px #ff55e62a,0 0 14px #56f6ff18}.card.holo-card:after{background:
 linear-gradient(90deg,transparent 48%,#49f0ff55 49% 51%,transparent 52%),
 linear-gradient(0deg,transparent 48%,#ff58e655 49% 51%,transparent 52%),
 radial-gradient(circle,#ffffff3a 0 10%,transparent 11%);opacity:.78}
.card.holo-card .card-pip{opacity:.86;text-shadow:0 0 12px currentColor,0 0 26px currentColor}.card.placeholder{background:linear-gradient(145deg,#07122c,#030712);border-color:#65f7ff35;box-shadow:inset 0 0 24px #57f4ff12,0 0 16px #000}
.player{border-color:#65f7ff2b;background:linear-gradient(155deg,#050918f2,#0d1232f3 48%,#031419f4);box-shadow:0 12px 30px #000c,0 0 18px color-mix(in srgb,var(--player) 22%,transparent),inset 0 1px #ffffff12}
.player:after{background:radial-gradient(circle at 18% 0,color-mix(in srgb,var(--player) 86%,#65f7ff 14%) 0,transparent 37%),linear-gradient(112deg,transparent 0 50%,#63f7ff0d 51%,transparent 54%),repeating-linear-gradient(180deg,#ffffff05 0 1px,transparent 1px 7px);opacity:.28}
.player.next{border-color:#ff58e6;box-shadow:0 0 0 1px #ff58e688,0 0 34px #ff58e63d,0 0 44px color-mix(in srgb,var(--player) 32%,transparent),0 18px 36px #000e}.player.next:before{background:linear-gradient(90deg,#6df7ff,#ff58e6);color:#050914;box-shadow:0 0 16px #ff58e64d}
.avatar.cyber-avatar{border-color:#7dfcff;background:radial-gradient(circle at 50% 20%,#fff5 0 11%,transparent 27%),linear-gradient(145deg,color-mix(in srgb,var(--player) 70%,#75f7ff 20%),#0a0d2c 52%,#02040d);box-shadow:0 0 26px color-mix(in srgb,var(--player) 44%,transparent),0 0 18px #58f6ff25,inset 0 1px #fff5}.avatar-eye{background:linear-gradient(90deg,#ff58e6,#79f7ff);box-shadow:0 0 13px #61f7ff}
.lounge-chip{border-color:#ff58e675;background:linear-gradient(90deg,#25103acc,#071d28dd);box-shadow:0 0 18px #ff58e626,0 0 12px #58f6ff17}.lounge-mood{color:#78f7ff;text-shadow:0 0 8px #58f6ff}
.pot-chip.total{border-color:#ff58e677;background:linear-gradient(180deg,#1c1036fa,#060a17f3);color:#fdf0ff;box-shadow:0 0 22px #ff58e633,0 7px 18px #000b}.pot-chip:before,.mini-chip{filter:saturate(1.25) drop-shadow(0 0 5px #ff58e655)}
.broadcast-rotator{border-color:#ff58e660;background:linear-gradient(160deg,#061421f2,#171044ee 52%,#070814f5);box-shadow:0 18px 52px #000e,0 0 32px #57f4ff1f,0 0 30px #ff58e61a,inset 0 1px #fff2}.desk-kicker{color:#8dfcff}.desk-title{color:#fff6ff;text-shadow:0 0 12px #ff58e640}.desk-row span{color:#79f7ff}.desk-quote{border-left-color:#ff58e6;background:#090518a8}
.ticker{border-color:#65f7ff2a;background:linear-gradient(90deg,#060917f4,#0a1732f1 50%,#070714f4)}.commentary{color:#8dfcff;text-shadow:0 0 10px #58f6ff4d}.broadcast-context strong{color:#ffe36d}
.casino-bumper{border-color:#ff58e6c2;box-shadow:0 30px 110px #000,0 0 70px #58f6ff50,0 0 100px #ff58e64b,inset 0 1px #fff4}.bumper-reel{background:linear-gradient(180deg,#eefdff,#66f7ff 42%,#ff58e6 43%,#17072c 100%);box-shadow:0 14px 30px #000d,0 0 22px #58f6ff4a,inset 0 1px #fff}
.visual-debug .board{box-shadow:0 0 0 2px #ff58e6,0 30px 110px #000,0 0 72px #4df5ff2c,inset 0 0 150px #040014d8}
/* Neon megacity layer: rainy skyline and diegetic signage behind the table. */
.city-backdrop{position:absolute;z-index:0;inset:0;border-radius:inherit;overflow:hidden;pointer-events:none;opacity:.96}.city-backdrop:before{content:'';position:absolute;inset:0;background:radial-gradient(circle at 19% 24%,#ff4ee633 0 6%,transparent 22%),radial-gradient(circle at 82% 31%,#55f6ff2a 0 7%,transparent 23%),linear-gradient(180deg,#09072100 0 42%,#02040ee8 100%);mix-blend-mode:screen}.city-backdrop:after{content:'';position:absolute;inset:0;background:linear-gradient(90deg,transparent 0 47%,#65f7ff0c 49% 51%,transparent 53%),repeating-linear-gradient(0deg,transparent 0 27px,#ff58e60a 28px,#63f7ff08 29px,transparent 31px);opacity:.55;mask-image:radial-gradient(ellipse at 50% 45%,#000 0 68%,transparent 91%)}
.city-rain{position:absolute;inset:-20% -10%;background:repeating-linear-gradient(112deg,transparent 0 18px,#83f7ff24 19px 20px,transparent 21px 44px);opacity:.36;transform:translateZ(0);animation:cityRain 6.8s linear infinite}.city-skyline{position:absolute;left:4%;right:4%;top:58px;height:210px;display:flex;align-items:flex-end;gap:9px;padding:0 18px;opacity:.58;filter:drop-shadow(0 0 18px #54f5ff2e) drop-shadow(0 0 28px #ff58e620);mask-image:linear-gradient(180deg,#000 0 70%,transparent 100%)}.city-skyline i{display:block;flex:1;max-width:82px;height:var(--h,45%);border:1px solid #62f7ff20;border-bottom:0;border-radius:5px 5px 0 0;background:linear-gradient(180deg,#16235df0,#07091df4 44%,#02030bf6),repeating-linear-gradient(90deg,transparent 0 8px,#60f7ff42 9px 11px,transparent 12px 21px),repeating-linear-gradient(0deg,transparent 0 12px,#ff58e642 13px 15px,transparent 16px 27px);box-shadow:inset 0 1px #ffffff18,0 0 12px #55f6ff17}.city-skyline i:nth-child(1){--h:38%;max-width:48px}.city-skyline i:nth-child(2){--h:64%;max-width:62px}.city-skyline i:nth-child(3){--h:45%;max-width:54px}.city-skyline i:nth-child(4){--h:78%;max-width:70px}.city-skyline i:nth-child(5){--h:54%;max-width:44px}.city-skyline i:nth-child(6){--h:88%;max-width:78px}.city-skyline i:nth-child(7){--h:49%;max-width:58px}.city-skyline i:nth-child(8){--h:70%;max-width:64px}.city-skyline i:nth-child(9){--h:42%;max-width:50px}.city-skyline i:nth-child(10){--h:62%;max-width:74px}.city-skyline i:nth-child(even){background-color:#111342}.city-skyline i:nth-child(4),.city-skyline i:nth-child(6){border-color:#ff58e638;box-shadow:inset 0 1px #ffffff18,0 0 18px #ff58e620}
.city-sign{position:absolute;z-index:1;padding:5px 8px;border:1px solid #64f7ff54;border-radius:8px;background:#050817b8;color:#8dfcff;text-shadow:0 0 10px currentColor;font-size:8px;font-weight:950;letter-spacing:.16em;text-transform:uppercase;box-shadow:0 0 18px #54f6ff20,inset 0 1px #ffffff12}.city-sign b{color:#ff58e6;text-shadow:0 0 12px #ff58e6}.city-sign.left{left:34px;top:88px;transform:rotate(-1.5deg)}.city-sign.right{right:34px;top:88px;transform:rotate(1.5deg)}.city-sign.lower{right:34px;bottom:74px;color:#ffe66b;border-color:#ff58e654;box-shadow:0 0 18px #ff58e623}.city-glowline{position:absolute;left:7%;right:7%;top:272px;height:1px;background:linear-gradient(90deg,transparent,#58f6ff9a,#ff58e69a,#58f6ff9a,transparent);box-shadow:0 0 16px #58f6ff77,0 0 24px #ff58e64a;opacity:.82}
.venue-chip,.venue-status{position:absolute;bottom:7px;max-width:42%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;text-transform:uppercase;font-weight:950;letter-spacing:.13em;pointer-events:none}.venue-chip{left:18px;color:#7df8ff;font-size:8px;text-shadow:0 0 10px #58f6ff}.venue-status{right:15px;color:#ff9ded;font-size:7px;text-align:right;text-shadow:0 0 10px #ff58e6}.venue-theme-off .venue-chip,.venue-theme-off .venue-status{display:none}.venue-theme-on .brand:after{display:none}.venue-theme-on .city-sign{letter-spacing:.13em}.venue-theme-on .dealer-station{border-color:#64f7ff55;box-shadow:0 12px 30px #0009,0 0 24px #58f6ff1c,inset 0 1px #fff1}.venue-theme-on .dealer-copy strong{color:#7ff7ff;text-shadow:0 0 10px #58f6ff}.compact .venue-chip,.compact .venue-status{display:none}
.card.holo-card .card-corner:after{content:'';width:16px;height:1px;margin-top:3px;background:linear-gradient(90deg,currentColor,transparent);box-shadow:0 0 7px currentColor}.card.holo-card .card-sheen{background:linear-gradient(110deg,transparent 35%,#58f6ff30 43%,#fff 49%,#ff58e63b 55%,transparent 64%)}.cards:before{content:'NEON BOARD ARRAY';position:absolute;left:50%;top:-2px;transform:translateX(-50%);color:#65f7ff80;font-size:7px;font-weight:950;letter-spacing:.22em;text-shadow:0 0 8px #65f7ff}.cards{position:relative}.reduced .city-rain{animation:none}.compact .city-skyline{top:40px;height:130px;opacity:.35}.compact .city-sign,.compact .city-glowline{display:none}
@keyframes cityRain{0%{transform:translate3d(-28px,-34px,0)}100%{transform:translate3d(38px,44px,0)}}
/* Cyberpunk director mode unification and legibility pass. */
.story-copy,.stage-help,.analysis-note,.dealer-copy small,.broadcast-context span,.desk-subtitle,.director-copy span,.recap-detail,.winner-detail,.bumper-subtitle{color:#d7eef4;text-shadow:0 2px 5px #000}.desk-row,.desk-stat,.recap-rank,.race-runner,.winner-engagement,.bumper-engagement{background:#030817e0;border-color:#64f7ff2e}.lounge-chip{border-color:color-mix(in srgb,var(--lounge,#ff58e6) 62%,#ffffff 8%);box-shadow:0 0 18px color-mix(in srgb,var(--lounge,#ff58e6) 42%,transparent),0 0 12px #58f6ff17}.lounge-chip:before{color:var(--lounge,#65f7ff);text-shadow:0 0 10px var(--lounge,#65f7ff)}.lounge-meter i{background:linear-gradient(90deg,#58f3ff,var(--lounge,#ff58e6));box-shadow:0 0 8px var(--lounge,#ff58e6)}.city-backdrop{opacity:.82}.winner-banner,.recap-card,.casino-bumper{border-color:#68f7ffc2;background:radial-gradient(circle at 50% 0,#27124ef5 0,#0b102df8 44%,#02040cfc 100%);box-shadow:0 30px 110px #000,0 0 72px #58f6ff45,0 0 96px #ff58e640,inset 0 1px #fff4}.winner-kicker,.recap-kicker,.bumper-kind{color:#7ff7ff;text-shadow:0 0 12px #58f6ff}.winner-player,.recap-title,.bumper-title{color:#fff7ff;text-shadow:0 0 18px #ff58e682,0 0 28px #58f6ff42}.winner-hand,.winner-amount,.director-mode{background:linear-gradient(90deg,#6df7ff,#ff58e6);color:#050914;text-shadow:none;border-color:#ffffff66}.equity-race.show{filter:drop-shadow(0 0 18px #58f6ff33)}.race-track i{background:linear-gradient(90deg,var(--runner),#ff58e6,#6df7ff)}body[data-director-mode="table"] .city-sign.left{box-shadow:0 0 22px #58f6ff32}body[data-director-mode="decision"] .city-backdrop{opacity:.66}body[data-director-mode="decision"] .director-lower-third{border-color:#74f7ff9a;background:linear-gradient(100deg,#051226f3,#15134bf2 54%,#061a24f4);box-shadow:0 16px 40px #000c,0 0 28px #58f6ff2d}body[data-director-mode="decision"] .player.spotlight{box-shadow:0 0 0 2px #74f7ff,0 0 44px #58f6ff61,0 18px 42px #000e}body[data-director-mode="big_pot"] .board{box-shadow:0 30px 110px #000,0 0 92px #f6d95a35,0 0 72px #ff58e62f,inset 0 0 150px #120021d8}body[data-director-mode="big_pot"] .city-glowline{background:linear-gradient(90deg,transparent,#ffe66b,#ff58e6,#6df7ff,transparent)}body[data-director-mode="all_in"] .board{box-shadow:0 30px 110px #000,0 0 108px #ff286a44,0 0 80px #58f6ff28,inset 0 0 150px #250019dc}body[data-director-mode="all_in"] .city-backdrop:before{background:radial-gradient(circle at 20% 24%,#ff286a4a 0 7%,transparent 24%),radial-gradient(circle at 82% 31%,#55f6ff38 0 8%,transparent 23%),linear-gradient(180deg,#09072100 0 42%,#02040ee8 100%)}body[data-director-mode="showdown"] .city-backdrop,body[data-director-mode="recap"] .city-backdrop{opacity:.58}body[data-director-mode="showdown"] .broadcast-rotator,body[data-director-mode="recap"] .broadcast-rotator{border-color:#ff58e660;background:#060818e8}.casino-bumper.show,.winner-banner.show,.recap-card.show{backdrop-filter:blur(14px) saturate(1.3)}.reduced .city-backdrop:before,.reduced .city-backdrop:after{opacity:.45}.reduced .winner-banner.show:before,.reduced .casino-bumper.show:before{animation:none!important}.compact .city-backdrop{opacity:.54}.compact .winner-banner,.compact .casino-bumper{box-shadow:0 18px 60px #000,0 0 36px #58f6ff2a}
/* Showrunner non-reader layer: one glance, one beat, one thing to watch. */
.showrunner-focus{display:none;margin-top:6px;padding:8px 10px;border:1px solid #64f7ff45;border-radius:10px;background:linear-gradient(100deg,#030817e8,#0b1740df 55%,#1b0b36e2);box-shadow:0 0 20px #58f6ff20,inset 0 1px #ffffff14}.showrunner-focus.show{display:block}.showrunner-kicker{display:inline-flex;margin-right:8px;padding:3px 7px;border-radius:999px;background:linear-gradient(90deg,#6df7ff,#ff58e6);color:#050914;text-shadow:none;font-size:8px;font-weight:950;letter-spacing:.12em;text-transform:uppercase}.showrunner-copy{color:#fff;font-size:16px;font-weight:950;letter-spacing:.01em;text-shadow:0 0 12px #58f6ff42,0 2px 8px #000}.non-reader-strip{display:flex;flex-wrap:wrap;gap:6px;margin-top:7px}.readless-chip{display:inline-grid;grid-template-columns:auto auto;gap:5px;align-items:center;padding:5px 8px;border:1px solid #64f7ff33;border-radius:8px;background:#020714d9;color:#e9fbff;font-size:10px;font-weight:950;text-shadow:none}.readless-chip small{color:#8dfcff;font-size:7px;letter-spacing:.12em;text-transform:uppercase}.readless-chip.gold{border-color:#ffe66b66;color:#ffe98a}.readless-chip.pink{border-color:#ff58e680;color:#ffd6fb}.readless-chip.danger{border-color:#ff4b7a88;color:#ffd2dc;box-shadow:0 0 16px #ff286a33}.voice-flash{position:absolute;z-index:10;left:50%;top:124px;transform:translateX(-50%);display:none;max-width:min(760px,72vw);padding:9px 14px;border:1px solid #64f7ff66;border-radius:999px;background:#030817ee;color:#fff;font-size:13px;font-weight:900;text-align:center;box-shadow:0 0 30px #58f6ff34,0 0 28px #ff58e62a}.voice-flash.show{display:block;animation:voiceFlash 4.2s ease both}body[data-night-city="low"] .city-backdrop{opacity:.5}body[data-night-city="medium"] .city-backdrop{opacity:.72}body[data-night-city="high"] .city-backdrop{opacity:.88}body[data-beat-type="all_in"] .showrunner-focus,body[data-beat-type="winner"] .showrunner-focus{border-color:#ff58e69a;box-shadow:0 0 26px #ff58e638,0 0 22px #58f6ff24}.compact .showrunner-copy{font-size:12px}.compact .non-reader-strip{display:none}.reduced .voice-flash.show{animation:none}
@keyframes voiceFlash{0%{opacity:0;transform:translate(-50%,-8px)}12%,82%{opacity:1;transform:translate(-50%,0)}100%{opacity:0;transform:translate(-50%,-4px)}}
@media(max-width:1100px){.table:after{opacity:.35}.board{box-shadow:0 20px 70px #000,inset 0 0 100px #040014d8}}
.lower-third{position:relative;z-index:14;display:grid;grid-template-rows:1fr auto;gap:6px;min-height:106px;padding:0;border:1px solid #63f7ff4a;border-radius:18px;background:linear-gradient(90deg,#040817f7,#071a35f4 44%,#140929f7);box-shadow:0 18px 56px #000e,0 0 32px #58f6ff24,0 0 42px #ff58e61d,inset 0 1px #ffffff16;overflow:hidden}.lower-third:before{content:'';position:absolute;inset:0;background:linear-gradient(110deg,transparent 0 38%,#6df7ff10 48%,#ff58e613 52%,transparent 64%);transform:translateX(-24%);animation:lowerThirdSweep 10s ease-in-out infinite;pointer-events:none}.lt-main{position:relative;z-index:1;display:grid;grid-template-columns:178px minmax(0,1fr) 310px;gap:12px;align-items:stretch;min-height:76px}.lt-beat{display:grid;align-content:center;gap:7px;padding:12px 14px;background:linear-gradient(135deg,#64f7ff,#ff58e6);color:#040714;text-shadow:none}.lt-beat .ticker-label{color:#040714;font-size:12px;font-weight:1000;letter-spacing:.16em}.lt-priority{display:inline-flex;width:max-content;padding:4px 7px;border-radius:999px;background:#050914d9;color:#f7fbff;font-size:8px;font-weight:950;letter-spacing:.16em;text-shadow:none}.lt-story{display:grid;align-content:center;min-width:0;padding:11px 8px}.lt-headline{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff7ff;font-size:27px;font-weight:1000;letter-spacing:.015em;text-shadow:0 0 18px #58f6ff42,0 3px 8px #000}.lt-subhead{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:3px;color:#bfeaf1;font-size:13px;font-weight:850}.lt-voice-caption{display:none;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;width:max-content;max-width:100%;margin-top:5px;padding:4px 8px;border:1px solid #ff58e640;border-radius:999px;background:#12051fd9;color:#ffe6ff;font-size:10px;font-weight:950;letter-spacing:.03em;box-shadow:0 0 14px #ff58e61f}.lt-voice-caption.show{display:block}.lt-voice-caption:before{content:'ON AIR ';color:#7df8ff;font-weight:1000;letter-spacing:.14em}.lt-module{position:relative;display:grid;grid-template-columns:auto 1fr;grid-template-rows:auto auto 1fr;gap:2px 8px;align-content:center;margin:8px 8px 8px 0;padding:10px 12px;border:1px solid #64f7ff36;border-radius:14px;background:#020817d9;box-shadow:inset 0 1px #ffffff10}.lt-module-label{grid-row:1/3;align-self:center;padding:7px 8px;border-radius:10px;background:#0f1435;color:#79f7ff;font-size:9px;font-weight:1000;letter-spacing:.15em;text-shadow:0 0 10px #58f6ff}.lt-module-title{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#eaffff;font-size:10px;font-weight:950;letter-spacing:.1em;text-transform:uppercase}.lt-module-value{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#ffe66b;font-size:22px;font-weight:1000;line-height:1.05;text-shadow:0 0 12px #ff58e633}.lt-module-detail{grid-column:1/-1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#aac9d5;font-size:10px;font-weight:850}.lt-module-rows{grid-column:1/-1;display:flex;gap:6px;min-width:0}.lt-module-row{min-width:0;flex:1;display:flex;justify-content:space-between;gap:5px;padding:4px 6px;border-radius:7px;background:#ffffff09;color:#dffcff;font-size:8px;font-weight:900}.lt-module-row b,.lt-module-row span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.lt-crawl{position:relative;z-index:1;display:grid;grid-template-columns:minmax(260px,1fr) minmax(260px,.9fr) minmax(180px,.62fr);gap:10px;align-items:center;padding:7px 12px;border-top:1px solid #64f7ff24;background:#01040dea}.lt-crawl .commentary,.lt-crawl .broadcast-context strong,.lt-crawl .broadcast-context span,.lt-crawl .history{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.lt-crawl .commentary{color:#8dfcff;font-size:12px;font-weight:950}.lt-crawl .broadcast-context{display:grid;gap:1px;min-width:0}.lt-crawl .broadcast-context strong{color:#fff1a8;font-size:9px;font-weight:950}.lt-crawl .broadcast-context span{color:#9cc4c9;font-size:9px;font-weight:800}.lt-crawl .history{color:#d7e8ec;font-size:9px;font-weight:850}.lt-crawl .history:before{content:'RECENT ';color:#ff58e6;font-weight:1000;letter-spacing:.12em}body.lower-third-on .storybar{display:none}body.lower-third-on .director-lower-third{display:none!important}body.lower-third-on .broadcast-rotator{display:none!important}body.lower-third-on.desk-on .broadcast-rotator{display:block!important;opacity:.58;transform:translateX(10px) scale(.92);pointer-events:none}.lower-third.hidden{display:none}.compact .lower-third{min-height:82px;border-radius:13px}.compact .lt-main{grid-template-columns:116px minmax(0,1fr) 190px;min-height:58px;gap:7px}.compact .lt-headline{font-size:18px}.compact .lt-subhead,.compact .lt-module-detail,.compact .lt-crawl .broadcast-context{display:none}.compact .lt-voice-caption{font-size:8px;max-width:92%}.compact .lt-module-value{font-size:15px}.compact .lt-crawl{grid-template-columns:1fr auto;padding:5px 8px}.compact .lt-crawl .history{font-size:8px}.reduced .lower-third:before{animation:none!important;opacity:.35}@keyframes lowerThirdSweep{0%,100%{transform:translateX(-34%)}50%{transform:translateX(34%)}}
.history.haunt-ticker{display:flex;justify-content:flex-end;align-items:center;gap:6px;min-width:0;max-width:100%;overflow:hidden;text-align:left}.history.haunt-ticker:before{flex:0 0 auto}.haunt-event{min-width:0;max-width:33%;flex:0 1 auto;display:inline-flex;align-items:center;gap:5px;padding:3px 7px;border:1px solid #64f7ff2e;border-radius:999px;background:#020817d9;color:#dffcff;box-shadow:inset 0 1px #ffffff10;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.haunt-event b{flex:0 0 auto;color:#8dfcff;font-size:8px;font-weight:1000;letter-spacing:.12em}.haunt-event span{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.haunt-event.all_in{border-color:#ff4b7a88;box-shadow:0 0 14px #ff286a2d,inset 0 1px #ffffff14}.haunt-event.all_in b{color:#ff8fb0}.haunt-event.major{border-color:#ffe66b70}.haunt-event.major b{color:#ffe66b}.haunt-event.showdown{border-color:#ff58e690;box-shadow:0 0 14px #ff58e62c}.haunt-event.showdown b{color:#ff9df0}.haunt-event.flavor{border-color:#64f7ff22;color:#a9c4d1;opacity:.82}.haunt-event.flavor b{color:#76f7ff}.compact .history.haunt-ticker{gap:4px}.compact .haunt-event{max-width:46%;padding:2px 6px}.compact .haunt-event:nth-child(n+4){display:none}
/* Production TV broadcast hierarchy: lower third is default-on and owns the live story. */
body.lower-third-on .board{grid-template-rows:auto minmax(0,1fr) auto;gap:10px}
body.lower-third-on .storybar,body.lower-third-on .audience-ribbon{display:none!important}
body.lower-third-on .broadcast-rotator{display:none!important}
body.lower-third-on.desk-on .broadcast-rotator{display:block!important;opacity:.64;transform:translateX(10px) scale(.92);pointer-events:none}
body.lower-third-on .ticker.lower-third{box-sizing:border-box;justify-self:stretch;align-self:end;width:calc(100% - 44px);max-width:none;margin:0 22px 10px!important;display:grid!important;grid-template-columns:none!important;grid-template-rows:minmax(96px,1fr) 32px!important;gap:0;min-height:136px;padding:0!important;border-width:2px;border-color:#6df7ff72;border-radius:22px;background:linear-gradient(90deg,#02040ff9 0,#081b3af7 38%,#1b0b35f8 72%,#05040df9 100%);box-shadow:0 22px 70px #000f,0 0 46px #58f6ff32,0 0 58px #ff58e628,inset 0 1px #ffffff1d;overflow:hidden}
body.lower-third-on .ticker.lower-third:after{content:'';position:absolute;left:0;right:0;top:0;height:3px;background:linear-gradient(90deg,#6df7ff,#ff58e6,#ffe66b,#6df7ff);box-shadow:0 0 24px #58f6ff88}
body.lower-third-on .lt-main{grid-template-columns:224px minmax(0,1fr) 392px;gap:16px;min-height:96px}
body.lower-third-on .lt-beat{padding:17px 20px;background:linear-gradient(135deg,#6df7ff 0,#ff58e6 56%,#ffe66b 100%);clip-path:polygon(0 0,calc(100% - 18px) 0,100% 50%,calc(100% - 18px) 100%,0 100%)}
body.lower-third-on .lt-beat .ticker-label{font-size:17px;line-height:1.05;letter-spacing:.14em}
body.lower-third-on .lt-priority{font-size:10px;padding:5px 9px;background:#030713f0;color:#fff}
body.lower-third-on .lt-story{padding:15px 4px 14px 0}
body.lower-third-on .lt-headline{font-size:36px;line-height:1.04;letter-spacing:.005em}
body.lower-third-on .lt-subhead{margin-top:6px;color:#d3fbff;font-size:16px;line-height:1.15}
body.lower-third-on .lt-module{margin:11px 12px 11px 0;padding:13px 15px;border-radius:18px;border-color:#64f7ff52;background:linear-gradient(160deg,#020713f0,#071438ee 54%,#120620f0);box-shadow:inset 0 1px #ffffff18,0 0 24px #58f6ff1c}
body.lower-third-on .lt-module.fresh{animation:ltModuleWipe .42s cubic-bezier(.16,.82,.22,1) both}
body.lower-third-on .lt-module-label{font-size:10px}
body.lower-third-on .lt-module-title{font-size:12px}
body.lower-third-on .lt-module-value{font-size:30px;line-height:1.05}
body.lower-third-on .lt-module-detail{font-size:12px}
body.lower-third-on .lt-module-row{font-size:10px;padding:5px 7px}
body.lower-third-on .lt-crawl{grid-template-columns:minmax(360px,1fr) minmax(360px,.95fr) minmax(320px,.82fr);padding:7px 14px;background:linear-gradient(90deg,#01040df6,#061124f0);border-top-color:#64f7ff35}
body.lower-third-on .lt-crawl .commentary{font-size:13px}
body.lower-third-on .lt-crawl .broadcast-context strong,body.lower-third-on .lt-crawl .broadcast-context span,body.lower-third-on .lt-crawl .history{font-size:10px}
body.hud-minimal .table{min-height:604px;padding:0 3%}
body.hud-minimal .center{top:46%;width:min(700px,52vw)}
body.hud-minimal .center .cards{min-height:118px;margin:10px auto 9px}
body.hud-minimal .center .cards .card{width:74px;height:104px;border-radius:10px}
body.hud-minimal .center .cards .card-corner b{font-size:20px}
body.hud-minimal .center .cards .card-corner i{font-size:14px}
body.hud-minimal .center .cards .card-pip{font-size:40px}
body.hud-minimal .stage{font-size:13px;letter-spacing:.22em}
body.hud-minimal .stage-help{max-width:560px;margin:5px auto 0;font-size:11px}
body.hud-minimal .pot-chip.total{font-size:13px;padding:8px 13px;box-shadow:0 0 22px #ffe66b50,0 8px 22px #0009}
body.hud-minimal .analysis-note{font-size:10px}
body.hud-minimal .player{width:248px;min-height:146px;padding:9px 10px 8px;opacity:.82}
body.hud-minimal .player.next,body.hud-minimal .player.spotlight,body.hud-minimal .player.winner{width:296px;min-height:196px;opacity:1}
body.hud-minimal .player.next,body.hud-minimal .player.spotlight{transform:translateY(-10px) scale(1.04);box-shadow:0 0 0 2px #6df7ff,0 0 42px color-mix(in srgb,var(--player) 45%,#58f6ff),0 18px 46px #000d}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .model-source,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .arc-strip,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .statrow,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .equity-meter,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .chance,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .persona-tag,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .lounge-chip,
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .persona-card{display:none!important}
.persona-card{display:grid;gap:4px;margin:6px 0 4px;padding:6px 7px;border:1px solid color-mix(in srgb,var(--player,#64f7ff) 48%,#ffffff 10%);border-radius:10px;background:linear-gradient(135deg,#040817e8,#0c1636d9 55%,#13051fe8);box-shadow:inset 0 1px #ffffff12,0 0 18px color-mix(in srgb,var(--player,#64f7ff) 25%,transparent);text-shadow:none}.persona-top{display:flex;align-items:center;justify-content:space-between;gap:6px;min-width:0}.persona-nick{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#fff7ff;font-size:10px;font-weight:1000;letter-spacing:.06em;text-transform:uppercase}.persona-archetype{flex:0 1 auto;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;padding:2px 5px;border-radius:999px;background:color-mix(in srgb,var(--player,#64f7ff) 24%,#06101f 76%);color:#9ffcff;font-size:7px;font-weight:950;letter-spacing:.08em;text-transform:uppercase}.persona-rep,.persona-moment{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.persona-rep{color:#cbe8ef;font-size:8px;font-weight:850}.persona-moment{display:flex;align-items:center;gap:5px;color:#ffe66b;font-size:8px;font-weight:950}.persona-moment:before{content:'LINE';padding:2px 4px;border-radius:4px;background:#ff58e626;color:#ff9ded;font-size:6px;font-weight:1000;letter-spacing:.12em}.persona-meta{display:flex;gap:5px;min-width:0}.persona-meta span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:#91b6c2;font-size:7px;font-weight:900;text-transform:uppercase}.persona-meta span:first-child{color:#7ff7ff}.compact .persona-card{display:none}.seats-many .persona-card{display:none}body.hud-minimal .player.next .persona-card,body.hud-minimal .player.spotlight .persona-card,body.hud-minimal .player.winner .persona-card,body.hud-minimal .player.all_in .persona-card{display:grid}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .player-head{align-items:center}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .avatar{width:26px;height:26px;flex-basis:26px}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .name{font-size:15px}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .hole{min-height:48px;margin-top:5px}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .hole .card{width:34px;height:48px}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .handline{justify-content:center}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .hand-name{max-width:190px;text-align:center}
body.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .action{font-size:11px;min-height:27px}
body.hud-minimal .player.dimmed:not(.next):not(.spotlight):not(.winner){opacity:.42;filter:saturate(.42) brightness(.66)}
body.hud-minimal[data-seats="4"] .player:nth-child(1){left:4.2%;bottom:7.5%}
body.hud-minimal[data-seats="4"] .player:nth-child(2){right:4.2%;bottom:7.5%}
body.hud-minimal[data-seats="4"] .player:nth-child(3){left:6%;top:12%}
body.hud-minimal[data-seats="4"] .player:nth-child(4){right:6%;top:12%}
body[data-lower-third-mode="decision"] .player.next,body[data-lower-third-mode="decision"] .player.spotlight{border-color:#6df7ff}
body[data-lower-third-mode="all_in"] .ticker.lower-third{border-color:#ff4b7a;background:linear-gradient(90deg,#08020bf9,#22071ef8 45%,#081b3af8)}
body[data-lower-third-mode="all_in"] .center,body[data-lower-third-mode="all_in"] .pot-chip.total{animation:chipPulse .9s ease-in-out infinite}
body[data-lower-third-mode="showdown"] .center .cards,body[data-lower-third-mode="winner"] .center .cards{filter:drop-shadow(0 0 18px #58f6ff55)}
body[data-lower-third-mode="winner"] .ticker.lower-third{border-color:#ffe66b;background:linear-gradient(90deg,#130c02f9,#2a1b08f7 42%,#170421f8)}
body[data-lower-third-mode="casino_room"] .ticker.lower-third{border-color:#ff58e6;background:linear-gradient(90deg,#040817f9,#10114bf7 45%,#2a0732f8)}
body[data-lower-third-mode="casino_room"] .table{opacity:.32;filter:blur(1px) saturate(.7)}
.card.holo-card{background:linear-gradient(145deg,#08101c 0,#02040a 58%,#0a1324 100%)!important;border:1px solid #67f7ff9c!important;color:#7ef8ff!important;box-shadow:0 10px 20px #000d,0 0 0 1px #ffffff0e inset,0 0 16px #58f6ff26!important;text-shadow:0 0 7px currentColor!important}
.card.holo-card.red{color:#ff4fb8!important;border-color:#ff58e69c!important;box-shadow:0 10px 20px #000d,0 0 0 1px #ffffff0e inset,0 0 16px #ff58e62a!important}
.card.holo-card:before{inset:5px;border:1px solid currentColor;opacity:.42;background:linear-gradient(135deg,transparent 0 44%,currentColor 45% 46%,transparent 47%);border-radius:7px}
.card.holo-card .card-corner b{color:#f6feff;font-weight:1000;text-shadow:0 0 8px currentColor,0 2px 5px #000}
.card.holo-card .card-corner i,.card.holo-card .card-pip{color:currentColor;text-shadow:0 0 10px currentColor,0 2px 8px #000}
.card.holo-card .card-pip{opacity:.82;font-size:41px}
.card.holo-card .card-sheen{opacity:.22;background:linear-gradient(110deg,transparent 43%,#6df7ff66 49%,transparent 57%)}
.card.holo-card.red .card-sheen{background:linear-gradient(110deg,transparent 43%,#ff58e666 49%,transparent 57%)}
.winner-card-row .card.holo-card,.casino-card-row .card.holo-card{box-shadow:0 10px 22px #000e,0 0 18px currentColor!important}
.compact.lower-third-on .ticker.lower-third{width:calc(100% - 24px);margin:0 12px 8px!important;min-height:98px;grid-template-rows:minmax(70px,1fr) 24px!important;border-radius:16px}
.compact.lower-third-on .lt-main{grid-template-columns:126px minmax(0,1fr) 206px;gap:8px}
.compact.lower-third-on .lt-headline{font-size:20px}
.compact.lower-third-on .lt-subhead{font-size:11px}
.compact.hud-minimal .table{min-height:360px}
.compact.hud-minimal .center .cards .card{width:50px;height:70px}
body.reduced .lt-module.fresh,body.reduced[data-lower-third-mode="all_in"] .center,body.reduced[data-lower-third-mode="all_in"] .pot-chip.total{animation:none!important}
@keyframes ltModuleWipe{0%{opacity:.62;transform:translateX(16px);clip-path:inset(0 0 0 28%)}100%{opacity:1;transform:none;clip-path:inset(0)}}
/* Broadcast stability pass: keep cards/pot locked for viewer comfort. */
body.lower-third-on:not(.compact) .center{transform:translate(-50%,-50%)!important;animation:none!important;will-change:auto}
body.lower-third-on .center .cards,body.lower-third-on .board.fx-community .cards{animation:none!important;transform:none!important}
body.lower-third-on .center .card.fresh{animation:cardSettleStable .5s cubic-bezier(.16,.82,.22,1) both!important;animation-delay:calc(var(--deal-index,0) * 70ms)!important}
body.lower-third-on .center .card.fresh .card-sheen{animation:softCardSheen .62s .12s ease both!important}
body.lower-third-on .board.fx-action .pot-chip,body.lower-third-on[data-lower-third-mode="all_in"] .pot-chip.total{animation:potGlowOnly .72s ease-out both!important;transform:none!important}
body.lower-third-on .board.fx-action .potline:after,body.lower-third-on .board.fx-winner .potline:after{display:none!important}
body.lower-third-on .center:after{content:'';position:absolute;z-index:-1;left:50%;top:52%;width:min(620px,92%);height:168px;transform:translate(-50%,-50%);border:1px solid #64f7ff2c;border-radius:999px;background:radial-gradient(ellipse,#58f6ff14 0,#ff58e60a 45%,transparent 72%);opacity:.18;pointer-events:none}
body.lower-third-on .board.fx-community .center:after{animation:boardRevealHalo .78s ease-out both}
body.lower-third-on[data-lower-third-mode="all_in"] .center:after{opacity:.32;border-color:#ff4b7a44;background:radial-gradient(ellipse,#ff4b7a22 0,#58f6ff12 48%,transparent 74%)}
@keyframes cardSettleStable{0%{opacity:0;transform:translateY(-10px) scale(.985);filter:brightness(1.35) saturate(1.25)}100%{opacity:1;transform:none;filter:none}}
@keyframes softCardSheen{0%{opacity:0;transform:translateX(-42%)}45%{opacity:.3}100%{opacity:0;transform:translateX(42%)}}
@keyframes potGlowOnly{0%{box-shadow:0 0 0 #ffe66b00,0 7px 18px #000b}45%{box-shadow:0 0 28px #ffe66b66,0 7px 18px #000b}100%{box-shadow:0 0 16px #58f6ff2e,0 7px 18px #000b}}
@keyframes boardRevealHalo{0%{opacity:0;filter:blur(8px)}35%{opacity:.5;filter:blur(1px)}100%{opacity:.18;filter:none}}
body[data-director-mode="big_pot"] .pot-chip.total,body[data-director-mode="all_in"] .pot-chip.total,body[data-lower-third-mode="all_in"] .pot-chip.total{animation:potGlowOnly 1.18s ease-in-out infinite!important;transform:none!important}
body:not(.compact)[data-director-mode="all_in"] .center,body:not(.compact)[data-lower-third-mode="all_in"] .center{animation:none!important;transform:translate(-50%,-50%)!important}
body.lower-third-on .card.holo-card{background:linear-gradient(145deg,#050914 0,#0b1426 54%,#02040a 100%)!important;border-color:#70f7ffcc!important;color:#7ef8ff!important;box-shadow:0 10px 20px #000e,0 0 0 1px #7ef8ff24 inset,0 0 9px #58f6ff1f!important;text-shadow:none!important}
body.lower-third-on .card.holo-card.red{color:#ff5bd6!important;border-color:#ff64e6cc!important;box-shadow:0 10px 20px #000e,0 0 0 1px #ff64e624 inset,0 0 9px #ff58e621!important}
body.lower-third-on .card.holo-card:before{opacity:.56;background:linear-gradient(135deg,transparent 0 43%,currentColor 44% 45%,transparent 46%),linear-gradient(180deg,#ffffff08,#0000)}
body.lower-third-on .card.holo-card .card-corner b{font-size:22px;color:#f8feff;text-shadow:0 1px 4px #000!important}
body.lower-third-on .card.holo-card .card-corner i{font-size:15px;text-shadow:0 1px 4px #000!important}
body.lower-third-on .card.holo-card .card-pip{opacity:.9;filter:none;text-shadow:0 1px 7px #000!important}
body.lower-third-on.hud-minimal .center .cards .card{width:82px;height:114px;border-radius:12px}
body.lower-third-on.hud-minimal .center .cards .card-corner b{font-size:23px}
body.lower-third-on.hud-minimal .center .cards .card-corner i{font-size:16px}
body.lower-third-on.hud-minimal .center .cards .card-pip{font-size:46px}
body.lower-third-on.hud-minimal .center{width:min(780px,56vw)}
body.lower-third-on.hud-minimal .center .cards{min-height:138px;gap:13px;margin:12px auto 10px}
body.lower-third-on.hud-minimal .center .cards .card{width:96px;height:134px;border-radius:13px}
body.lower-third-on.hud-minimal .center .cards .card-corner{left:9px;top:8px}
body.lower-third-on.hud-minimal .center .cards .card-corner.bottom{right:9px;bottom:8px;left:auto;top:auto}
body.lower-third-on.hud-minimal .center .cards .card-corner b{font-size:27px}
body.lower-third-on.hud-minimal .center .cards .card-corner i{font-size:18px}
body.lower-third-on.hud-minimal .center .cards .card-pip{font-size:54px}
body.lower-third-on.hud-minimal .player .hole{min-height:64px;gap:7px}
body.lower-third-on.hud-minimal .player .hole .card{width:44px;height:62px;border-radius:7px}
body.lower-third-on.hud-minimal .player .hole .card-corner b{font-size:15px}
body.lower-third-on.hud-minimal .player .hole .card-corner i{font-size:11px}
body.lower-third-on.hud-minimal .player .hole .card-pip{font-size:28px}
body.lower-third-on.hud-minimal .player.next .hole,body.lower-third-on.hud-minimal .player.spotlight .hole,body.lower-third-on.hud-minimal .player.winner .hole,body.lower-third-on.hud-minimal .player.all_in .hole{min-height:78px}
body.lower-third-on.hud-minimal .player.next .hole .card,body.lower-third-on.hud-minimal .player.spotlight .hole .card,body.lower-third-on.hud-minimal .player.winner .hole .card,body.lower-third-on.hud-minimal .player.all_in .hole .card{width:54px;height:76px;border-radius:8px}
body.lower-third-on.hud-minimal .player.next .hole .card-corner b,body.lower-third-on.hud-minimal .player.spotlight .hole .card-corner b,body.lower-third-on.hud-minimal .player.winner .hole .card-corner b,body.lower-third-on.hud-minimal .player.all_in .hole .card-corner b{font-size:17px}
body.lower-third-on.hud-minimal .player.next .hole .card-corner i,body.lower-third-on.hud-minimal .player.spotlight .hole .card-corner i,body.lower-third-on.hud-minimal .player.winner .hole .card-corner i,body.lower-third-on.hud-minimal .player.all_in .hole .card-corner i{font-size:12px}
body.lower-third-on.hud-minimal .player.next .hole .card-pip,body.lower-third-on.hud-minimal .player.spotlight .hole .card-pip,body.lower-third-on.hud-minimal .player.winner .hole .card-pip,body.lower-third-on.hud-minimal .player.all_in .hole .card-pip{font-size:34px}
body.lower-third-on.hud-minimal .winner-card-row .card{width:64px;height:90px;border-radius:9px}
body.lower-third-on.hud-minimal .winner-card-row .card-pip{font-size:36px}
body.lower-third-on.hud-minimal .casino-card-row .card{width:68px;height:96px;border-radius:10px}
body.lower-third-on.hud-minimal .casino-card-row .card-pip{font-size:38px}
body.compact.lower-third-on.hud-minimal .center{width:auto}
body.compact.lower-third-on.hud-minimal .center .cards{min-height:72px;gap:8px;margin:8px}
body.compact.lower-third-on.hud-minimal .center .cards .card{width:50px;height:70px;border-radius:8px}
body.compact.lower-third-on.hud-minimal .center .cards .card-corner b{font-size:18px}
body.compact.lower-third-on.hud-minimal .center .cards .card-corner i{font-size:12px}
body.compact.lower-third-on.hud-minimal .center .cards .card-pip{font-size:29px}
body.compact.lower-third-on.hud-minimal .player .hole .card,body.compact.lower-third-on.hud-minimal .player.next .hole .card,body.compact.lower-third-on.hud-minimal .player.spotlight .hole .card,body.compact.lower-third-on.hud-minimal .player.winner .hole .card,body.compact.lower-third-on.hud-minimal .player.all_in .hole .card{width:32px;height:44px;border-radius:5px}
body.compact.lower-third-on.hud-minimal .casino-card-row .card{width:48px;height:67px}
body.lower-third-on .winner-banner.show{transition:opacity .18s ease,transform .24s ease,visibility .18s;transform:translate(-50%,-50%) scale(1)}
body.lower-third-on .winner-banner:not(.show){transform:translate(-50%,-43%) scale(.96)}
/* OBS readability pass: designed for Twitch compression and 50% preview scale. */
body.lower-third-on.hud-minimal .table{min-height:620px}
body.lower-third-on.hud-minimal .center{top:45%;width:min(840px,60vw)}
body.lower-third-on.hud-minimal .stage{padding:6px 14px;font-size:15px;letter-spacing:.2em;border-color:#7ef8ff70;background:#030917eb;box-shadow:0 0 18px #58f6ff20}
body.lower-third-on.hud-minimal .stage-help{max-width:650px;margin:7px auto 0;color:#d5f9ff;font-size:13px;font-weight:850;text-shadow:0 2px 7px #000}
body.lower-third-on.hud-minimal .center .cards{min-height:160px;gap:15px;margin:14px auto 12px}
body.lower-third-on.hud-minimal .center .cards .card{width:116px;height:162px;border-radius:16px}
body.lower-third-on.hud-minimal .center .cards .card-corner{left:10px;top:9px}
body.lower-third-on.hud-minimal .center .cards .card-corner.bottom{right:10px;bottom:9px;left:auto;top:auto}
body.lower-third-on.hud-minimal .center .cards .card-corner b{font-size:33px;line-height:.95}
body.lower-third-on.hud-minimal .center .cards .card-corner i{font-size:21px}
body.lower-third-on.hud-minimal .center .cards .card-pip{font-size:64px}
body.lower-third-on.hud-minimal .potline{min-height:42px}
body.lower-third-on.hud-minimal .pot-chip.total{padding:9px 16px;font-size:16px;border-width:2px;box-shadow:0 0 24px #ffe66b3b,0 8px 24px #000a}
body.lower-third-on.hud-minimal .analysis-note{max-width:660px;margin:5px auto 0;color:#c1dce4;font-size:11px;font-weight:800}
body.lower-third-on.hud-minimal .card.holo-card{background:linear-gradient(145deg,#02050d 0,#071325 54%,#01030a 100%)!important;border-width:2px!important;box-shadow:0 12px 22px #000f,0 0 0 1px #ffffff13 inset,0 0 5px color-mix(in srgb,currentColor 16%,transparent)!important}
body.lower-third-on.hud-minimal .card.holo-card:before{inset:6px;opacity:.42;background:linear-gradient(135deg,transparent 0 42%,currentColor 43% 44%,transparent 45%),linear-gradient(180deg,#ffffff06,#0000)}
body.lower-third-on.hud-minimal .card.holo-card:after{opacity:.18}
body.lower-third-on.hud-minimal .card.holo-card .card-corner b{color:#f8fdff;text-shadow:0 2px 4px #000!important}
body.lower-third-on.hud-minimal .card.holo-card .card-corner i,body.lower-third-on.hud-minimal .card.holo-card .card-pip{text-shadow:0 2px 5px #000!important}
body.lower-third-on.hud-minimal .player{width:252px;min-height:138px}
body.lower-third-on.hud-minimal .player.next,body.lower-third-on.hud-minimal .player.spotlight,body.lower-third-on.hud-minimal .player.winner,body.lower-third-on.hud-minimal .player.all_in{width:310px;min-height:204px}
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .model,
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .seat-label,
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .stackrow span,
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .persona-card,
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .persona-meta,
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .moment-line{display:none!important}
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .stackrow{justify-content:center;font-size:12px}
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .stackrow strong{font-size:13px}
body.lower-third-on.hud-minimal .player:not(.next):not(.spotlight):not(.winner):not(.all_in) .action{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
body.lower-third-on.hud-minimal .player.dimmed:not(.next):not(.spotlight):not(.winner){opacity:.34;filter:saturate(.35) brightness(.58)}
body.lower-third-on.hud-minimal .lt-headline{font-size:38px;text-shadow:0 2px 9px #000,0 0 16px #58f6ff30}
body.lower-third-on.hud-minimal .lt-subhead{font-size:17px}
body.lower-third-on.hud-minimal .lt-module-value{font-size:32px}
body.lower-third-on.hud-minimal .lt-crawl .commentary{font-size:14px}
body.compact.lower-third-on.hud-minimal .table{min-height:372px}
body.compact.lower-third-on.hud-minimal .center .cards{min-height:80px;gap:8px}
body.compact.lower-third-on.hud-minimal .center .cards .card{width:58px;height:81px}
body.compact.lower-third-on.hud-minimal .center .cards .card-pip{font-size:34px}
.stream-scene{position:absolute;z-index:17;left:50%;top:43%;width:min(720px,70%);transform:translate(-50%,-46%) scale(.96);display:grid;gap:10px;padding:22px 26px;border:1px solid #64f7ff75;border-radius:24px;background:radial-gradient(circle at 50% 0,#10284ff0 0,#081229f4 46%,#02040cf8 100%);box-shadow:0 30px 110px #000f,0 0 60px #58f6ff35,0 0 70px #ff58e626,inset 0 1px #ffffff18;opacity:0;visibility:hidden;pointer-events:none;text-align:center;overflow:hidden;transition:opacity .28s ease,transform .36s cubic-bezier(.16,.82,.2,1),visibility .28s}.stream-scene.show{opacity:1;visibility:visible;transform:translate(-50%,-50%) scale(1)}.stream-scene:before{content:'';position:absolute;inset:-40% -20%;background:linear-gradient(115deg,transparent 38%,#6df7ff22 47%,#ff58e622 52%,transparent 62%);transform:translateX(-32%);animation:sceneSweep 6.5s ease-in-out infinite}.scene-safe,.scene-kicker,.scene-title,.scene-subtitle,.scene-detail-row{position:relative;z-index:1}.scene-safe{justify-self:center;padding:4px 9px;border:1px solid #ffffff24;border-radius:999px;background:#0008;color:#d9fbff;font-size:8px;font-weight:950;letter-spacing:.14em}.scene-kicker{color:#7ff7ff;text-shadow:0 0 12px #58f6ff;font-size:10px;font-weight:1000;letter-spacing:.22em;text-transform:uppercase}.scene-title{color:#fff7ff;text-shadow:0 0 22px #ff58e682,0 0 26px #58f6ff42;font-size:34px;font-weight:1000;letter-spacing:.04em;text-transform:uppercase}.scene-subtitle{max-width:620px;margin:0 auto;color:#d7eef4;font-size:14px;font-weight:850;line-height:1.35}.scene-detail-row{display:flex;justify-content:center;gap:8px;flex-wrap:wrap}.scene-detail-row span{padding:6px 9px;border:1px solid #64f7ff38;border-radius:999px;background:#020817d9;color:#ffe66b;font-size:9px;font-weight:950;letter-spacing:.08em;text-transform:uppercase}.stream-scene[data-scene="standby"]{border-color:#64f7ffc2}.stream-scene[data-scene="break"]{border-color:#ff58e6a0}.stream-scene[data-scene="table_reset"]{border-color:#ffe66ba0}.stream-scene[data-scene="table_reset"] .scene-kicker{color:#ffe66b;text-shadow:0 0 12px #ffe66b}.compact .stream-scene{width:min(520px,82%);padding:16px 18px;border-radius:18px}.compact .scene-title{font-size:22px}.compact .scene-subtitle{font-size:11px}.reduced .stream-scene,.reduced .stream-scene:before{animation:none!important;transition:none!important}@keyframes sceneSweep{0%,100%{transform:translateX(-38%)}50%{transform:translateX(38%)}}
/* Give the 1080p broadcast a physical table silhouette. */
body:not(.compact) .felt-ring{
 border:1px solid #77868782;
 background:radial-gradient(ellipse at 20% 18%,#8f4c8426,transparent 44%),radial-gradient(ellipse at 83% 17%,#38a6ad2b,transparent 46%),
 repeating-linear-gradient(42deg,#ebfff405 0 1px,transparent 1px 4px),radial-gradient(ellipse at 50% 43%,#25453d,#122920 72%,#071512);
 box-shadow:0 20px 48px #000b,inset 0 0 0 5px #14181c,inset 0 0 0 7px #434748,inset 0 0 0 13px #161b1c,inset 0 0 100px #020b08db,0 0 24px #52d5df21;
}
body:not(.compact) .felt-ring:after{border:1px solid #ccd8ac34}
body.lower-third-on.hud-minimal .player.dimmed:not(.folded):not(.eliminated):not(.next):not(.spotlight):not(.winner){
 opacity:.83;filter:saturate(.78) brightness(.86)
}
body:not(.compact).lower-third-on.hud-minimal[data-seats="4"] .player .persona-card,
body:not(.compact).lower-third-on.hud-minimal[data-seats="4"] .player .lounge-chip{
 display:none!important
}
</style></head>
<body data-connected="false" data-music="__MUSIC__" data-director="__DIRECTOR__" data-director-mode="table" data-lower-third-mode="table" data-stream-scene="live_hand" data-intensity="0" class="__REDUCED__ __AUDIO__">
<main class="board layout-__LAYOUT__">
 <div class="city-backdrop" aria-hidden="true"><div class="city-rain"></div><div class="city-skyline"><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div><div class="city-glowline"></div><div class="city-sign left" id="citySignLeft">24/7 AI DEN</div><div class="city-sign right" id="citySignRight">Local Models Online</div><div class="city-sign lower" id="citySignLower">Simulation District</div></div>
 <header class="header"><div class="brand"><div class="logo">AI POKER</div><div class="live" id="connection">RECONNECTING</div><div class="simulation-tag __DISCLAIMER_CLASS__">SIMULATION ONLY · FICTIONAL CHIPS · NO REAL MONEY</div><div class="health-pill normal" id="healthPill"><i class="health-dot"></i><span class="health-copy"><strong id="healthLabel">TABLE HEALTHY</strong><small id="healthDetail">Broadcast systems ready</small></span></div><div class="venue-chip" id="venueChip">RAINLINE ROOM // SIMULATION DISTRICT</div><div class="venue-status" id="venueStatus">UNDERGROUND AI CASINO</div></div>
  <div class="metric"><small>HAND</small><strong id="hand">0</strong><span class="metric-sub">CURRENT DEAL</span></div>
  <div class="metric emphasis" id="potMetric"><small>TOTAL POT</small><strong id="pot">0</strong><span class="metric-sub">CHIPS TO WIN</span></div>
  <div class="metric"><small>BLINDS</small><strong id="blinds">0 / 0</strong><span class="metric-sub">FORCED OPENERS</span></div>
  <div class="metric optional"><small id="modeLabel">FORMAT</small><strong id="mode">-</strong><span class="metric-sub" id="level">-</span></div></header>
 <section class="storybar" aria-live="polite"><div class="moment-badge" id="momentBadge">LIVE HAND</div>
  <div class="story"><div class="story-title" id="storyTitle">The table is getting ready</div><div class="story-copy" id="storyCopy">Watch here for the key decision in plain English.</div><div class="showrunner-focus" id="showrunnerFocus"><span class="showrunner-kicker" id="showrunnerKicker">WATCH</span><span class="showrunner-copy" id="showrunnerCopy">The next key beat will appear here.</span><div class="non-reader-strip" id="nonReaderStrip"></div></div></div>
  <div class="street-progress" id="streetProgress"><div class="step" data-step="pre-flop">PRIVATE CARDS</div><div class="step" data-step="flop">FLOP</div><div class="step" data-step="turn">TURN</div><div class="step" data-step="river">RIVER</div><div class="step" data-step="showdown">WINNER</div></div>
 </section>
 <section class="table"><div class="felt-ring"></div><div class="dealer-station"><div class="dealer-icon"></div><div class="dealer-copy"><strong id="dealerTitle">DEALER STATION</strong><small id="dealerDetail">Deck ready · burn 0</small></div><div class="dealer-tray"><i class="tray-chip"></i><i class="tray-chip"></i><i class="tray-chip"></i></div></div><div class="deck-stack"></div><div class="burn-stack" id="burnStack">BURN 0</div><div class="center"><div class="stage" id="stage">Waiting</div><div class="stage-help" id="stageHelp">Two private cards are dealt to every player.</div>
 <div class="cards" id="cards"><span class="card placeholder"></span><span class="card placeholder"></span><span class="card placeholder"></span><span class="card placeholder"></span><span class="card placeholder"></span></div>
  <div class="potline" id="pots"></div><div class="analysis-note" id="analysis">Spectator analysis warming up</div></div><div class="players" id="players"></div></section>
 <aside class="equity-race" id="equityRace" aria-hidden="true"></aside>
 <aside class="director-lower-third" id="directorLower"><div class="director-mode" id="directorMode">TABLE</div><div class="director-copy"><strong id="directorHeadline">Live table</strong><span id="directorExplainer">Director layer warming up.</span></div></aside>
 <aside class="broadcast-rotator" id="broadcastRotator" aria-live="polite"><div class="desk-head"><div class="desk-kicker" id="deskKicker">BROADCAST DESK</div><div class="desk-dots" id="deskDots"></div></div><div class="desk-title" id="deskTitle">Analysis desk warming up</div><div class="desk-subtitle" id="deskSubtitle">Rotating public table context for viewers.</div><div class="desk-grid" id="deskGrid"></div><div class="desk-list" id="deskList"></div><div class="desk-quote" id="deskQuote"></div><div class="desk-foot"><span id="deskFoot">PUBLIC INFO ONLY</span><span class="desk-voice off" id="deskVoice">NARRATION OFF</span></div></aside>
 <aside class="audience-ribbon" id="audienceRibbon" aria-live="polite"><div class="audience-kicker" id="audienceKicker">CHAT</div><div class="audience-copy"><div class="audience-prompt" id="audiencePrompt">Call out the next winner in chat.</div><div class="audience-follow" id="audienceFollow">Follow for 24/7 autonomous AI poker.</div><div class="audience-safe" id="audienceSafe">Bragging rights only · fictional chips · no wagers.</div></div></aside>
 <footer class="ticker lower-third" id="lowerThird"><div class="lt-main"><div class="lt-beat"><div class="ticker-label" id="lowerKicker">LIVE ACTION</div><div class="lt-priority" id="lowerPriority">LIVE</div></div><div class="lt-story"><div class="lt-headline" id="lowerHeadline">Table ready</div><div class="lt-subhead" id="lowerSubhead">The next key beat will appear here.</div><div class="lt-voice-caption" id="lowerVoiceCaption"></div></div><div class="lt-module" id="lowerModule"><div class="lt-module-label" id="lowerModuleLabel">POT</div><div class="lt-module-title" id="lowerModuleTitle">Total pot</div><div class="lt-module-value" id="lowerModuleValue">0</div><div class="lt-module-detail" id="lowerModuleDetail">Pot building</div><div class="lt-module-rows" id="lowerModuleRows"></div></div></div><div class="lt-crawl"><span class="commentary" id="commentary" aria-live="polite">Table ready</span><span class="broadcast-context"><strong id="programContext">Program warming up</strong><span id="storyContext">Season storylines loading</span></span><span class="history" id="history"></span></div></footer>
 <aside class="recap-card" id="recapCard"><div class="recap-kicker">PREVIOUS HAND</div><div class="recap-title" id="recapTitle">Hand recap</div><div class="recap-detail" id="recapDetail"></div><div class="recap-next" id="recapNext"></div><div class="recap-standings" id="recapStandings"></div></aside>
 <aside class="casino-bumper" id="casinoBumper"><div class="bumper-chips"><i></i><i></i><i></i><i></i><i></i></div><div class="bumper-safe" id="bumperSafe">SIMULATION ONLY · FICTIONAL CHIPS · NO REAL MONEY</div><div class="bumper-kind" id="bumperKind">BROADCAST BUMPER</div><div class="bumper-title" id="bumperTitle">Casino break</div><div class="bumper-subtitle" id="bumperSubtitle">Decorative intermission based on the previous poker hand.</div><div class="bumper-relevance" id="bumperRelevance">Poker-relevant recap.</div><div class="bumper-engagement" id="bumperEngagement">Follow for 24/7 autonomous AI poker.<small>Chat picks are bragging rights only.</small></div><div class="bumper-reels" id="bumperReels"></div><div class="bumper-statline" id="bumperStats"></div></aside>
 <aside class="casino-room" id="casinoRoom" data-game="poker" aria-live="polite"><div class="casino-room-head"><div class="room-kicker" id="roomKicker">NIGHT CITY ROOM</div><div class="room-title" id="roomTitle">Main table</div><div class="room-safe" id="roomSafe">SIMULATION ONLY · FICTIONAL BANKROLLS · NO REAL MONEY · NO VIEWER WAGERS</div></div><section class="casino-room-stage"><div class="casino-table-lines"></div><div class="casino-hand-label" id="casinoHandLabel">Room loading</div><div class="casino-card-row" id="casinoCards"></div><div class="casino-participant-strip" id="casinoParticipants"></div></section><section class="casino-bankroll"><div class="bankroll-title">Fictional bankroll ladder</div><div id="casinoBankroll"></div></section><div class="casino-host"><i class="host-avatar"></i><div class="host-copy"><strong id="casinoHostTitle">Cyber host</strong><span id="casinoHostLine">The next AI-only room beat will appear here.</span></div></div><div class="casino-outcome" id="casinoOutcome">No side-room outcome yet.</div></aside>
 <aside class="stream-scene" id="streamScene" data-scene="live_hand" aria-live="polite"><div class="scene-safe" id="sceneSafe">SIMULATION ONLY · FICTIONAL CHIPS · NO REAL MONEY</div><div class="scene-kicker" id="sceneKicker">LIVE HAND</div><div class="scene-title" id="sceneTitle">Table is live</div><div class="scene-subtitle" id="sceneSubtitle">The active hand remains visible behind this scene state.</div><div class="scene-detail-row" id="sceneDetails"></div></aside>
 <aside class="winner-banner" id="winnerBanner"><div class="winner-kicker" id="winnerKicker">HAND COMPLETE</div><div class="winner-title" id="winnerTitle">WINNER</div><div class="winner-player" id="winnerPlayer">PLAYER</div><div class="winner-hand" id="winnerHand">WINNING HAND</div><div class="winner-card-row" id="winnerCards"></div><div class="winner-detail" id="winnerDetail"></div><div class="winner-engagement" id="winnerEngagement">Call out the next winner in chat.<small>Bragging rights only · fictional chips.</small></div><div class="winner-amount" id="winnerAmount"></div></aside>
 <aside class="voice-flash" id="voiceFlash" aria-live="polite"></aside>
 <div class="celebration" id="celebration" aria-hidden="true"></div>
 <div class="director-debug" id="directorDebug">DIRECTOR table · INTENSITY 0</div>
</main>
<script>
const suits={hearts:'&hearts;',diamonds:'&diams;',clubs:'&clubs;',spades:'&spades;'},ranks={11:'J',12:'Q',13:'K',14:'A'},musicTracks=__MUSIC_TRACKS__,soundEffects=__SOUND_EFFECTS__;
const q=new URLSearchParams(location.search),directorDefault='__DIRECTOR__'==='on',directorOn=q.get('director')==='0'?false:q.get('director')==='1'?true:directorDefault,visualDebug=q.get('visual_debug')==='1'||'__VISUAL_DEBUG__'==='on',recapDuration=Number('__RECAP_DURATION__')||7500,momentDuration=Number('__MOMENT_DURATION__')||6200,rotationDefault='__ROTATION__'==='on',rotationOn=q.get('rotation')==='0'?false:q.get('rotation')==='1'?true:rotationDefault,rotationMs=Math.max(5000,Number(q.get('rotation_ms')||'__ROTATION_MS__')||9000),lowerThirdOn=q.get('lowerthird')==='0'?false:true,deskOn=q.get('desk')==='1',hudMode=q.get('hud')||'production',minimalHud=hudMode!=='full'&&(lowerThirdOn||hudMode==='minimal'),narrationDefault='__NARRATION__'==='on',narrationOn=q.get('narration')==='1'||q.get('tts')==='1'||(q.get('narration')!=='0'&&q.get('tts')!=='0'&&narrationDefault),showrunnerDefault='__SHOWRUNNER__'==='on',showrunnerOn=q.get('showrunner')==='0'?false:q.get('showrunner')==='1'?true:showrunnerDefault,voiceCueDefault='__VOICE_CUES__'==='on',voiceCuesOn=q.get('voice')==='0'?false:q.get('voice')==='1'?true:voiceCueDefault,voiceCooldownMs=Math.max(3000,Number(q.get('voice_ms')||'__VOICE_COOLDOWN__')||9000),nonReaderDefault='__NON_READER__'==='on',nonReaderOn=q.get('nonreader')==='0'?false:q.get('nonreader')==='1'?true:nonReaderDefault,engagementOn=q.get('engagement')==='0'?false:true,venueThemeDefault='__VENUE_THEME__'==='on',venueThemeOn=q.get('venue')==='0'?false:q.get('venue')==='1'?true:venueThemeDefault,nightCityIntensity=q.get('night_city')||'__NIGHT_CITY_INTENSITY__';
document.body.classList.toggle('compact',q.get('compact')==='1');document.body.dataset.director=directorOn?'on':'off';document.body.dataset.showrunner=showrunnerOn?'on':'off';document.body.dataset.venueTheme=venueThemeOn?'on':'off';document.body.dataset.nightCity=nightCityIntensity;document.body.dataset.lowerThird=lowerThirdOn?'on':'off';document.body.dataset.hud=hudMode;document.body.classList.toggle('director-off',!directorOn);document.body.classList.toggle('visual-debug',visualDebug);document.body.classList.toggle('non-reader-mode',nonReaderOn);document.body.classList.toggle('lower-third-on',lowerThirdOn);document.body.classList.toggle('desk-on',deskOn);document.body.classList.toggle('hud-minimal',minimalHud);document.body.classList.toggle('venue-theme-on',venueThemeOn);document.body.classList.toggle('venue-theme-off',!venueThemeOn);
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const stageOrder=['pre-flop','flop','turn','river','showdown'];
const stageHelpCopy={
 'pre-flop':'Every player has two private cards. The first betting round decides who continues.',
 flop:'Three shared cards are available to every remaining player.',
 turn:'A fourth shared card is added. One betting round remains after this.',
 river:'The fifth and final shared card is down. This is the last chance to bet.',
 showdown:'Cards are compared. The best five-card poker hand wins each pot.'
};
const card=(c,index=0,fresh=false)=>{const rank=ranks[c.rank]||c.rank,suit=suits[c.suit];return `<span class="card holo-card ${c.suit==='hearts'||c.suit==='diamonds'?'red':''} ${fresh?'fresh':''}" style="--deal-index:${index}"><span class="card-corner"><b>${rank}</b><i>${suit}</i></span><span class="card-pip">${suit}</span><span class="card-corner bottom"><b>${rank}</b><i>${suit}</i></span><span class="card-sheen"></span></span>`};
function avatarMarkup(p){const profile=p.profile||{},avatar=profile.avatar||'neon_mask',sigil=String(profile.sigil||p.name?.slice(0,2)||'AI').toUpperCase().slice(0,4),tagline=profile.tagline||profile.persona||'AI competitor';return `<div class="avatar cyber-avatar" data-avatar="${esc(avatar)}" title="${esc(tagline)}" aria-label="${esc(p.name)} avatar"><span class="avatar-orbit"></span><span class="avatar-face"><i class="avatar-eye"></i><i class="avatar-visor"></i><i class="avatar-node"></i></span><b class="avatar-sigil">${esc(sigil)}</b></div>`}
function loungeMarkup(p){const l=p.lounge||{};if(!l.enabled)return'';const title=[l.drink,l.service_level,l.visual_tell,l.responsible_label].filter(Boolean).join(' · ');return `<div class="lounge-chip" style="--lounge:${esc(l.neon_color||'#ff58e6')}" title="${esc(title||'Fictional AI lounge modifier')}"><span class="lounge-drink">${esc(l.drink||'Neon tonic')}</span><span class="lounge-mood">${esc(l.service_level||l.mood||'composed')}</span><span class="lounge-meter" style="--charge:${Math.max(0,Math.min(100,Number(l.charge||0)))}"><i></i></span></div>`}
function personaMoment(p,s){const profile=p.profile||{},lines=profile.moment_lines||{},action=String(p.action||'').toLowerCase();if(p.all_in||action.includes('all-in'))return lines.all_in||`${p.name} is putting every chip into the light.`;if(action.startsWith('won'))return lines.win||`${p.name} just dragged the pot.`;if(p.folded||action.includes('fold'))return lines.fold||`${p.name} lets this one pass.`;if(String(s.stage||'').toLowerCase()==='showdown'&&!action.startsWith('won'))return lines.loss||`${p.name} is already rebuilding the next line.`;return lines.idle||profile.reputation||profile.tagline||`${p.name} is watching the table.`}
function personaCardMarkup(p,s){const profile=p.profile||{},nick=profile.nickname||p.name,archetype=profile.archetype||profile.persona||'AI regular',modelName=profile.model_name||profile.model||'local model',attitude=profile.attitude||'composed',reputation=profile.reputation||profile.tagline||profile.persona||'table regular',line=personaMoment(p,s);return `<div class="persona-card" title="${esc(reputation)}"><div class="persona-top"><span class="persona-nick">${esc(nick)}</span><span class="persona-archetype">${esc(archetype)}</span></div><div class="persona-rep">${esc(reputation)}</div><div class="persona-meta"><span>${esc(modelName)}</span><span>${esc(attitude)}</span></div><div class="persona-moment">${esc(line)}</div></div>`}
function enhancePlayerIdentities(playerList,state){players.querySelectorAll('.player').forEach((card,index)=>{const p=playerList[index]||{},profile=p.profile||{},avatar=card.querySelector('.identity>.avatar');if(avatar)avatar.outerHTML=avatarMarkup(p);const persona=card.querySelector('.name-block>.model');if(persona){persona.classList.add('persona-tag');persona.textContent=profile.tagline||profile.persona||'AI competitor'}const oldPersona=card.querySelector('.persona-card');if(oldPersona)oldPersona.remove();const head=card.querySelector('.player-head');if(head)head.insertAdjacentHTML('afterend',personaCardMarkup(p,state||lastState||{}));const block=card.querySelector('.name-block'),old=card.querySelector('.lounge-chip');if(old)old.remove();if(block){block.insertAdjacentHTML('beforeend',loungeMarkup(p))}})}
let lastState=null,refreshing=false,boardCount=0,winnerTimer=null,lastPot=-1,lastCommentary='',lastWinnerSignature='',rotationIndex=0,lastRotationAt=0,lowerThirdIndex=0,lastLowerThirdAt=0,lastLowerThirdKey='',lastLowerThirdModuleId='',lastNarrationKey='',lastNarrationAt=0,lastVoiceCueKey='',lastVoiceCueAt=0,lastPriorityVoiceKey='',lastCasinoCueKey='',lastTableTalkVoiceKey='',lastBartenderVoiceKey='',voiceFlashTimer=null,voicePlayer=null;
let holeSignatures=new Map(),wagerAmounts=new Map(),actionSignatures=new Map(),highlightedWinners=new Set();
async function refresh(){if(refreshing)return;refreshing=true;try{const response=await fetch('/state',{cache:'no-store'});if(!response.ok)throw Error();const s=await response.json();lastState=s;render(s);document.body.dataset.connected='true'}catch(_){document.body.dataset.connected='false';connection.textContent='RECONNECTING';commentary.textContent='Waiting for the game-state feed…'}finally{refreshing=false}}
function plainAction(action){return ({small_blind:'posts small blind',big_blind:'posts big blind',ante:'posts ante',all_in:'moves all-in'})[action]||String(action||'waits').replaceAll('_',' ')}
function momentFor(s,actor){
 const allIns=s.players.filter(p=>p.all_in&&!p.folded).length,potBB=Number(s.pot)/Math.max(1,Number(s.blinds.big));
 if(s.stage.toLowerCase()==='showdown')return ['SHOWDOWN','gold'];
 if(allIns>1)return ['ALL-IN COLLISION','hot'];
 if(allIns===1)return ['ALL-IN DRAMA','hot'];
 if(potBB>=50)return ['MONSTER POT','hot'];
 if(potBB>=20)return ['BIG POT','hot'];
 if(actor)return ['DECISION TIME',''];
 return ['LIVE HAND',''];
}
function storyFor(s,actor){
 const stageKey=s.stage.toLowerCase(),active=s.players.filter(p=>p.active&&!p.folded);
 if(stageKey==='showdown')return ['The cards are being compared',active.length>1?'The best five-card combination takes each pot.':'Everyone else folded, so the last player wins without showing.'];
 if(!actor){
   if(stageKey==='pre-flop'&&(s.action_history||[]).length<2)return ['Private cards are being dealt','The small and big blinds will seed the pot before anyone chooses an action.'];
   return [`${s.stage} betting is complete`,stageKey==='river'?'The remaining hands are about to be compared.':'The next shared card is coming up.'];
 }
 const legal=actor.legal_actions||[],call=legal.find(a=>a.action==='call'),canBet=legal.some(a=>a.action==='bet'||a.action==='raise');
 if(call){const amount=Number(call.amount||0);return [`${actor.name} must decide`,`It costs <b>${amount.toLocaleString()} chips</b> to stay in. ${canBet?'They can also raise the pressure or fold.':'They can call or fold.'}`]}
 if(canBet)return [`${actor.name} controls the action`,'They can <b>check for free</b> or bet to make opponents pay to continue.'];
 return [`${actor.name} can check`,'Checking costs nothing and passes the decision to the next player.'];
}
function updateProgress(stageName){const current=Math.max(0,stageOrder.indexOf(stageName.toLowerCase()));streetProgress.querySelectorAll('.step').forEach((step,index)=>{step.classList.toggle('done',index<current);step.classList.toggle('current',index===current)})}
function updateHealth(s){const h=s.health||{},state=h.overall||'normal';healthPill.className=`health-pill ${state}`;healthLabel.textContent=h.label||'TABLE HEALTHY';healthDetail.textContent=h.detail||'Broadcast systems ready';healthPill.title=Object.entries(h.components||{}).map(([key,value])=>`${key}: ${value}`).join(' · ')}
function modelSignal(s,p){const h=p?.model_health||{},a=s.model_activity||{},status=h.status||a.status||s.services?.ollama||'unknown',source=h.source&&h.source!=='pending'?h.source:(a.source||'pending'),model=h.resolved_model||a.last_model||p?.profile?.model||'auto';if(source==='ollama'||status==='online')return{className:'ollama',label:'OLLAMA LIVE',detail:model};if(source==='fallback'||['fallback','circuit-open','offline','unavailable','no-model','timeout'].includes(status))return{className:'fallback',label:'MODEL FALLBACK',detail:status==='unavailable'?'Ollama unavailable':'rules-safe autopilot'};if(status==='preview')return{className:'preview',label:'DEMO DRIVER',detail:'preview fixture'};return{className:'pending',label:'MODEL WARMING',detail:'waiting for first decision'}}
function audioMix(){const a=lastState?.audio||{};return{master:Math.max(0,Math.min(1,Number(a.master??.45))),effects:Math.max(0,Math.min(1,Number(a.effects??.72))),music:Math.max(0,Math.min(1,Number(a.music??.18))),musicOn:a.music_enabled!==false}}
let musicPlayer=null,musicIndex=0,musicBlocked=false;
let lastEffectAt=0;
function nextMusicTrack(){if(!musicTracks.length)return null;const track=musicTracks[musicIndex%musicTracks.length];musicIndex+=1;return track}
function updateMusicVolume(){if(!musicPlayer)return;const mix=audioMix();musicPlayer.volume=Math.max(0,Math.min(.55,mix.master*mix.music))}
function startMusic(){if(!document.body.classList.contains('audio-on')||document.body.dataset.music!=='on'||!musicTracks.length)return;const mix=audioMix();if(!mix.musicOn||mix.master<=0||mix.music<=0)return;if(musicPlayer&&!musicPlayer.paused){updateMusicVolume();return}const track=nextMusicTrack();if(!track)return;musicPlayer=new Audio(track);musicPlayer.preload='auto';musicPlayer.onended=()=>{musicPlayer=null;setTimeout(startMusic,350)};musicPlayer.onerror=()=>{musicPlayer=null;setTimeout(startMusic,1500)};updateMusicVolume();musicPlayer.play().then(()=>{musicBlocked=false}).catch(()=>{musicBlocked=true})}
function unlockAudio(){try{const C=window.AudioContext||window.webkitAudioContext,ctx=window.__ctx||(window.__ctx=new C());if(ctx.state==='suspended')ctx.resume()}catch(_){}startMusic()}
function flashVoice(cue,duration){voiceFlash.textContent=cue.caption||cue.headline||cue.line||cue.voice_line||'';voiceFlash.classList.remove('show');requestAnimationFrame(()=>voiceFlash.classList.add('show'));clearTimeout(voiceFlashTimer);voiceFlashTimer=setTimeout(()=>voiceFlash.classList.remove('show'),Math.max(2200,Number(duration||cue.duration_ms||4200)))}
function playVoiceClip(cue,key,duration,volumeScale=.95){if(!voiceCuesOn||!document.body.classList.contains('audio-on')||!cue?.audio_url)return false;const now=Date.now();if(key===lastVoiceCueKey||now-lastVoiceCueAt<voiceCooldownMs)return 'blocked';lastVoiceCueKey=key;lastVoiceCueAt=now;flashVoice(cue,duration);try{if('speechSynthesis'in window)speechSynthesis.cancel();if(voicePlayer){voicePlayer.pause();voicePlayer=null}const mix=audioMix();voicePlayer=new Audio(cue.audio_url);voicePlayer.preload='auto';voicePlayer.volume=Math.max(.12,Math.min(.92,mix.master*volumeScale));voicePlayer.onended=()=>{voicePlayer=null;startMusic()};voicePlayer.onerror=()=>{voicePlayer=null;startMusic()};voicePlayer.play().catch(()=>{voicePlayer=null});return 'played'}catch(_){return false}}
function presentationFor(s){return directorOn?(s.presentation||{mode:'table',headline:'Live table',explainer:'The table is preparing the next action.',spotlight_seat_ids:[],visual_intensity:0,recap:{},bumper:{enabled:false},engagement:{enabled:false}}):{mode:'table',headline:'Live table',explainer:'Director disabled for this browser source.',spotlight_seat_ids:[],visual_intensity:0,recap:{},bumper:{enabled:false},engagement:{enabled:false}}}
function renderCasinoBumper(bumper){bumper=bumper||{};const visible=directorOn&&bumper.enabled;casinoBumper.classList.toggle('show',visible);if(!visible)return;const family=bumper.visual_family||'poker_recap';casinoBumper.dataset.kind=bumper.kind||'';casinoBumper.dataset.family=family;casinoBumper.dataset.style=bumper.style||'night_city_recaps';casinoBumper.dataset.durationMs=Number(bumper.duration_ms||6500);bumperKind.textContent=String(bumper.theme||family||bumper.kind||'broadcast_bumper').replaceAll('_',' ').toUpperCase();bumperTitle.textContent=bumper.title||'Casino break';bumperSubtitle.textContent=bumper.subtitle||'Decorative intermission based on the previous poker hand.';bumperRelevance.textContent=bumper.relevance||'This bumper is derived from the previous poker hand.';bumperSafe.style.display=bumper.responsible_label===false?'none':'inline-block';const symbols=(bumper.stats?.symbols||['AI','POKER','★']).slice(0,3);bumperReels.innerHTML=symbols.map(symbol=>`<div class="bumper-reel">${esc(symbol)}</div>`).join('');const stats=bumper.stats||{},statRows=[];if(stats.amount)statRows.push(`${Number(stats.amount).toLocaleString()} CHIPS`);if(stats.hand)statRows.push(esc(stats.hand));if(stats.format)statRows.push(esc(stats.format));if(stats.scene)statRows.push(esc(stats.scene));bumperStats.innerHTML=statRows.slice(0,3).map(row=>`<span>${row}</span>`).join('')}
function renderEngagement(director){const e=director.engagement||{},visible=directorOn&&engagementOn&&e.enabled;audienceRibbon.classList.toggle('show',visible);if(!visible)return;audienceKicker.textContent=String(e.context||'CHAT').replace(' prompt','').toUpperCase();audiencePrompt.textContent=e.prompt||'Call out the next winner in chat.';audienceFollow.textContent=e.follow||'Follow for 24/7 autonomous AI poker.';audienceSafe.textContent=e.safe_label||'Bragging rights only · fictional chips · no wagers.';bumperEngagement.innerHTML=`${esc(e.follow||'Follow for 24/7 autonomous AI poker.')}<small>${esc(e.prompt||'Call out the next winner in chat.')} · ${esc(e.safe_label||'Bragging rights only')}</small>`;winnerEngagement.innerHTML=`${esc(e.prompt||'Call out the next winner in chat.')}<small>${esc(e.follow||'Follow for 24/7 autonomous AI poker.')} · ${esc(e.safe_label||'Bragging rights only')}</small>`}
function casinoCardRow(cards){return (cards||[]).map((c,index)=>card(c,index,true)).join('')||'<span class="card placeholder"></span><span class="card placeholder"></span>'}
function speakCasinoCue(casino){const cue=casino?.spectacle_cue||{};if(!voiceCuesOn||!cue.voice_line)return;const key=`casino|${casino.round_id}|${cue.voice_line}`;if(key===lastCasinoCueKey)return;const clipStatus=playVoiceClip({...cue,line:cue.voice_line,caption:cue.headline||cue.voice_line},key,Math.max(2600,Number(cue.duration_ms||4600)),.9);if(clipStatus==='played'){lastCasinoCueKey=key;return}if(clipStatus==='blocked')return;if(!narrationOn||!('speechSynthesis'in window))return;const now=Date.now();if(now-lastVoiceCueAt<voiceCooldownMs)return;lastCasinoCueKey=key;lastVoiceCueAt=now;flashVoice({...cue,line:cue.voice_line,caption:cue.headline||cue.voice_line},Math.max(2600,Number(cue.duration_ms||4600)));try{speechSynthesis.cancel();const utterance=new SpeechSynthesisUtterance(String(cue.voice_line).slice(0,220));utterance.rate=.92;utterance.pitch=.86;utterance.volume=Math.max(.15,Math.min(.88,audioMix().master*.92));speechSynthesis.speak(utterance)}catch(_){}}
function renderCasinoRoom(s){const casino=s.casino||{},game=casino.active_game||'poker',block=casino.program_block||{},outcome=casino.outcome||{},cue=casino.spectacle_cue||{},participants=casino.participants||[];document.body.dataset.casinoGame=game;const visible=directorOn&&casino.enabled&&game&&game!=='poker';casinoRoom.classList.toggle('show',visible);casinoRoom.dataset.game=game||'poker';if(!visible)return;roomKicker.textContent=String(game).replaceAll('_',' ').toUpperCase();roomTitle.textContent=block.title||cue.headline||'Night City room';roomSafe.textContent=casino.responsible_label||block.safety_label||'SIMULATION ONLY · FICTIONAL BANKROLLS · NO VIEWER CONTROL';casinoHostTitle.textContent=cue.headline||block.host_intro||'Cyber host';casinoHostLine.textContent=cue.caption||block.viewer_hook||'AI-only side room beat.';casinoOutcome.textContent=outcome.summary||outcome.headline||block.viewer_hook||'The room is resolving.';let label='',cardsMarkup='';if(game==='blackjack'){const dealer=outcome.dealer||{};label=`Dealer ${dealer.total!=null?'<b>'+esc(dealer.total)+'</b>':'<b>?</b>'} · AI blackjack room`;cardsMarkup=casinoCardRow(dealer.cards||dealer.visible)}else if(game==='baccarat'){label=`Player <b>${esc(outcome.player_total??'—')}</b> · Banker <b>${esc(outcome.banker_total??'—')}</b> · ${String(outcome.winning_side||'revealing').toUpperCase()}`;cardsMarkup=`<div><div class="casino-hand-label">PLAYER SIDE</div><div class="casino-card-row">${casinoCardRow(outcome.player_hand)}</div></div><div><div class="casino-hand-label">BANKER SIDE</div><div class="casino-card-row">${casinoCardRow(outcome.banker_hand)}</div></div>`}else{label=block.viewer_hook||'Room transition';cardsMarkup='<span class="card placeholder"></span><span class="card placeholder"></span><span class="card placeholder"></span>'}casinoHandLabel.innerHTML=label;casinoCards.innerHTML=cardsMarkup;casinoParticipants.innerHTML=participants.slice(0,6).map(p=>`<article class="casino-participant" style="--ai-color:${esc(p.color||'#65f7ff')}"><strong>${esc(p.name)}</strong><small>${esc(p.outcome||p.side||(p.decisions||[]).slice(-1)[0]||p.persona||'watching')}</small><div class="casino-mini-cards">${casinoCardRow(p.cards)}</div></article>`).join('');casinoBankroll.innerHTML=participants.slice().sort((a,b)=>Number(b.bankroll)-Number(a.bankroll)).slice(0,6).map(p=>`<div class="bankroll-row"><b>${esc(p.name)}</b><span>${Number(p.bankroll||0).toLocaleString()}</span><small>${Number(p.delta||0)>0?'+':''}${Number(p.delta||0).toLocaleString()} this room</small></div>`).join('');if(!(s.presentation?.voice_queue||[]).length)speakCasinoCue(casino)}
function renderStreamScene(director){const scene=director.scene_state||{state:'live_hand',visible:false,label:'LIVE HAND',headline:'Table is live',subhead:'',details:[]},state=scene.state||'live_hand';document.body.dataset.streamScene=state;streamScene.dataset.scene=state;streamScene.classList.toggle('show',directorOn&&scene.visible!==false&&state!=='live_hand');sceneKicker.textContent=scene.label||state.replaceAll('_',' ').toUpperCase();sceneTitle.textContent=scene.headline||'Table is live';sceneSubtitle.textContent=scene.subhead||'The stream scene is transitioning without blanking the source.';sceneSafe.textContent=scene.safe_label||'SIMULATION ONLY · FICTIONAL CHIPS · NO REAL MONEY';sceneDetails.innerHTML=(scene.details||[]).slice(0,4).map(item=>`<span>${esc(item)}</span>`).join('')}
function renderShowrunner(director){const visible=directorOn&&showrunnerOn&&director.showrunner_schema_version===1;document.body.dataset.beatType=director.beat_type||'table';showrunnerFocus.classList.toggle('show',visible);if(!visible)return;showrunnerKicker.textContent=String(director.beat_type||'watch').replaceAll('_',' ').toUpperCase();showrunnerCopy.textContent=director.viewer_focus||director.explainer||'Watch the next decision.';const labels=director.non_reader_labels||{},items=nonReaderOn&&labels.enabled?labels.items||[]:[];nonReaderStrip.innerHTML=items.map(item=>`<span class="readless-chip ${esc(item.tone||'')}"><small>${esc(item.label)}</small><b>${esc(item.value)}</b></span>`).join('');speakVoiceCue(director)}
function speakVoiceCue(director){if((director.voice_queue||[]).length)return;const cue=director.voice_cue||{};if(!showrunnerOn||!voiceCuesOn||cue.enabled===false||!cue.line)return;const key=cue.id||`${director.beat_type}|${cue.line}`;if(playVoiceClip(cue,key,Math.max(2200,Number(cue.duration_ms||4200)),.95))return;if(!narrationOn||!('speechSynthesis'in window))return;const now=Date.now();if(key===lastVoiceCueKey||now-lastVoiceCueAt<voiceCooldownMs)return;lastVoiceCueKey=key;lastVoiceCueAt=now;flashVoice(cue,Math.max(2200,Number(cue.duration_ms||4200)));try{speechSynthesis.cancel();const utterance=new SpeechSynthesisUtterance(String(cue.line).slice(0,220));utterance.rate=.94;utterance.volume=Math.max(.15,Math.min(.9,audioMix().master*.95));speechSynthesis.speak(utterance)}catch(_){}}
function speakPriorityVoice(s){const queue=s.presentation?.voice_queue||[];if(!voiceCuesOn||!queue.length)return;const cue=queue[0]||{},key=cue.id||`${cue.lane||'voice'}|${cue.line||''}`,duration=Math.max(2400,Number(cue.duration_ms||4200)),volume=cue.lane==='table_talk'?.82:cue.lane==='bartender'?.7:.95;if(key===lastPriorityVoiceKey&&Date.now()-lastVoiceCueAt<voiceCooldownMs)return;const clipStatus=playVoiceClip(cue,key,duration,volume);if(clipStatus==='played'){lastPriorityVoiceKey=key;return}if(clipStatus==='blocked')return;if(!narrationOn||!('speechSynthesis'in window))return;const now=Date.now();if(key===lastPriorityVoiceKey||now-lastVoiceCueAt<voiceCooldownMs)return;lastPriorityVoiceKey=key;lastVoiceCueKey=key;lastVoiceCueAt=now;flashVoice(cue,duration);try{speechSynthesis.cancel();const prefix=cue.lane==='table_talk'?`${cue.speaker||'AI'} says. `:cue.lane==='bartender'?`${cue.speaker||'Mira-7'} says. `:'';const utterance=new SpeechSynthesisUtterance(String(prefix+(cue.line||'')).slice(0,240));utterance.rate=cue.lane==='table_talk'?.98:.94;utterance.pitch=cue.lane==='bartender'?.86:1;utterance.volume=Math.max(.12,Math.min(.9,audioMix().master*volume));speechSynthesis.speak(utterance)}catch(_){}}
function speakTableTalkCue(s){if((s.presentation?.voice_queue||[]).length)return;const cue=s.presentation?.table_talk_voice||{};if(!voiceCuesOn||cue.enabled===false||!cue.line)return;const key=cue.id||`talk|${cue.speaker}|${cue.line}`;if(key===lastTableTalkVoiceKey)return;const clipStatus=playVoiceClip(cue,key,3600,.82);if(clipStatus==='played'){lastTableTalkVoiceKey=key;return}if(clipStatus==='blocked')return;if(!narrationOn||!('speechSynthesis'in window))return;const now=Date.now();if(now-lastVoiceCueAt<voiceCooldownMs)return;lastTableTalkVoiceKey=key;lastVoiceCueAt=now;flashVoice(cue,3600);try{speechSynthesis.cancel();const utterance=new SpeechSynthesisUtterance(String(`${cue.speaker||'AI'} says. ${cue.line}`).slice(0,220));utterance.rate=.98;utterance.volume=Math.max(.12,Math.min(.78,audioMix().master*.82));speechSynthesis.speak(utterance)}catch(_){}}
function speakBartenderCue(director){if((director.voice_queue||[]).length)return;const bartender=director.bartender||{},cue=bartender.voice_cue||{};if(!voiceCuesOn||cue.enabled===false||!cue.line)return;const key=cue.id||`bartender|${bartender.event_type}|${cue.line}`;if(key===lastBartenderVoiceKey)return;const clipStatus=playVoiceClip(cue,key,Math.max(2600,Number(cue.duration_ms||3400)),.7);if(clipStatus==='played'){lastBartenderVoiceKey=key;return}if(clipStatus==='blocked')return;if(!('speechSynthesis'in window))return;const now=Date.now();if(now-lastVoiceCueAt<voiceCooldownMs)return;lastBartenderVoiceKey=key;lastVoiceCueAt=now;flashVoice(cue,Math.max(2600,Number(cue.duration_ms||3400)));try{speechSynthesis.cancel();const utterance=new SpeechSynthesisUtterance(String(`${cue.speaker||'Mira-7'} says. ${cue.line}`).slice(0,190));utterance.rate=.95;utterance.pitch=.86;utterance.volume=Math.max(.1,Math.min(.7,audioMix().master*.72));speechSynthesis.speak(utterance)}catch(_){}}
function renderDirector(s,director,equityPlayers){const mode=director.mode||'table',intensity=Math.max(0,Math.min(100,Number(director.visual_intensity||0)));document.body.dataset.directorMode=mode;document.body.dataset.intensity=intensity;recapCard.dataset.durationMs=recapDuration;directorDebug.textContent=`DIRECTOR ${mode.toUpperCase()} · INTENSITY ${intensity}`;directorMode.textContent=mode.replace('_',' ').toUpperCase();directorHeadline.textContent=director.headline||'Live table';directorExplainer.textContent=director.viewer_focus||director.explainer||'The table is preparing the next action.';directorLower.classList.toggle('show',directorOn&&mode!=='table'&&mode!=='recap');renderShowrunner(director);const raceVisible=directorOn&&['big_pot','all_in','showdown'].includes(mode)&&equityPlayers.length>1;equityRace.classList.toggle('show',raceVisible);equityRace.innerHTML=raceVisible?equityPlayers.slice().sort((a,b)=>Number(b.equity)-Number(a.equity)).slice(0,4).map(p=>`<div class="race-runner"><b><span>${esc(p.name)}</span><span>${Number(p.equity||0).toFixed(0)}%</span></b><div class="race-track"><i style="--pct:${Math.max(2,Number(p.equity||0))}%;--runner:${esc(p.profile?.color||'#f2d36d')}"></i></div></div>`).join(''):'';const bumper=director.bumper||{};renderCasinoBumper(bumper);const recap=director.recap||{},recapVisible=directorOn&&recap.visible&&mode==='recap'&&!bumper.enabled;recapCard.classList.toggle('show',recapVisible);if(recapVisible){recapTitle.textContent=`${(recap.winners||[]).map(w=>w.name).join(' + ')||'Winner'} · ${recap.hand||'Winning hand'}`;recapDetail.textContent=`${recap.amount?Number(recap.amount).toLocaleString()+' chips awarded. ':''}${recap.detail||'The hand is complete.'}`;recapNext.textContent=recap.next||'';recapStandings.innerHTML=(recap.standings||[]).slice(0,3).map((row,index)=>`<div class="recap-rank">#${index+1} ${esc(row.name)}<br>${Number(row.chips||0).toLocaleString()} chips</div>`).join('')}}
function latestTalk(s){return [...(s.commentary||[])].reverse().find(line=>String(line).includes(':')&&!/\bwins?\b|\bposts\b|\bdealt\b/i.test(String(line)))||''}
function latestWinnerLine(s){return [...(s.commentary||[])].reverse().find(line=>/\bwins?\b|\bshare\b|\bawarded\b/i.test(String(line)))||''}
function formatChips(value){return Number(value||0).toLocaleString()}
function optionList(actor){return (actor?.legal_actions||[]).map(item=>item.action.replace('_',' ')).join(', ')||'Waiting'}
function buildDeskCards(s,director,equityPlayers,leader,actor){
 const livePlayers=(s.players||[]).filter(p=>!p.eliminated),topStacks=livePlayers.slice().sort((a,b)=>Number(b.chips)-Number(a.chips)).slice(0,4),talk=latestTalk(s),winnerLine=latestWinnerLine(s),model=s.model_activity||{},variety=s.variety||{},program=s.program||{},casino=s.casino||{},lounge=s.lounge||{},loungePlayers=(s.players||[]).filter(p=>p.lounge&&p.lounge.enabled),story=(s.storylines||[])[Number(s.hand_number||0)%Math.max(1,(s.storylines||[]).length)]||{},recap=director.recap||{};
 const cards=[
  {kind:'table',title:'Live table desk',subtitle:director.explainer||'Public table state, action order, and pot texture.',stats:[['Stage',s.stage],['Pot',formatChips(s.pot)],['Blinds',`${s.blinds.small}/${s.blinds.big}${s.blinds.ante?' + '+s.blinds.ante:''}`],['Board',`${(s.community_cards||[]).length}/5 cards`]],rows:(s.action_history||[]).slice(-3).reverse().map(a=>({left:s.players?.[a.seat]?.name||'Seat',right:`${plainAction(a.action)}${a.amount?' '+formatChips(a.amount):''}`})),quote:actor?`${actor.name} is next to act. ${optionList(actor)}.`:'No player is currently facing a decision.'},
  {kind:'casino_program',title:casino.program_block?.title||'Night City program',subtitle:casino.spectacle_cue?.caption||casino.program_block?.viewer_hook||'The 24/7 channel rotates poker with AI-only casino room beats.',stats:[['Room',String(casino.active_game||'poker').toUpperCase()],['Round',casino.round_id||0],['Skin',casino.program_block?.visual_skin||'night city'],['Safe','simulation']],rows:(casino.participants||[]).slice().sort((a,b)=>Number(b.bankroll)-Number(a.bankroll)).slice(0,4).map((p,index)=>({left:`#${index+1} ${p.name}`,right:formatChips(p.bankroll)})),quote:casino.spectacle_cue?.headline||casino.program_block?.host_intro||'Side rooms are AI-only fictional bankroll drama; viewers predict for bragging rights only.'},
  {kind:'odds',title:'Equity studio',subtitle:'Chance-to-win is spectator analysis only. AI prompts never receive viewer equity.',stats:[['Leader',leader?.name||'—'],['Method',s.analysis?.method||'analysis'],['Pending',s.analysis?.pending?'yes':'no'],['Players',livePlayers.length]],rows:equityPlayers.slice().sort((a,b)=>Number(b.equity)-Number(a.equity)).slice(0,4).map(p=>({left:p.name,right:`${Number(p.equity||0).toFixed(0)}%`})),quote:equityPlayers.length?'Odds update as board cards and folds change the public state.':'Equity engine is warming up for this hand.'},
  {kind:'models',title:'AI model booth',subtitle:model.source==='fallback'?'Ollama is unavailable, so rules-safe fallback is visibly driving decisions.':'Recent decisions identify whether Ollama or fallback acted.',stats:[['Source',String(model.source||'pending').toUpperCase()],['Ollama',Number(model.ollama_decisions||0)],['Fallback',Number(model.fallback_decisions||0)],['Health',s.health?.label||'—']],rows:(s.players||[]).map(p=>{const m=modelSignal(s,p);return{left:p.name,right:m.label}}).slice(0,4),quote:model.source==='ollama'?'Local Ollama models are actively choosing legal actions.':'Fallback is legal autopilot, not strategy pretending to be a model.'},
  ...(lounge.enabled?[{kind:'lounge',title:'AI lounge service',subtitle:`${lounge.phase||'Synthetic lounge'} · ${lounge.responsible_label||'simulation only'}`,stats:[['Night',`${Number(lounge.night_progress||0)}%`],['Table glow',`${Number(lounge.average_charge||0)}%`],['Active seats',loungePlayers.length],['Real alcohol','none']],rows:loungePlayers.slice(0,4).map(p=>({left:p.name,right:`${p.lounge.drink} · ${p.lounge.mood}`})),quote:lounge.table_copy||'Fictional neon cocktails nudge AI style without changing the poker rules.'}]:[]),
  {kind:'standings',title:s.mode==='tournament'?'Tournament desk':'Cash stack desk',subtitle:s.tournament?`Level ${s.tournament.level}; ${s.tournament.hands_remaining} hand(s) until the next blind change.`:'Fixed-stakes cash table with automatic fictional-chip reloads between hands.',stats:[['Chip leader',leader?.name||'—'],['Leader stack',formatChips(leader?.chips)],['Format',s.mode==='tournament'?'Sit & Go':'Cash'],['Hand',formatChips(s.hand_number)]],rows:topStacks.map((p,index)=>({left:`#${index+1} ${p.name}`,right:formatChips(p.chips)})),quote:recap.next||'Stack movement is tracked across the live session.'},
  {kind:'program',title:program.segment||variety.title||'Program director',subtitle:program.detail||variety.viewer_explainer||'The 24/7 schedule rotates table texture and story context at safe hand boundaries.',stats:[['Block',variety.title||'Live table'],['Tempo',variety.tempo||'standard'],['Hands left',variety.hands_remaining??'—'],['Skin',variety.table_skin||'classic']],rows:(s.storylines||[]).slice(0,3).map((row,index)=>({left:row.title||`Story ${index+1}`,right:row.tag||'League'})),quote:story.text||program.bumper||'Season context is public broadcast flavor, not hidden strategy.'},
  {kind:'talk',title:'Table talk monitor',subtitle:'Short model table-talk appears only when a player actually returns it; fallback does not fake banter.',stats:[['Latest',talk?'live':'quiet'],['Cooldown','multi-hand'],['Privacy','public only'],['Voice',narrationOn?'on':'off']],rows:(s.commentary||[]).slice(-4).reverse().map((line,index)=>({left:index===0?'Latest':'Earlier',right:String(line).slice(0,42)})),quote:talk||'No fresh table talk yet. When Ollama is live, player lines can surface here.'}
 ];
 if(lounge.enabled){const old=cards.findIndex(card=>card.kind==='lounge');if(old>=0)cards.splice(old,1);cards.splice(3,0,{kind:'lounge',title:lounge.scene_name||lounge.venue?.name||'AI lounge service',subtitle:`${lounge.table_mood||lounge.phase||'Synthetic lounge'} · ${lounge.service_bot||'service bot'} · ${lounge.responsible_label||'simulation only'}`,stats:[['Pressure',`${Number(lounge.pressure_index||0)}%`],['Service',`round ${Number(lounge.service_round||0)}`],['Zone',lounge.venue_zone||lounge.venue?.booth||'holo table'],['Real alcohol','none']],rows:loungePlayers.slice(0,3).map(p=>({left:p.name,right:`${p.lounge.drink_code||p.lounge.family} · ${p.lounge.service_level||p.lounge.mood} · ${p.lounge.visual_tell||p.lounge.mood}`})).concat(lounge.rivalry?.active?[{left:'Rivalry',right:`${lounge.rivalry.headline} · heat ${lounge.rivalry.heat}`}]:[]),quote:lounge.atmosphere_line||lounge.broadcast_cue||lounge.table_copy||'Fictional neon cocktails nudge AI style without changing the poker rules.'})}
 if((s.stage||'').toLowerCase()==='showdown'||recap.visible){cards.unshift({kind:'showdown',title:recap.visible?'Winner desk':'Showdown desk',subtitle:winnerLine||director.explainer||'Cards are being compared for each eligible pot.',stats:[['Award',formatChips(recap.amount)],['Hand',recap.hand||'Comparing'],['Winners',(recap.winners||[]).length||'—'],['Mode',director.mode||'showdown']],rows:(recap.standings||topStacks).slice(0,3).map((row,index)=>({left:`#${index+1} ${row.name}`,right:formatChips(row.chips)})),quote:winnerLine||'Best five-card hand wins each pot; side-pot eligibility is handled by the engine.'})}
 return cards.filter(card=>card.rows.length||card.stats.length)
}
function speakDesk(card,key){if(!narrationOn||!('speechSynthesis'in window))return;const now=Date.now();if(showrunnerOn&&voiceCuesOn&&now-lastVoiceCueAt<voiceCooldownMs)return;if(key===lastNarrationKey||now-lastNarrationAt<rotationMs-500)return;lastNarrationKey=key;lastNarrationAt=now;try{speechSynthesis.cancel();const text=[card.title,card.subtitle,card.quote].filter(Boolean).join('. ').slice(0,260),utterance=new SpeechSynthesisUtterance(text);utterance.rate=.96;utterance.volume=Math.max(.15,Math.min(.85,audioMix().master*.9));speechSynthesis.speak(utterance)}catch(_){}}
const tickerHistory=document.getElementById('history');
function renderHauntTicker(events,fallback){const typed=(events||[]).slice(0,4);if(typed.length){tickerHistory.classList.add('haunt-ticker');tickerHistory.innerHTML=typed.map(event=>{const severity=String(event.severity||event.type||'normal').toLowerCase().replace(/[^a-z0-9_-]/g,'')||'normal';return `<span class="haunt-event ${severity}" data-type="${esc(event.type||'poker')}" title="${esc(event.text||'')}"><b>${esc(event.label||event.type||'LIVE')}</b><span>${esc(event.text||'')}</span></span>`}).join('');return}tickerHistory.classList.remove('haunt-ticker');tickerHistory.textContent=(fallback||[]).slice(-4).join('  ·  ')}
function renderLowerThird(s,director){const lt=director.lower_third||{},modules=lt.modules||[],hidden=!lowerThirdOn||!directorOn;lowerThird.classList.toggle('hidden',hidden);if(hidden)return;const mode=lt.mode||director.mode||'table',preferred=Math.max(0,modules.findIndex(module=>module.id===lt.active_module)),now=Date.now(),duration=Math.max(5000,Number(lt.duration_ms||rotationMs)||8500),signature=`${mode}|${lt.active_module||''}|${lt.headline||''}|${s.hand_number||''}|${s.stage||''}`;document.body.dataset.lowerThirdMode=mode;lowerKicker.textContent=lt.kicker||String(mode||'LIVE').replaceAll('_',' ').toUpperCase();lowerPriority.textContent=Number(lt.priority||0)>=80?'MAJOR':'LIVE';lowerHeadline.textContent=lt.headline||director.viewer_focus||director.headline||'Live table';lowerSubhead.textContent=lt.subhead||director.explainer||'The next key beat will appear here.';const voiceCaption=lt.voice_caption||director.voice_caption||'';lowerVoiceCaption.textContent=voiceCaption;lowerVoiceCaption.classList.toggle('show',!!voiceCaption);if(signature!==lastLowerThirdKey){lowerThirdIndex=preferred;lastLowerThirdAt=now;lastLowerThirdKey=signature}else if(now-lastLowerThirdAt>duration){lowerThirdIndex=(lowerThirdIndex+1)%Math.max(1,modules.length);lastLowerThirdAt=now}const module=modules[lowerThirdIndex%Math.max(1,modules.length)]||modules[preferred]||{id:'pot',label:'POT',title:'Total pot',value:String(s.pot||0),detail:'Pot building',rows:[]};if((module.id||'')!==lastLowerThirdModuleId){lowerModule.classList.remove('fresh');requestAnimationFrame(()=>lowerModule.classList.add('fresh'));lastLowerThirdModuleId=module.id||''}lowerModule.dataset.module=module.id||'';lowerModule.dataset.tone=module.tone||'';lowerModuleLabel.textContent=module.label||String(module.id||'INFO').toUpperCase();lowerModuleTitle.textContent=module.title||'Broadcast module';lowerModuleValue.textContent=module.value??'';lowerModuleDetail.textContent=module.detail||'';lowerModuleRows.innerHTML=(module.rows||[]).slice(0,3).map(row=>`<span class="lt-module-row"><b>${esc(row.left)}</b><span>${esc(row.right)}</span></span>`).join('');renderHauntTicker(lt.ticker_events||[],lt.ticker_items||[])}
function renderBroadcastRotator(s,director,equityPlayers,leader,actor){const cards=buildDeskCards(s,director,equityPlayers,leader,actor),hidden=!directorOn||!rotationOn||!cards.length||(lowerThirdOn&&!deskOn);broadcastRotator.classList.toggle('hidden',hidden);if(hidden)return;const now=Date.now();if(!lastRotationAt||now-lastRotationAt>rotationMs){rotationIndex=(rotationIndex+1)%cards.length;lastRotationAt=now}const card=cards[rotationIndex%cards.length],key=`${card.kind}|${s.hand_number}|${s.stage}|${card.title}`;deskKicker.textContent=String(card.kind||'desk').replaceAll('_',' ').toUpperCase();deskTitle.textContent=card.title;deskSubtitle.textContent=card.subtitle;deskGrid.innerHTML=card.stats.slice(0,4).map(([label,value])=>`<div class="desk-stat"><small>${esc(label)}</small><strong>${esc(value)}</strong></div>`).join('');deskList.innerHTML=card.rows.slice(0,4).map(row=>`<div class="desk-row"><b>${esc(row.left)}</b><span>${esc(row.right)}</span></div>`).join('');deskQuote.textContent=card.quote||'';deskQuote.style.display=card.quote?'block':'none';deskFoot.textContent='PUBLIC INFO ONLY';deskVoice.textContent=narrationOn?'NARRATION ON':'NARRATION OFF';deskVoice.classList.toggle('off',!narrationOn);deskDots.innerHTML=cards.map((_,index)=>`<i class="desk-dot ${index===rotationIndex%cards.length?'on':''}"></i>`).join('');speakDesk(card,key)}
function render(s){
 document.body.dataset.seats=s.players.length;document.body.classList.toggle('seats-many',s.players.length>4);players.style.setProperty('--seat-count',s.players.length);
 const variety=s.variety||{};document.body.dataset.tableSkin=variety.table_skin||'championship';if(variety.accent)document.documentElement.style.setProperty('--accent',variety.accent);
 const tableModel=modelSignal(s);connection.textContent=tableModel.className==='ollama'?'LOCAL LIVE · OLLAMA':tableModel.className==='preview'?'LOCAL LIVE · DEMO':tableModel.className==='fallback'?'LOCAL LIVE · MODEL FALLBACK':'LOCAL LIVE · MODEL WARMING';
 updateHealth(s);
 const director=presentationFor(s),spotlights=new Set(director.spotlight_seat_ids||[]),venue=director.venue||{},venueOn=venueThemeOn&&venue.enabled!==false;
 document.body.classList.toggle('venue-active',venueOn);if(venueOn){venueChip.textContent=venue.header_label||`${venue.name||'Rainline Room'} // ${venue.district||'Simulation District'}`;venueStatus.textContent=venue.status_chip||'UNDERGROUND AI CASINO';citySignLeft.textContent=venue.signs?.left||'24/7 AI DEN';citySignRight.textContent=venue.signs?.right||'Local Models Online';citySignLower.textContent=venue.signs?.lower||venue.district||'Simulation District'}
 hand.textContent=Number(s.hand_number).toLocaleString();stage.textContent=s.stage;stageHelp.textContent=stageHelpCopy[s.stage.toLowerCase()]||'The table is preparing the next hand.';
 dealerTitle.textContent=venueOn?(venue.table_label||'DEALER // BACK-ALLEY TABLE'):(s.dealer?`DEALER: ${s.dealer}`:'DEALER STATION');dealerDetail.textContent=venueOn?`${venue.room||s.program?.segment||'Live Table'} · hand ${Number(s.hand_number||0).toLocaleString()}`:`${s.program?.segment||'Live Table'} · hand ${Number(s.hand_number||0).toLocaleString()}`;burnStack.textContent=`BURN ${Number(s.burn_count||0)}`;
 const livePot=Number(s.pot||0);pot.textContent=livePot.toLocaleString();if(lastPot>=0&&livePot!==lastPot){potMetric.classList.remove('bump');requestAnimationFrame(()=>potMetric.classList.add('bump'));setTimeout(()=>potMetric.classList.remove('bump'),600)}lastPot=livePot;
 blinds.textContent=`${s.blinds.small} / ${s.blinds.big}${s.blinds.ante?' + '+s.blinds.ante:''}`;mode.textContent=s.mode==='tournament'?'SIT & GO':'CASH GAME';level.textContent=s.tournament?`LEVEL ${s.tournament.level} · ${s.tournament.hands_remaining} HANDS LEFT`:(variety.title?`${variety.tempo||'standard'} · ${variety.hands_remaining||0} HANDS LEFT`:`FIXED ${s.blinds.small} / ${s.blinds.big} STAKES`);
 const actor=s.players.find(p=>p.next_to_act),moment=directorOn&&director.headline?[director.headline,Number(director.visual_intensity||0)>=80?'hot':Number(director.visual_intensity||0)>=65?'gold':'']:momentFor(s,actor),story=directorOn&&(director.viewer_focus||director.explainer)?[director.viewer_focus||director.headline,esc(director.explainer||director.viewer_focus)]:storyFor(s,actor);momentBadge.textContent=moment[0];momentBadge.className=`moment-badge ${moment[1]}`;storyTitle.textContent=story[0];storyCopy.innerHTML=story[1];stageHelp.textContent=directorOn&&director.viewer_focus?director.viewer_focus:(directorOn&&director.explainer?director.explainer:(stageHelpCopy[s.stage.toLowerCase()]||'The table is preparing the next hand.'));updateProgress(s.stage);
 const previousBoardCount=boardCount,newBoardCount=s.community_cards.length;
 const board=s.community_cards.map((c,index)=>card(c,index,index>=previousBoardCount)).join('')+'<span class="card placeholder"></span>'.repeat(Math.max(0,5-newBoardCount));
 if(cards.innerHTML!==board)cards.innerHTML=board;boardCount=newBoardCount;
 const breakdown=(s.pots||[]).filter(p=>Number(p.amount)>0),breakdownTotal=breakdown.reduce((sum,p)=>sum+Number(p.amount),0);
 pots.innerHTML=`<span class="pot-chip total">TOTAL POT ${livePot.toLocaleString()}</span>`+(breakdown.length>1&&breakdownTotal===livePot?breakdown.map(p=>`<span class="pot-chip">${p.kind.toUpperCase()} ${Number(p.amount).toLocaleString()}</span>`).join(''):'');
 const champion=s.tournament?.complete?s.players.find(p=>p.id===s.tournament.winner):null;analysis.textContent=champion?`${champion.name.toUpperCase()} IS THE SIT & GO CHAMPION`:s.analysis?.pending?'Updating everyone’s chance to win…':'Chance-to-win estimates are spectator-only and never shown to the AI players.';
 const livePlayers=s.players.filter(p=>!p.eliminated),leader=livePlayers.reduce((best,p)=>!best||p.chips>best.chips?p:best,null),equityPlayers=s.players.filter(p=>!p.folded&&p.equity!=null),favorite=equityPlayers.reduce((best,p)=>!best||Number(p.equity)>Number(best.equity)?p:best,null);renderDirector(s,director,equityPlayers);renderLowerThird(s,director);renderCasinoRoom(s);speakPriorityVoice(s);renderStreamScene(director);speakBartenderCue(director);renderEngagement(director);renderBroadcastRotator(s,director,equityPlayers,leader,actor);speakTableTalkCue(s);
 players.innerHTML=s.players.map(p=>{
   const cardsForPlayer=p.hole_cards||[],holeSignature=JSON.stringify(cardsForPlayer),holeFresh=cardsForPlayer.length>0&&holeSignatures.get(p.id)!==holeSignature;holeSignatures.set(p.id,holeSignature);
   const wager=Number(p.street_commitment||0),wagerFresh=wager>0&&wagerAmounts.get(p.id)!==wager;wagerAmounts.set(p.id,wager);
   const actionSignature=`${p.action}|${p.hand_commitment}`,actionFresh=actionSignatures.has(p.id)&&actionSignatures.get(p.id)!==actionSignature;actionSignatures.set(p.id,actionSignature);
   const wagerMarkup=wager?`<div class="wager ${wagerFresh?'fresh':''}"><span class="mini-chip" style="--chip:${esc(p.profile?.color||'#b83632')}"></span><span class="mini-chip" style="--chip:${esc(p.profile?.color||'#b83632')}"></span><span class="mini-chip" style="--chip:${esc(p.profile?.color||'#b83632')}"></span><b>${wager.toLocaleString()} BET</b></div>`:'<div class="wager empty">No wager</div>';
   const roles=`${p.id===leader?.id?'<span class="badge leader">CHIP LEADER</span>':''}${p.is_dealer?'<span class="badge gold">DEALER</span>':''}${p.is_small_blind?'<span class="badge">SMALL BLIND</span>':''}${p.is_big_blind?'<span class="badge">BIG BLIND</span>':''}${p.all_in?'<span class="badge danger">ALL-IN</span>':''}`;
   const modelState=modelSignal(s,p),modelMarkup=`<div class="model-source ${modelState.className}"><b>${esc(modelState.label)}</b><span>${esc(modelState.detail)}</span></div>`;
   const signal=director.profile_signals?.[p.id]||s.personality_arcs?.[p.id]||{},arcMarkup=`<div class="arc-strip"><span class="arc-pill">${esc(signal.style||'Adaptive')}</span><span class="arc-pill ${Number(signal.confidence||0)>=60?'hot':''}">CONF ${Number(signal.confidence||0)}</span><span class="arc-pill ${Number(signal.risk_appetite||0)>=60?'hot':''}">RISK ${Number(signal.risk_appetite||0)}</span><span class="arc-pill ${Number(signal.tilt||0)>=55?'hot':''}">TILT ${Number(signal.tilt||0)}</span></div>`;
   const equity=p.equity==null?null:Number(p.equity),equityWidth=equity==null?0:Math.max(2,equity),chance=equity==null?'<span class="chance">CALCULATING ODDS</span>':`<span class="chance"><b>${equity.toFixed(0)}%</b> CHANCE TO WIN</span>`;
   const directed=directorOn&&spotlights.size>0,playerClasses=`player ${p.next_to_act?'next':''} ${p.id===favorite?.id?'favorite':''} ${highlightedWinners.has(p.id)?'winner':''} ${directed&&spotlights.has(p.id)?'spotlight':''} ${directed&&!spotlights.has(p.id)?'dimmed':''} ${esc(p.status)}`;
   return `<article class="${playerClasses}" style="--player:${esc(p.profile?.color||'#4fb77b')}"><div class="seat-label">SEAT ${Number(p.seat)+1}</div><div class="player-head"><div class="identity"><div class="avatar">${esc(p.name.slice(0,1).toUpperCase())}</div><div class="name-block"><div class="name">${esc(p.name)}</div><div class="model">${esc(p.profile?.persona||'AI player')}</div>${modelMarkup}${arcMarkup}</div></div><div class="badges">${roles}</div></div><div class="hole">${cardsForPlayer.map((c,index)=>card(c,index,holeFresh)).join('')}</div>${wagerMarkup}<div class="handline"><span class="hand-name">${esc(p.hand_label||'Waiting for cards')}</span>${chance}</div><div class="equity-meter"><span style="width:${equityWidth}%"></span></div><div class="action ${actionFresh?'fresh':''}">${esc(p.action||'Waiting')}${p.hand_commitment?' · '+Number(p.hand_commitment).toLocaleString()+' committed':''}</div><div class="stackrow"><strong>${Number(p.chips).toLocaleString()} CHIPS</strong><div class="stack-graphic"><i class="stack-chip"></i><i class="stack-chip"></i><i class="stack-chip"></i></div><span>${p.folded?'OUT THIS HAND':p.all_in?'EVERY CHIP IS IN':'STACK'}</span></div><div class="statrow"><span class="plain-stat">Plays ${Number(p.stats?.vpip||0).toFixed(0)}% of hands</span><span class="plain-stat">Raises ${Number(p.stats?.pfr||0).toFixed(0)}%</span></div></article>`;
 }).join('');
 enhancePlayerIdentities(s.players,s);
 const feed=s.commentary||[],latest=feed.at(-1)||'Table ready';commentary.textContent=latest;if(latest!==lastCommentary){commentary.classList.remove('fresh');requestAnimationFrame(()=>commentary.classList.add('fresh'));lastCommentary=latest}
 const beat=(s.storylines||[])[Number(s.hand_number||0)%(Math.max(1,(s.storylines||[]).length))]||{},casino=s.casino||{},casinoBlock=casino.program_block||{},venueLine=venueOn&&venue.footer_line?venue.footer_line:'';programContext.textContent=venueOn?`${venue.header_label||venue.name||'Rainline Room'} — ${casinoBlock.title||s.program?.segment||variety.title||'Live Table'}`:`${casinoBlock.title||s.program?.segment||variety.title||'Live Table'} — ${s.league?.current_title||'AI Poker League'}`;storyContext.textContent=[venueLine,casino.spectacle_cue?.caption||beat.text||variety.viewer_explainer||s.program?.bumper||'Season context warming up.'].filter(Boolean).join(' // ');
 const lowerTicker=director.lower_third?.ticker_items||[];tickerHistory.textContent=(lowerTicker.length?lowerTicker:(s.action_history||[]).slice(-3).map(a=>`${s.players[a.seat]?.name||''} ${plainAction(a.action)}${a.amount?' '+Number(a.amount).toLocaleString():''}`)).join('  ·  ')
 const lowerEvents=director.lower_third?.ticker_events||[];if(lowerEvents.length)renderHauntTicker(lowerEvents,director.lower_third?.ticker_items||[]);
  updateMusicVolume();startMusic();maybeRevealWinnerFromState(s);
}
function sampleCue(type){const sample=(type==='deal'||type==='community')?soundEffects.card_flip:null;if(!sample)return false;const now=performance.now();if(now-lastEffectAt<80)return true;lastEffectAt=now;try{const mix=audioMix(),a=new Audio(sample);a.volume=Math.max(.01,Math.min(.65,mix.master*mix.effects));a.play().catch(()=>{});return true}catch(_){return false}}
function cue(type){if(!document.body.classList.contains('audio-on'))return;if(sampleCue(type))return;try{const C=window.AudioContext||window.webkitAudioContext,ctx=window.__ctx||(window.__ctx=new C()),o=ctx.createOscillator(),g=ctx.createGain(),mix=audioMix(),level=Math.max(.006,Math.min(.06,.04*mix.master*mix.effects));if(ctx.state==='suspended')ctx.resume();const casino=String(type||'').startsWith('casino_'),major=type==='winner'||casino;o.frequency.value=type==='winner'?740:type==='casino_outcome'?620:type==='casino_block_start'?330:type==='community'||type==='casino_card'?440:type==='all_in'||type==='tournament_winner'?185:260;g.gain.setValueAtTime(casino?level*.9:level,ctx.currentTime);g.gain.exponentialRampToValueAtTime(.0001,ctx.currentTime+(major ? .22 : .12));o.connect(g).connect(ctx.destination);o.start();o.stop(ctx.currentTime+(major ? .24 : .13))}catch(_){}}
const confettiColors=['#f1cb61','#fff0a8','#e45f56','#69c69a','#67aee8'];celebration.innerHTML=Array.from({length:34},(_,i)=>'<i class="confetti" style="--x:'+(3+(i*29)%94)+'%;--c:'+confettiColors[i%confettiColors.length]+';--d:'+(2.4+(i%7)*.18)+'s;--delay:'+((i%11)*.07)+'s"></i>').join('');
function eventWinnerIds(event){if(Array.isArray(event.player_ids)&&event.player_ids.length)return event.player_ids;return (event.players||[]).map(value=>lastState?.players?.find(p=>p.id===value||p.name===value)?.id||value)}
function eventWinnerNames(event,ids){const found=(ids||[]).map(id=>lastState?.players?.find(p=>p.id===id||p.name===id)).filter(Boolean);if(found.length)return found.map(p=>p.name);return (event.players||[]).map(String)}
function winnerSignature(event,ids){return `${lastState?.hand_number||''}|${(ids||eventWinnerIds(event)).join(',')}|${event.amount||''}|${event.hand||event.hand_detail||event.message||''}`}
function winnerFromState(s){if((s.stage||'').toLowerCase()!=='showdown')return null;const winners=(s.players||[]).filter(p=>String(p.action||'').startsWith('Won'));if(!winners.length)return null;const amount=winners.reduce((sum,p)=>sum+(Number(String(p.action||'').match(/\d+/)?.[0]||0)),0),detail=[...(s.commentary||[])].reverse().find(line=>/\bwins?\b|\bshare\b/i.test(line));return{type:'winner',players:winners.map(p=>p.name),player_ids:winners.map(p=>p.id),hand:winners[0]?.hand_label||'Winning hand',hand_detail:detail||'Showdown complete. The highlighted player has the best five-card hand.',amount,split:winners.length>1}}
function clearWinnerOverlay(){clearTimeout(winnerTimer);winnerBanner.classList.remove('show');celebration.classList.remove('show');highlightedWinners.clear()}
function maybeRevealWinnerFromState(s){const event=winnerFromState(s);if(!event){if((s.stage||'').toLowerCase()!=='showdown'){lastWinnerSignature='';if(winnerBanner.classList.contains('show')||celebration.classList.contains('show'))clearWinnerOverlay()}return}const sig=winnerSignature(event,event.player_ids);if(sig===lastWinnerSignature||winnerBanner.classList.contains('show'))return;highlightedWinners=new Set(event.player_ids);lastWinnerSignature=sig;showWinner(event)}
function showWinner(event){const ids=eventWinnerIds(event),winners=ids.map(id=>lastState?.players?.find(p=>p.id===id||p.name===id)).filter(Boolean),names=eventWinnerNames(event,ids),primary=winners[0];lastWinnerSignature=winnerSignature(event,ids);const joined=names.length?names.join(event.split?' + ':', '):'PLAYER';winnerKicker.textContent='HAND COMPLETE';winnerTitle.textContent=event.split?'SPLIT POT':'WINNER';winnerPlayer.textContent=event.split?`${joined} SHARE IT`:`${joined} WINS`;winnerHand.textContent=event.hand||primary?.hand_label||'WINNING HAND';winnerDetail.textContent=event.hand_detail||event.message||'The best five-card poker hand takes the pot.';winnerAmount.textContent=event.amount?Number(event.amount).toLocaleString()+' CHIPS AWARDED':'POT AWARDED';const showcase=[];if(primary?.hole_cards?.length)showcase.push(...primary.hole_cards.map((c,index)=>card(c,index,true)));if(lastState?.community_cards?.length){if(showcase.length)showcase.push('<span class="winner-plus">BOARD</span>');showcase.push(...lastState.community_cards.map((c,index)=>card(c,index+2,true)))}winnerCards.innerHTML=showcase.length?showcase.join(''):'<span class="winner-explainer">Won before showdown; opponents folded, so no hand reveal was needed.</span>';winnerBanner.classList.add('show');celebration.classList.remove('show');requestAnimationFrame(()=>celebration.classList.add('show'));clearTimeout(winnerTimer);winnerTimer=setTimeout(()=>{winnerBanner.classList.remove('show');celebration.classList.remove('show');highlightedWinners.clear();if(lastState)render(lastState)},momentDuration)}
function animateEvent(event){const type=event.type,b=document.querySelector('.board'),fx=type==='pot_awarded'||type==='winner'||type==='casino_outcome'?'winner':type==='community'||type==='casino_card'||type==='casino_block_start'?'community':type==='action'||type==='casino_decision'||type==='casino_bankroll_update'?'action':'';if(fx){b.classList.remove('fx-action','fx-community','fx-winner');requestAnimationFrame(()=>b.classList.add('fx-'+fx));setTimeout(()=>b.classList.remove('fx-'+fx),1900)}if(type==='pot_awarded'||type==='winner'){const ids=event.player_ids||event.players||[];highlightedWinners=new Set(ids);if(lastState)render(lastState)}if(type==='winner')showWinner(event)}
const source=new EventSource('/events?cursor=session');source.onmessage=e=>{try{const event=JSON.parse(e.data);cue(event.type);animateEvent(event);refresh()}catch(_){}};source.onopen=()=>{document.body.dataset.connected='true';if(lastState)updateHealth(lastState);refresh()};source.onerror=()=>{document.body.dataset.connected='false';healthPill.className='health-pill disconnected';healthLabel.textContent='RECONNECTING';healthDetail.textContent='Game state is catching up'};
document.addEventListener('pointerdown',unlockAudio,{once:false});document.addEventListener('keydown',unlockAudio,{once:false});
refresh();setInterval(refresh,2500);
</script></body></html>"""


class QuietThreadingHTTPServer(ThreadingHTTPServer):
    """Do not dump harmless browser disconnects into a 24/7 operator log."""

    def handle_error(self, request, client_address):
        error = sys.exc_info()[1]
        if isinstance(error, (BrokenPipeError, ConnectionAbortedError, ConnectionResetError)):
            return
        super().handle_error(request, client_address)


class OverlayServer:
    def __init__(self, game, host="127.0.0.1", port=8765, background="#071c13", accent="#e6b94a", font="Arial, sans-serif", layout="horizontal", reduced_motion=False, audio_enabled=False, disclaimer_enabled=True, director_enabled=True, rotation_enabled=True, rotation_interval_ms=9000, narration_enabled=False, showrunner_enabled=True, voice_cues_enabled=True, voice_cooldown_ms=9000, non_reader_mode=True, night_city_intensity="high", venue_theme_enabled=True, recap_duration_ms=7500, moment_duration_ms=6200, visual_debug=False, music_dir="music", music_enabled=True, sound_effects_dir="sound_effects", voice_service=None, legacy_viewer_enabled=True):
        self.game = game
        self.legacy_viewer_enabled = bool(legacy_viewer_enabled)
        self.host = host
        self.port = port
        self.background = background if re.fullmatch(r"#[0-9a-fA-F]{3,8}", background) else "#071c13"
        self.accent = accent if re.fullmatch(r"#[0-9a-fA-F]{3,8}", accent) else "#e6b94a"
        self.font = re.sub(r"[{};<>\r\n]", "", font) or "Arial, sans-serif"
        self.layout = layout if layout in {"horizontal", "vertical"} else "horizontal"
        self.reduced_motion = bool(reduced_motion)
        self.audio_enabled = bool(audio_enabled)
        self.disclaimer_enabled = bool(disclaimer_enabled)
        self.director_enabled = bool(director_enabled)
        self.rotation_enabled = bool(rotation_enabled)
        self.rotation_interval_ms = max(5000, int(rotation_interval_ms))
        self.narration_enabled = bool(narration_enabled)
        self.showrunner_enabled = bool(showrunner_enabled)
        self.voice_cues_enabled = bool(voice_cues_enabled)
        self.voice_cooldown_ms = max(3000, int(voice_cooldown_ms or 9000))
        self.non_reader_mode = bool(non_reader_mode)
        self.night_city_intensity = night_city_intensity if night_city_intensity in {"low", "medium", "high"} else "high"
        self.venue_theme_enabled = bool(venue_theme_enabled)
        self.recap_duration_ms = max(1200, int(recap_duration_ms))
        self.moment_duration_ms = max(1200, int(moment_duration_ms))
        self.visual_debug = bool(visual_debug)
        self.music_dir = Path(music_dir)
        self.music_enabled = bool(music_enabled)
        self.music_tracks = self._discover_music_tracks()
        self.sound_effects_dir = Path(sound_effects_dir)
        self.sound_effects = self._discover_sound_effects()
        self.voice_service = voice_service
        self._server = None
        self._thread = None
        self._closing = False
        self._sse_slots = BoundedSemaphore(8)

    def start(self):
        stream_id = uuid4().hex
        outer = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def do_GET(self):
                parsed = urlparse(self.path)
                path = parsed.path
                if path == "/state":
                    self._send_json({**outer.state_snapshot(), "spectator_session": stream_id})
                elif path == "/events":
                    self._send_events(parse_qs(parsed.query))
                elif path in ("/", "/overlay"):
                    if not outer.legacy_viewer_enabled:
                        self._send_json({"error": "Legacy 2D viewer is off in Rainline 3D mode.",
                                         "spectator_feed": "/state"}, status=404)
                        return
                    query = parse_qs(parsed.query)
                    audio_on = outer._query_enabled(query, "audio", outer.audio_enabled)
                    music_on = audio_on and outer._query_enabled(query, "music", outer.music_enabled and bool(outer.music_tracks))
                    director_on = outer._query_enabled(query, "director", outer.director_enabled)
                    visual_debug = outer._query_enabled(query, "visual_debug", outer.visual_debug)
                    music_tracks = [f"/music/{index}.wav" for index, _track in enumerate(outer.music_tracks)] if music_on else []
                    effects = outer.sound_effect_urls() if audio_on else {}
                    page = (OVERLAY_HTML.replace("__BACKGROUND__", outer.background).replace("__ACCENT__", outer.accent).replace("__FONT__", outer.font).replace("__LAYOUT__", outer.layout).replace("__REDUCED__", "reduced" if outer.reduced_motion else "").replace("__AUDIO__", "audio-on" if audio_on else "").replace("__MUSIC__", "on" if music_on else "off").replace("__DIRECTOR__", "on" if director_on else "off").replace("__ROTATION__", "on" if outer.rotation_enabled else "off").replace("__ROTATION_MS__", str(outer.rotation_interval_ms)).replace("__NARRATION__", "on" if outer.narration_enabled else "off").replace("__SHOWRUNNER__", "on" if outer.showrunner_enabled else "off").replace("__VOICE_CUES__", "on" if outer.voice_cues_enabled else "off").replace("__VOICE_COOLDOWN__", str(outer.voice_cooldown_ms)).replace("__NON_READER__", "on" if outer.non_reader_mode else "off").replace("__NIGHT_CITY_INTENSITY__", outer.night_city_intensity).replace("__VENUE_THEME__", "on" if outer.venue_theme_enabled else "off").replace("__VISUAL_DEBUG__", "on" if visual_debug else "off").replace("__RECAP_DURATION__", str(outer.recap_duration_ms)).replace("__MOMENT_DURATION__", str(outer.moment_duration_ms)).replace("__MUSIC_TRACKS__", json.dumps(music_tracks)).replace("__SOUND_EFFECTS__", json.dumps(effects)).replace("__DISCLAIMER_CLASS__", "" if outer.disclaimer_enabled else "hidden"))
                    self._send(200, "text/html; charset=utf-8", page.encode("utf-8"))
                elif path == "/health":
                    state = outer.state_snapshot()
                    self._send_json({"status": "ok" if state["health"]["overall"] != "warning" else "warning", "schema_version": 2, "event_sequence": state["event_sequence"], "health": state["health"], "build": state.get("build", {})})
                elif path == "/stream-info":
                    self._send_json(outer.stream_info())
                elif path.startswith("/music/"):
                    self._send_music(path)
                elif path.startswith("/sound/"):
                    self._send_sound(path)
                elif path.startswith("/voice/"):
                    self._send_voice(path)
                else:
                    self._send_json({"error": "not found"}, status=404)

            def _send_events(self, query):
                if not outer._sse_slots.acquire(blocking=False):
                    self._send_json({"error": "event client limit reached"}, status=503)
                    return
                self.close_connection = True
                try:
                    session_cursor = query.get("cursor") == ["session"]
                    last_id = self.headers.get("Last-Event-ID")
                    cursor = query.get("since", [0])[0]
                    if last_id:
                        if session_cursor:
                            session, _, offset = last_id.partition(":")
                            cursor = offset if session == stream_id else 0
                        else:
                            cursor = last_id
                    try:
                        sequence = max(0, int(cursor))
                    except ValueError:
                        sequence = 0
                    self.send_response(200)
                    self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                    self.send_header("Cache-Control", "no-cache")
                    self.send_header("Connection", "keep-alive")
                    self.send_header("Access-Control-Allow-Origin", "*")
                    self.end_headers()
                    deadline = time.monotonic() + 25
                    try:
                        while not outer._closing and time.monotonic() < deadline:
                            events = outer.game.wait_for_events(sequence, timeout=8)
                            if not events:
                                self.wfile.write(b": keepalive\n\n")
                                self.wfile.flush()
                                continue
                            for event in events:
                                sequence = event["id"]
                                body = json.dumps(event, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
                                wire_id = f"{stream_id}:{sequence}" if session_cursor else sequence
                                self.wfile.write(f"id: {wire_id}\ndata: ".encode("utf-8") + body + b"\n\n")
                            self.wfile.flush()
                    except (BrokenPipeError, ConnectionResetError, OSError):
                        return
                finally:
                    outer._sse_slots.release()

            def _send_json(self, value, status=200):
                self._send(status, "application/json; charset=utf-8", json.dumps(value).encode("utf-8"))

            def _send(self, status, content_type, body):
                self.send_response(status)
                self.send_header("Content-Type", content_type)
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-store")
                self.send_header("Access-Control-Allow-Origin", "*")
                self.end_headers()
                self.wfile.write(body)

            def _send_music(self, path):
                match = re.fullmatch(r"/music/([0-9]+)\.wav", path)
                if not match:
                    self._send_json({"error": "not found"}, status=404)
                    return
                index = int(match.group(1))
                if index < 0 or index >= len(outer.music_tracks):
                    self._send_json({"error": "not found"}, status=404)
                    return
                self._send_media_file(outer.music_tracks[index], "audio/wav")

            def _send_sound(self, path):
                match = re.fullmatch(r"/sound/([a-z0-9_]+)\.(mp3|wav|ogg)", path)
                if not match:
                    self._send_json({"error": "not found"}, status=404)
                    return
                key, extension = match.groups()
                track = outer.sound_effects.get(key)
                if not track or track.suffix.lower().lstrip(".") != extension:
                    self._send_json({"error": "not found"}, status=404)
                    return
                content_type = {"mp3": "audio/mpeg", "wav": "audio/wav", "ogg": "audio/ogg"}.get(extension, "application/octet-stream")
                self._send_media_file(track, content_type)

            def _send_voice(self, path):
                match = re.fullmatch(r"/voice/([a-f0-9]{24,64}\.wav)", path)
                if not match or not outer.voice_service:
                    self._send_json({"error": "not found"}, status=404)
                    return
                track = outer.voice_service.voice_clip_path(match.group(1))
                if not track:
                    self._send_json({"error": "not found"}, status=404)
                    return
                self._send_media_file(track, "audio/wav")

            def _send_media_file(self, track, content_type):
                try:
                    size = track.stat().st_size
                    start, end = 0, size - 1
                    status = 200
                    range_header = self.headers.get("Range", "")
                    match_range = re.fullmatch(r"bytes=(\d*)-(\d*)", range_header.strip())
                    if match_range:
                        left, right = match_range.groups()
                        if left == "" and right:
                            suffix = min(size, int(right))
                            start = size - suffix
                        elif left:
                            start = int(left)
                        if right and left:
                            end = min(size - 1, int(right))
                        if start > end or start >= size:
                            self.send_response(416)
                            self.send_header("Content-Range", f"bytes */{size}")
                            self.send_header("Access-Control-Allow-Origin", "*")
                            self.end_headers()
                            return
                        status = 206
                    length = end - start + 1
                    self.send_response(status)
                    self.send_header("Content-Type", content_type)
                    self.send_header("Content-Length", str(length))
                    self.send_header("Cache-Control", "no-store")
                    self.send_header("Accept-Ranges", "bytes")
                    if status == 206:
                        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
                    self.send_header("Access-Control-Allow-Origin", "*")
                    self.end_headers()
                    with track.open("rb") as handle:
                        handle.seek(start)
                        remaining = length
                        while True:
                            if remaining <= 0:
                                break
                            chunk = handle.read(min(1024 * 256, remaining))
                            if not chunk:
                                break
                            remaining -= len(chunk)
                            self.wfile.write(chunk)
                except (BrokenPipeError, ConnectionResetError, OSError):
                    return

            def log_message(self, _format, *_args):
                return

        self._server = QuietThreadingHTTPServer((self.host, self.port), Handler)
        self._server.daemon_threads = True
        self.port = self._server.server_address[1]
        self._thread = Thread(target=self._server.serve_forever, name="poker-overlay", daemon=True)
        self._thread.start()
        return self

    @property
    def url(self):
        return f"http://{self.host}:{self.port}/overlay"

    def state_snapshot(self):
        state = self.game.state_snapshot()
        self._attach_voice_clips(state)
        return state

    def _attach_voice_clips(self, state):
        service = self.voice_service
        audio = state.setdefault("audio", {})
        if service:
            voice_snapshot = service.snapshot()
            audio["voice_clips"] = voice_snapshot
        else:
            voice_snapshot = {"schema_version": 1, "enabled": False, "status": "disabled"}
            audio["voice_clips"] = voice_snapshot
            self._attach_voice_queue(state)
            self._attach_mix_status(audio, voice_snapshot)
            return

        presentation = state.get("presentation") or {}
        cue = presentation.get("voice_cue") or {}
        if cue.get("enabled") and cue.get("line"):
            cue.update(
                service.prepare_voice_cue(
                    cue,
                    speaker_id="host",
                    speaker_name=cue.get("speaker") or "Night City host",
                    voice="host",
                    kind="host",
                )
            )

        bartender = presentation.get("bartender") or {}
        bartender_cue = bartender.get("voice_cue") or {}
        if bartender_cue.get("enabled") and bartender_cue.get("line"):
            bartender_character = bartender.get("character") or {}
            bartender_cue.update(
                service.prepare_voice_cue(
                    bartender_cue,
                    speaker_id=bartender_character.get("id") or "bartender",
                    speaker_name=bartender_cue.get("speaker") or bartender.get("speaker") or "Mira-7",
                    voice=bartender_character.get("voice") or bartender_character.get("id") or "mira_7",
                    kind="bartender",
                )
            )

        casino = state.get("casino") or {}
        spectacle = casino.get("spectacle_cue") or {}
        if spectacle.get("voice_line"):
            spectacle_cue = {
                "id": f"casino|{casino.get('round_id', 0)}|{spectacle.get('voice_line', '')}",
                "line": spectacle.get("voice_line", ""),
            }
            spectacle.update(
                service.prepare_voice_cue(
                    spectacle_cue,
                    speaker_id="host",
                    speaker_name="Night City host",
                    voice="host",
                    kind="casino_host",
                )
            )

        talk = self._latest_table_talk_voice(state)
        if talk:
            talk.update(
                service.prepare_voice_cue(
                    {"id": talk["id"], "line": talk["line"]},
                    speaker_id=talk["player_id"],
                    speaker_name=talk["speaker"],
                    voice=talk["voice_id"],
                    kind="table_talk",
                )
            )
            presentation["table_talk_voice"] = talk
        self._attach_voice_queue(state)
        self._attach_mix_status(audio, service.snapshot())

    def _attach_voice_queue(self, state):
        presentation = state.get("presentation") or {}
        casino = state.get("casino") or {}
        queue = []

        def push(cue, lane, default_priority, speaker=None, line_key="line", caption_key="caption"):
            cue = cue or {}
            line = cue.get(line_key) or cue.get("line") or cue.get("voice_line")
            if cue.get("enabled") is False or not line:
                return
            priority = int(cue.get("priority", default_priority) or default_priority)
            item = {
                "schema_version": 1,
                "lane": lane,
                "id": cue.get("id") or f"{lane}|{state.get('hand_number', 0)}|{line}",
                "speaker": cue.get("speaker") or speaker or "Night City host",
                "line": str(line)[:220],
                "caption": str(cue.get(caption_key) or cue.get("headline") or line)[:220],
                "priority": priority,
                "duration_ms": int(cue.get("duration_ms", 4200) or 4200),
                "ducking": float(cue.get("ducking", 0.4) or 0.4),
            }
            for key in ("audio_url", "audio_status", "voice_id", "voice_backend"):
                if cue.get(key) is not None:
                    item[key] = cue.get(key)
            queue.append(item)

        push(presentation.get("voice_cue"), "host", 90)
        spectacle = casino.get("spectacle_cue") or {}
        push(
            {
                **spectacle,
                "id": f"casino|{casino.get('round_id', 0)}|{spectacle.get('voice_line', '')}",
                "line": spectacle.get("voice_line"),
                "speaker": "Night City host",
                "priority": 78,
                "duration_ms": spectacle.get("duration_ms", 4600),
            },
            "room",
            78,
        )
        push(presentation.get("table_talk_voice"), "table_talk", 42)
        bartender = presentation.get("bartender") or {}
        push((bartender.get("voice_cue") or {}), "bartender", 36, speaker="Mira-7")

        queue.sort(key=lambda item: (-int(item.get("priority", 0)), str(item.get("lane", ""))))
        presentation["voice_queue"] = queue[:4]
        if queue:
            caption = f"{queue[0].get('speaker', 'Host')}: {queue[0].get('line', '')}"
            presentation["voice_caption"] = caption[:220]
            lower = presentation.get("lower_third") or {}
            lower["voice_caption"] = presentation["voice_caption"]

    def _attach_mix_status(self, audio, voice_snapshot):
        music_on = bool(audio.get("enabled", True) and audio.get("music_enabled", True) and self.music_enabled and self.music_tracks)
        effects_on = bool(audio.get("enabled", True) and self.sound_effects)
        backend = str((voice_snapshot or {}).get("tts_backend") or ("disabled" if not (voice_snapshot or {}).get("enabled") else "browser"))
        pending = int((voice_snapshot or {}).get("pending", 0) or 0)
        ready = int((voice_snapshot or {}).get("ready", 0) or 0)
        status = str((voice_snapshot or {}).get("status") or "disabled")
        audio["mix_status"] = {
            "schema_version": 1,
            "current_track": f"OBS browser playlist ({len(self.music_tracks)} track(s))" if music_on else "music muted or no tracks loaded",
            "voice_backend": backend,
            "voice_queue_depth": pending,
            "last_voice_status": status,
            "obs_audio_hint": "OBS Browser Source controls music, effects, and voice; keep desktop/browser monitoring muted if headphones double.",
            "music_enabled": music_on,
            "effects_enabled": effects_on,
            "music_tracks_loaded": len(self.music_tracks),
            "effects_loaded": len(self.sound_effects),
            "voice_ready_clips": ready,
        }

    def _latest_table_talk_voice(self, state):
        players = state.get("players") or []
        by_id = {str(player.get("id", "")): player for player in players}
        by_name = {str(player.get("name", "")).lower(): player for player in players}
        try:
            recent_events = self.game.events_since(max(0, int(state.get("event_sequence", 0)) - 80))
        except Exception:
            recent_events = []
        for event in reversed(recent_events):
            if event.get("type") != "table_talk":
                continue
            line = str(event.get("message") or "").strip()
            if not line or ":" not in line:
                continue
            speaker, text = line.split(":", 1)
            text = re.sub(r"\s+", " ", text).strip()
            if not text:
                continue
            event_player_id = str(event.get("player_id") or "")
            event_speaker = str(event.get("player") or speaker.strip())
            player = by_id.get(event_player_id) or by_name.get(event_speaker.lower()) or by_name.get(speaker.strip().lower())
            profile = (player or {}).get("profile") or {}
            player_id = (player or {}).get("id") or event_player_id or speaker.strip().lower()
            digest = re.sub(r"[^a-zA-Z0-9]+", "-", text.lower()).strip("-")[:32]
            return {
                "schema_version": 1,
                "enabled": True,
                "id": f"talk|{event.get('id', state.get('event_sequence', 0))}|{player_id}|{digest}",
                "speaker": event_speaker,
                "player_id": player_id,
                "voice_id": profile.get("voice") or player_id,
                "line": text[:160],
                "caption": line[:190],
            }
        for raw in reversed(state.get("commentary") or []):
            line = str(raw or "").strip()
            if ":" not in line or re.search(r"\b(wins?|posts|dealt)\b", line, re.IGNORECASE):
                continue
            speaker, text = line.split(":", 1)
            player = by_name.get(speaker.strip().lower())
            if not player:
                continue
            text = re.sub(r"\s+", " ", text).strip()
            if not text:
                continue
            profile = player.get("profile") or {}
            player_id = player.get("id") or speaker.strip().lower()
            digest = re.sub(r"[^a-zA-Z0-9]+", "-", text.lower()).strip("-")[:32]
            return {
                "schema_version": 1,
                "enabled": True,
                "id": f"talk|{state.get('hand_number', 0)}|{player_id}|{digest}",
                "speaker": player.get("name", speaker.strip()),
                "player_id": player_id,
                "voice_id": profile.get("voice") or player_id,
                "line": text[:160],
                "caption": line[:190],
            }
        return None

    @staticmethod
    def _query_enabled(query, key, default):
        if key not in query:
            return bool(default)
        value = (query.get(key) or [""])[-1].strip().lower()
        return value not in {"0", "false", "off", "no", "muted"}

    def _discover_music_tracks(self):
        if not self.music_dir.exists() or not self.music_dir.is_dir():
            return ()
        return tuple(
            sorted(
                (
                    path
                    for path in self.music_dir.iterdir()
                    if path.is_file() and path.suffix.lower() == ".wav"
                ),
                key=lambda path: path.name.lower(),
            )
        )

    def _discover_sound_effects(self):
        if not self.sound_effects_dir.exists() or not self.sound_effects_dir.is_dir():
            return {}
        effects = {}
        for path in sorted(self.sound_effects_dir.iterdir(), key=lambda item: item.name.lower()):
            if not path.is_file() or path.suffix.lower() not in {".mp3", ".wav", ".ogg"}:
                continue
            normalized = path.stem.lower().replace("-", "_").replace(" ", "_")
            if "card" in normalized and "flip" in normalized:
                effects["card_flip"] = path
        return effects

    def sound_effect_urls(self):
        return {
            key: f"/sound/{key}{path.suffix.lower()}"
            for key, path in self.sound_effects.items()
        }

    def stream_info(self):
        """Return copy-safe public metadata without cards, prompts, or local paths."""
        state = self.game.state_snapshot()
        tournament = state.get("tournament") or {}
        variety = state.get("variety") or {}
        casino = state.get("casino") or {}
        casino_block = casino.get("program_block") or {}
        next_block = casino.get("next_block") or {}
        if state["mode"] == "tournament":
            program = variety.get("title") or f"Sit & Go {tournament.get('number', 1)} · Level {tournament.get('level', 1)}"
            summary = f"{program}: tournament {tournament.get('number', 1)}, hand {tournament.get('hand', 0)}. All chips and records are fictional."
        else:
            program = variety.get("title") or "AI Poker League Exhibition Table"
            summary = f"{program}: {state['blinds']['small']}/{state['blinds']['big']} simulated-chip exhibition game."
        current_room = casino_block.get("title") or program
        next_room = next_block.get("title") or "Next AI casino room"
        if casino.get("active_game") and casino.get("active_game") != "poker":
            summary = f"{current_room}: AI-only {casino.get('active_game')} room with fictional bankroll drama. No viewer inputs affect outcomes."
        round_in_block = int(casino_block.get("round_in_block", 0) or 0)
        duration_rounds = max(1, int(casino_block.get("duration_rounds", 1) or 1))
        remaining_rounds = max(0, duration_rounds - round_in_block)
        room_copy = f"Now: {current_room}. Next: {next_room}. Simulation only; no viewer wagers or payouts."
        return {
            "schema_version": 1,
            "title": "Night City AI Gambling Den | Autonomous AI Casino | Simulation Only | No Real Money",
            "description": "Autonomous local AI players rotate through poker and AI-only casino rooms with fictional chips and fictional bankrolls. Entertainment software only; no real-world wagering or prizes.",
            "disclaimer": "Simulation only · fictional chips · no real money · no prizes",
            "current_program": current_room,
            "casino_program": {
                "active_game": casino.get("active_game", "poker"),
                "block_title": current_room,
                "next_block_title": next_room,
                "hook": casino_block.get("viewer_hook"),
                "next_hook": next_block.get("viewer_hook"),
                "rounds_remaining": remaining_rounds,
                "responsible_label": casino.get("responsible_label"),
            },
            "show_clock": {
                "current_room": current_room,
                "current_game": casino.get("active_game", "poker"),
                "current_hook": casino_block.get("viewer_hook"),
                "next_room": next_room,
                "next_game": next_block.get("active_game"),
                "next_hook": next_block.get("viewer_hook"),
                "rounds_remaining": remaining_rounds,
                "short_room_copy": room_copy,
            },
            "season_summary": summary,
            "players": [
                {"id": player["id"], "name": player["name"], "bio": player["profile"]["persona"]}
                for player in state["players"]
            ],
            "tech_stack": "Local-first Python rules engine, Ollama AI players, Qt control room, and an OBS browser overlay.",
        }

    def close(self):
        self._closing = True
        if self.voice_service:
            self.voice_service.close()
        if self._server:
            self._server.shutdown()
            self._server.server_close()
        if self._thread:
            self._thread.join(timeout=2)
