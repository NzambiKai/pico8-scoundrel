# pico8-scoundrel

A PICO-8 version of Scoundrel, the solo dungeon-crawler card game. You clear a dungeon of playing cards: drink potions, equip weapons, and fight monsters until you escape or die.

Play it in a browser at <https://nzambikai.github.io/pico8-scoundrel/>. The page embeds the game and offers the cart and a zip of the web build, both free. Click the cart to start. On a phone, the player's touch controls are the same buttons listed below. The same player also stands on its own at <https://nzambikai.github.io/pico8-scoundrel/play/>.

## Rules

The dungeon is 44 cards. Hearts and diamonds are 2–10. Clubs and spades are 2 through ace. An ace is 14, a king 13, a queen 12, a jack 11. You start at 20 health, and health never goes above 20.

- **Monsters** are spades and clubs. The rank is the damage.
- **Potions** are hearts. One potion in a room heals its rank, up to 20. A second potion in that same room is discarded and heals nothing.
- **Weapons** are diamonds. Equipping one discards the weapon you were holding and every monster stacked on it. The weapon's rank never changes. Used in a fight, it blocks that rank: you take `max(0, monster − rank)`. The slain monster is stacked on the weapon. A fresh weapon can fight any monster. After a kill, it can only fight a monster whose rank is less than or equal to the last monster on the stack. If the monster is stronger than that, the weapon stays equipped and you fight barehanded. Barehanded is always allowed, and it does not change the weapon or the stack.
- Cards come in **rooms of 4**. You play until one card is left, and that card stays in its slot while the empty slots refill. If the dungeon cannot fill four cards, you resolve every card that is left. That room cannot be avoided.
- **Avoid** is only for a fresh room of four, and never two rooms in a row. The four cards go on the bottom of the dungeon, slot 1 first, so that card is drawn first when you reach them again.
- The run ends at 0 health. The killing blow can take you below 0. A barehanded kill is discarded. A weapon kill stays on the weapon.
- Clearing the dungeon is a win. Giving up ends the run. Cards still face up in the room stay there.

## Controls

These are the PICO-8 buttons. On a keyboard, the arrows move. **X** (also V or M, the ❎ button) confirms. **Z** (also C or N, the 🅾️ button) goes back.

- **Left / Right** move between the cards in the room. In a fight they swap between the weapon and the barehanded card, when the weapon can be used. A weapon that cannot fight that monster is shown dim, and the barehanded card is the only choice. The barehanded card stays beside the weapon. Outside a fight it is only the grey outline of an empty slot. In a fight it is the full card marked 0, with a yellow outline when it is the choice. The health pips a selected blow would take sweep yellow from the right, then repeat. The empty health track is the same grey as the card slots, which stay drawn under the cards. A killing blow flashes the remaining pips yellow. A highlighted potion sweeps the empty pips it would fill in green. A wasted potion sweeps nothing. When health actually changes, the bar steps pip by pip to the new value. A word under the highlighted room card says what **X** will do: equip, drink, attack, or waste. On how to play, left and right change the page.
- **X** confirms. On the title it starts a run. On how to play it turns to the next page, and on the last page it starts a run. In play it takes the highlighted card (drink, equip, or aim a monster), strikes in a fight, presses the highlighted skip or give-up icon, or skips an animation that is still playing. After the run it starts another.
- **Z** goes back. On the title it opens how to play. On how to play it goes back a page, and from the first page it returns to the title. In a fight it backs out before the blow. After the run it returns to the title.
- **Down**, while you are choosing a card, moves to the skip and give-up icons. It does nothing during a fight. **Left / Right** switches between the icons, **Up** returns to the cards, and **X** presses the highlighted one. Skip avoids the room when that is allowed. Give up ends the run and opens the result.
- Those two icons can also be clicked. Skip is on the left, give up on the right. They are only on the play screen.

The cart opens on a title. How to play is seven short animated pages, one rule each: a room of 4 where 3 are played and the last one stays, a monster hitting for its full value, a weapon blocking its value, a weapon only fighting up to its last kill, one potion healing per room, skipping a room but never two in a row, and clearing the whole dungeon alive. The last page only shows the dungeon pile running out, so the victory screen stays a surprise for a real win. Each page loops its demo on the same health bar, cards and sounds as play. A finished run shows a big game over or victory heading. Short, quiet sounds mark a dealt card, a drink, a wasted potion, a weapon, a hit, a kill, a skip, a menu move, and the end of a run.

## Run it in PICO-8

Keep `card_dungeon.p8` and the `card_dungeon` folder side by side. The cart is the sprites and sound effects plus `#include card_dungeon/card_dungeon.lua`, so the folder has to stay next to the cart. Load `card_dungeon.p8` and run it.

`web/index.html` is the landing page. `web/play/` is the PICO-8 web export (`index.html`, `index.js`, and `card_dungeon.p8.png`). After a code change, re-export from `web/play/`:

```
pico8 card_dungeon.p8.png -export index.html
```

Then refresh `web/scoundrel-web.zip` from those three files. Do not edit the export by hand, and do not replace the landing page with it.

## Layout

```
card_dungeon.p8                 cart: sprites and the include
card_dungeon/card_dungeon.lua   game code
web/index.html                  landing page
web/og.png                      link preview image
web/shots/                      title and room screenshots
web/play/                       PICO-8 web export
web/scoundrel-web.zip           offline copy of the export
```

Another game can use the same shape: `<game>.p8`, `<game>/<game>.lua`, and `web/`.
