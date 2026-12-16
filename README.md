# Purchasable & Wearable Gloves Mod

A [VISE](https://github.com/letilav0/VISE) Luau mod for GTA VI. It lets you buy any of the game's gloves
(74 pairs in 125 colours) in clothing stores, and put them on or take them off at your wardrobe.

## How it works

- **In a store:** the game's own **Y** prompt shows **BROWSE GLOVES**. It opens the game's list
  menu: pick a kind, then a pair. The highlighted pair goes on your character so you can see
  it before you buy, and your own gloves come back if you leave without buying. Each lead is only offered the pairs cut for their hands
  (gloves made for the other body leave the hands invisible). Buying a pair takes the price from your wallet and puts the
  gloves on. Pairs you own say *Owned*, and the pair you have on says *Wearing*.
- **Anywhere, on foot:** hold **K** (keyboard) or **d-pad left** (controller) for a second to
  take your gloves off, and again to put the last pair back on. The button shows bottom right
  while held, with a pink ring that fills, as in Sleep In Car.
  Nothing happens while the weapon wheel is open (Tab / LB), and the button only shows after
  you've held it a moment. With earbuds or headphones on, d-pad left opens the game's radio, so the hold only works with
  **K** then.
- **At your wardrobe:** **CHANGE GLOVES** lists the gloves you own, plus **Take Off Gloves**.
- **Saving:** what you own and wear goes into your story save. If the game re-dresses Jason or
  Lucia (a wardrobe change, a mission, a cutscene), the mod puts the gloves back on; if the
  game keeps taking them off (the wardrobe screen is open), it tries again every 20 seconds.
- **Gloves with each outfit:** the mod remembers which gloves go with each outfit (every piece
  but the gloves). Put gloves on, or take them off, while wearing an outfit, and the next time
  you pick that outfit in the game's wardrobe the same gloves come back with it. An outfit the
  mod hasn't seen keeps the gloves you have on. Up to 60 outfits per lead, kept in the save
  entry. The gloves still don't show in the game's own outfit list: that list only holds
  clothes in the game's inventory, which VISE can't write to safely.

VISE can't add rows to the game's own store or wardrobe menus, so the gloves get a menu of their
own, built from the game's list menu, prompt and font.

### Which store sells what

| Stores | Gloves |
|---|---|
| Thrift (Bargain World, Dr Froogal, Hamlet Thrift, Aline's, ...) | work, disposable, rubber, heat-resistant |
| Street (Slinger, This / That, Mid, Suburban, A1 Fashions, ...) | tactical, hand wraps, novelty |
| Sports (Alpha Sports, Endzone, Eris) | sports gloves, hand wraps |
| Designer (Ferruccio Tucci, Nola, Miller & Sons, ...) | dress gloves |

Souvenir and swimwear shops don't sell gloves. Every pair, price and store is in
[docs/gloves-list.md](docs/gloves-list.md). Buying pays with cash, or with the bank when the
wallet is short.

### Where the prompt is

The mod knows all 63 of those stores by the middle of the building, worked out from the
[libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) GTA 6 map and checked
against 10 known positions (within about 10 m). Once you are inside (the game puts you in an
interior), the mod looks round you for the store's staff (the game's clothing shopkeeper models)
and puts the prompt on the counter in front of the cashiers: the staff member with most
colleagues near them, between them and the nearest one. A store with none of those models uses
any other service staff it finds (not security). A store where it finds no staff has no prompt.

To pin it somewhere else instead, such as next to a store's hats, stand at the hats and press **End** (keyboard) or hold **LB**
and press **d-pad up** (controller). Pick **Gloves Next To Hats** from the list that opens. The
same list has **Put Wardrobe Here** for your safehouse wardrobe, which the wardrobe menu needs,
and **Remove Spot Here**. Pinned spots are kept in `<scripts>\.data\purchasable_gloves.json`.

## Requirements

- GTA VI build 1.0.2.1 with a runner that loads VISE (tested with VODKA)
- VISE 0.5.2 or later, with `enable_luau_watch = true` in `vise.ini`. The profile needs
  `hooks.outfit_collections`, `hooks.model_outfits`, `hooks.outfit_items` and `hooks.text_labels`.
  `profiles/1.0.2.1.json` has all four.

## Install

Copy `scripts\purchasable_gloves.luau` into your runner's `scripts` folder (the one VISE watches).
`vise.log` should then show `purchasable_gloves: loaded; 125 gloves, ...`.

## Not tested yet

- **Fit:** each pair is worn by either men or women in the game's data, never both, and the mod
  offers Jason the men's and Lucia the women's (the *Fits* column in the list). 5 colours are only
  worn by story characters, so they are offered to both.
- **Counter:** checked in Mid, Ocean Beach only. `vise.log` says `cashier found in <store>` for
  each store, with `not shopkeeper models` when it fell back to other staff.
- **Names:** the game's data has no names for gloves, so they are named by kind and number
  (*Work Gloves 3B*).
- **Store positions:** the 63 store positions are approximate.

## Credits

- Glove data: the wardrobe dumps from
  [kerosene-protagonist-extra](https://github.com/jhonboy123/kerosene-protagonist-extra) (MIT),
  read by `tools/make_gloves_data.py`.
- Store positions: the [libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) GTA 6 map,
  fitted to game coordinates with places from [gtadb.org](https://gtadb.org) (CC BY 4.0), as shipped in MKTrainerVI.
