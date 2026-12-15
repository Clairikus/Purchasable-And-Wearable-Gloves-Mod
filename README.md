# Purchasable & Wearable Gloves Mod

A [VISE](https://github.com/letilav0/VISE) Luau mod for GTA VI. It lets you buy any of the game's gloves
(74 pairs in 125 colours) in clothing stores, and put them on or take them off at your wardrobe.

## How it works

- **In a store:** the game's own **Y** prompt shows **BROWSE GLOVES**. It opens the game's list
  menu: pick a kind, then a pair. Buying a pair takes the price from your wallet and puts the
  gloves on. Pairs you own say *Owned*, and the pair you have on says *Wearing*.
- **At your wardrobe:** **CHANGE GLOVES** lists the gloves you own, plus **Take Off Gloves**.
- **Saving:** what you own and wear goes into your story save. If the game re-dresses Jason or
  Lucia (a wardrobe change, a mission, a cutscene), the mod puts the gloves back on.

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
against 10 known positions (within about 10 m). Walk in and the prompt appears where you are
standing.

To move it next to a store's hats, stand at the hats and press **End** (keyboard) or hold **LB**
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

- **Fit:** 36 of the 125 colours are pairs Jason or Lucia wear somewhere in the game, so they fit
  (the *Fits* column in the list). The rest come from other characters. If a pair doesn't stay on,
  the mod says "These don't fit." and stops trying.
- **Names:** the game's data has no names for gloves, so they are named by kind and number
  (*Work Gloves 3B*).
- **Store positions:** the 63 store positions are approximate.

## Credits

- Glove data: the wardrobe dumps from
  [kerosene-protagonist-extra](https://github.com/jhonboy123/kerosene-protagonist-extra) (MIT),
  read by `tools/make_gloves_data.py`.
- Store positions: the [libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) GTA 6 map,
  fitted to game coordinates with places from [gtadb.org](https://gtadb.org) (CC BY 4.0), as shipped in MKTrainerVI.
