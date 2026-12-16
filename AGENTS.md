# Agent notes

Game code is PICO-8 Lua in `card_dungeon/card_dungeon.lua`. `card_dungeon.p8` includes that file and holds the sprites. The same shape fits a later `pico8-<game>` repo: `<game>.p8`, `<game>/<game>.lua`, and `web/`.

## PICO-8 limits

- Stay inside the 8192-token limit.
- The source is lowercase only.
- Stay in the PICO-8 Lua subset: fixed-point numbers and the PICO-8 standard library. Do not add Lua that PICO-8 will not run.

## Where code goes

Follow the file header. `g` and the `act_*` functions are the rules and state. Drawing and input read `g` and call those functions. They do not own the rules. Keep that split.

`scene` is `title`, `howto`, `play`, or `over`. Each scene has its own update and draw. `g.phase` stays `play`, `fight`, `win`, or `dead`, and only the play and over scenes read it. The rules do not read `scene`. How to play is the `howto` table. Each page has a `tip` (one or two short lines), a `demo(t)` that draws frame `t` of a `demo_len` loop, and `sfx` frame and sound pairs that the update plays. The demos only use example cards and never touch `g`. They never show the victory banner, sparks, or win sound, which only a real win plays. The play scene draws the room, weapon, and barehanded slot outlines under the cards, a short action word under the highlighted room card, and keeps the barehanded card beside the weapon. `hp_show` is display health. The draw layer steps it toward `g.hp`. A fight or a highlighted potion previews that change on the bar. A killing blow flashes the remaining pips. The rules do not read `hp_show`. Sound is `sfx(snd.*)` from input and animation. The rules do not play it. The patterns are in the cart `__sfx__` section. There is no music.

Do not edit the `__gfx__` data in the `.p8` by hand unless asked.

## `web/`

`web/index.html` is the landing page. It is written by hand. Do not replace it with a PICO-8 export.

`web/play/` is the generated export (`index.html`, `index.js`, `card_dungeon.p8.png`). Never hand-edit those files. From `web/play/`, re-export with:

```
pico8 card_dungeon.p8.png -export index.html
```

Then refresh `web/scoundrel-web.zip` from those three files so the download matches the player.

Agents cannot run PICO-8 and cannot re-export. After a change to the cart or the Lua, say in the pull request that `web/play/` needs a re-export. The owner's assistant does that export.

## The PICO-8 binary

PICO-8 is proprietary. Never commit the binary, `pico8`, `pico8_dyn`, a `pico-8/` folder, or a zip of it.

## Rules tests

The cart rules can be checked without PICO-8. From the repo root:

```
lua5.4 tests/rules_test.lua
```

`lua` works too when it is Lua 5.2 or newer. The script stubs the PICO-8 API, loads `card_dungeon/card_dungeon.lua`, and checks the weapon rule, how a run ends, and that random games keep all 44 cards. It is not part of the cart and costs no tokens.

## Changes

Changes go through pull requests. The owner squash-merges them.

If a change needs a refactor, flag it before doing it, and wait.

This is a public repo. Do not commit secrets, tokens, local or private IP addresses, or machine paths.
