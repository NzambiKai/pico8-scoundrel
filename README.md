# pico8-scoundrel

A PICO-8 version of Scoundrel, the solo dungeon-crawler card game. You clear a dungeon of playing cards: drink potions, equip weapons, and fight monsters until you escape or die.

Play it in a browser at <https://nzambikai.github.io/pico8-scoundrel/>. The page is the PICO-8 web export. Click the cart to start. On a phone, the export's touch controls are the same buttons listed below.

## Rules

The dungeon is 44 cards. Hearts and diamonds are 2–10. Clubs and spades are 2 through ace. An ace is 14, a king 13, a queen 12, a jack 11. You start at 20 health, and health never goes above 20.

- **Monsters** are spades and clubs. The rank is the damage.
- **Potions** are hearts. One potion in a room heals its rank, up to 20. A second potion in that same room is discarded and heals nothing.
- **Weapons** are diamonds. Equipping one discards the weapon you were holding and every monster stacked on it. The weapon's rank never changes. Used in a fight, it blocks that rank: you take `max(0, monster − rank)`. The slain monster is stacked on the weapon. A fresh weapon can fight any monster. After a kill, it can only fight a monster whose rank is less than or equal to the last monster on the stack. If the monster is stronger than that, the weapon stays equipped and you fight barehanded. Barehanded is always allowed, and it does not change the weapon or the stack.
- Cards come in **rooms of 4**. You play until one card is left, and that card stays in its slot while the empty slots refill. If the dungeon cannot fill four cards, you resolve every card that is left. That room cannot be avoided.
- **Avoid** is only for a fresh room of four, and never two rooms in a row. The four cards go on the bottom of the dungeon, slot 1 first, so that card is drawn first when you reach them again.
- The run ends at 0 health. The killing blow can take you below 0. That monster is not part of the penalty. A barehanded kill is discarded. A weapon kill stays on the weapon.
- **Escape:** the score is your health. If that health is 20 and the last card you resolved was a potion, the potion's full rank is added.
- **Death,** including giving up: the score is your health minus the ranks of the monsters still face-down in the dungeon.

## Controls

These are the PICO-8 buttons. On a keyboard, the arrows move, **X** (also V or M) confirms, and **Z** (also C or N) is the O button.

- **Left / Right** move between the cards in the room. In a fight they swap between the weapon and the barehanded card, when the weapon can be used. A weapon that cannot fight that monster is shown dim, and the barehanded card is the only choice. The barehanded card stays beside the weapon. Outside a fight it is only the grey outline of an empty slot. In a fight it is the full card marked 0, with a yellow outline when it is the choice. The health pips a selected blow would take sweep yellow from the right, then repeat. The empty health track is the same grey as the card slots, which stay drawn under the cards. A killing blow flashes the remaining pips yellow. A highlighted potion sweeps the empty pips it would fill in green. A wasted potion sweeps nothing. When health actually changes, the bar steps pip by pip to the new value. A word under the highlighted room card says what **X** will do: equip, drink, attack, or waste. On how to play, left and right change the page.
- **X** takes the highlighted card (drink, equip, or aim a monster), strikes in a fight, or skips an animation that is still playing. On the title it opens how to play. After the run it returns to the title.
- **O** backs out of a monster before the blow. On the title it starts a run. On how to play it goes back to the title. After the run it starts another.
- **Down**, while you are choosing a card, moves to the skip and give-up icons. It does nothing during a fight. **Left / Right** switches between the icons, **Up** returns to the cards, and **X** presses the highlighted one. Skip avoids the room when that is allowed. Give up ends the run and opens the result.
- Those two icons can also be clicked. Skip is on the left, give up on the right. They are only on the play screen.

The cart opens on a title. How to play is four pictures: a monster's damage, one potion in a room, a weapon that can only fight at or under its last kill, and skipping a room once. A finished run shows a big game over or victory heading, the score, and the best score. The best score is kept in the cart's save data. Short, quiet sounds mark a dealt card, a drink, a wasted potion, a weapon, a hit, a kill, a skip, a menu move, and the end of a run.

## Run it in PICO-8

Keep `card_dungeon.p8` and the `card_dungeon` folder side by side. The cart is the sprites and sound effects plus `#include card_dungeon/card_dungeon.lua`, so the folder has to stay next to the cart. Load `card_dungeon.p8` and run it.

`web/` is a build output: the HTML export from PICO-8 (`index.html`, `index.js`, and `card_dungeon.p8.png`). After a code change, re-export that folder from PICO-8. Do not edit it by hand.

## Layout

```
card_dungeon.p8                 cart: sprites and the include
card_dungeon/card_dungeon.lua   game code
web/                            PICO-8 web export
```

Another game can use the same shape: `<game>.p8`, `<game>/<game>.lua`, and `web/`.
