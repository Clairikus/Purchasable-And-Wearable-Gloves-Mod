# Purchasable & Wearable Gloves

A [VISE](https://github.com/letilav0/VISE) Luau mod for GTA VI that lets you buy the game's gloves
in clothing stores and wear them: 74 pairs in 125 colours, sold by store type, saved with your
outfits, and taken off or put back on with one held button.

> **Early version.** With stock VISE, the game's own store and wardrobe menus can't take new
> rows, so the gloves have a menu of their own (built from the game's list menu, prompt and
> font). Version 2 adds the game's own wardrobe through a fork of VISE: see below.

## Version 2: gloves in the game's wardrobe

With the **VISE NativeUI fork** (0.8.0-nativeui or later), every pair you own is put into the
game's own wardrobe: **Wardrobe > Accessories**, in a **Gloves** section of its own. You choose
gloves there like any other piece, and there are no keys at all (no hold button, no End list,
no CHANGE GLOVES prompt). Buying is the same as before: **BROWSE GLOVES** at the store counter.

> **Status: in-game Gloves section not yet confirmed.** The fork's natives and this mod have
> only been checked offline. Back up your saves before trying it
> (`%APPDATA%\app.skuza.vodka\data\<id>\saves`): the game may write the gloves into your save.

How it works, in short: when the game is loaded (and again after loading a save, switching lead
or buying a pair), the mod asks the fork to give each owned glove an item record copied from a
watch you own, to add a Gloves section under Accessories (or, on an older fork, to list the
gloves next to the watches), and to add the glove to your wardrobe. A pair only goes in the
wardrobe of the lead it fits. One line in `vise.log` says how it went:
`purchasable_gloves: wardrobe: N gloves in (Gloves section), 0 failed`. On a fork that has
`VISE::_ITEM_SET_NAME`, each glove also gets its name in the wardrobe ("Work Gloves 1").

Wearing: the glove's wardrobe item is copied from a watch, so on its own the game would dress
your character with the watch's model. A few times a second (only while you own gloves) the
mod reads the pieces your character has on; when a glove piece turns up that the mod didn't
put on, it puts the real pair of that glove on, the version 1 way, and when the glove piece
goes (taken off in the wardrobe) it forgets the pair. If the game keeps taking a pair off
straight away, the mod waits 20 seconds before trying again.

On stock VISE (0.8.0 or older), or if the fork's natives fail, the mod says so once in
`vise.log` and works exactly like version 1 (its own menu and the hold button).

Settings at the top of `purchasable_gloves.luau`:

| Setting | Default | What it does |
|---|---|---|
| `NATIVE_WARDROBE` | `true` | Use the game's wardrobe when the fork is there. `false` = always version 1. |
| `V2_KEEP_ON` | `false` | With the wardrobe, also keep putting gloves back on like version 1. |
| `TEST_FREE_GLOVE` | `false` | For testing: put one pair in the wardrobe for free (Jason: Work Gloves 1, Lucia: Work Gloves 3). |

### Install (version 2)

1. Install the VISE NativeUI fork, version 0.8.0-nativeui or later, over your VISE: run its
   bundle's `Install-VISE.cmd` (see the fork's `docs/NATIVEUI.md`, "Upgrading from VISE 0.8.0").
   It keeps your `vise.ini` and scripts. The fork works on GTA VI build 1.0.2.1 only.
2. Copy `scripts\purchasable_gloves.luau` into your runner's `scripts` folder, as below.
3. Start the game and load your story. A few seconds later `vise.log` should say
   `VISE NativeUI wardrobe natives found` and then `wardrobe: ... gloves in`.
4. Open your wardrobe: **Accessories > Gloves**.

## Install (version 1, stock VISE)

1. Install VISE 0.5.2 or later with a runner that loads it (tested with VODKA) on GTA VI build
   1.0.2.1. In `vise.ini`, `enable_luau_watch` must be `true` (the default).
2. Download this mod: the green **Code** button at the top of this page > **Download ZIP**.
   Unzip it anywhere.
3. Copy `scripts\purchasable_gloves.luau` into your runner's `scripts` folder, the one VISE
   watches (for VODKA: `%LOCALAPPDATA%\VODKA\scripts\`). Only that one file is needed.
4. Start the game, or keep playing if it's already running: VISE loads the script within a few
   seconds.
5. To check it loaded, open `vise.log` (next to the `scripts` folder). It should say
   `purchasable_gloves: loaded; 125 gloves, 63 known stores, ...`.

To uninstall, delete `purchasable_gloves.luau` from the `scripts` folder.

## How it works

### Buying gloves

Walk into a clothing store. A **BROWSE GLOVES** prompt appears on the counter in front of the
cashier, using the game's own prompt. Press it to open the gloves menu:

1. Pick a kind of glove, then scroll through the pairs.
2. The highlighted pair goes on your character so you can see it before you pay. Leave without
   buying and your own gloves come back.
3. Buy a pair and it's paid from your wallet (or your bank, if the wallet is short), and goes on.

Pairs you own say *Owned*, and the pair you have on says *Wearing*. Jason is only offered pairs
made for him and Lucia only pairs made for her, because the other lead's gloves leave the hands
invisible.

### Which store sells what

Every store sells the gloves that fit its type:

| Store type | Examples | Gloves |
|---|---|---|
| Thrift | Bargain World, Dr Froogal, Hamlet Thrift, Aline's | work, disposable, rubber, heat-resistant |
| Street | Slinger, This / That, Mid, Suburban, A1 Fashions | tactical, hand wraps, novelty |
| Sports | Alpha Sports, Endzone, Eris | sports gloves, hand wraps |
| Designer | Ferruccio Tucci, Nola, Miller & Sons | dress gloves |

Souvenir and swimwear shops don't sell gloves. Every pair, with its price and stores, is listed
in [docs/gloves-list.md](docs/gloves-list.md).

### Taking gloves off and on (version 1)

On foot, hold **K** (keyboard) or **d-pad left** (controller) to take your gloves off. Hold it
again to put them back on. After a short moment a button appears in the bottom right, with a
pink ring that fills as you hold.

- Nothing happens while the weapon wheel is open (Tab / LB).
- With earbuds or headphones on, d-pad left opens the game's radio, so on a controller the hold
  is ignored. **K** still works.

### How gloves are saved with outfits (version 1)

The game's wardrobe doesn't know about the mod's gloves, so the mod keeps its own record. It
recognises each outfit by every piece of clothing except the gloves.

- Put gloves on (or take them off) while wearing an outfit, and the mod remembers that for that
  outfit.
- When you switch to an outfit in the game's wardrobe, the mod puts on that outfit's gloves, or
  takes them off if it has none. Gloves from the outfit you had before are forgotten.
- Holding the button to take gloves off or put them back only affects the current outfit's
  gloves. It doesn't change what the outfit has saved.
- The mod remembers up to 60 outfits for each lead.

If the game re-dresses your character (a mission, a cutscene, the wardrobe), the mod puts the
gloves back on. What you own and wear is kept in your story save, so loading an older save gives
back what you had then.

### Moving the prompt (optional, version 1)

To put the store prompt somewhere else, such as next to a store's hats, stand there and press
**End** (keyboard) or hold **LB** and press **d-pad up** (controller), then pick **Gloves Next To
Hats**. The same list has **Put Wardrobe Here**, which adds a **CHANGE GLOVES** menu at your
safehouse wardrobe (the gloves you own, plus **Take Off Gloves**), and **Remove Spot Here**.

## Known limitations

- **Not in the game's own menus on stock VISE.** The gloves have their own menu, and they don't
  show in the game's wardrobe or saved outfit list. Version 2 with the VISE NativeUI fork puts
  them in the wardrobe, but that is not yet confirmed in game.
- **The counter is found by the staff.** The mod finds the cashier by the game's shopkeeper
  models. A store where it finds no staff has no prompt, rather than one in an odd place.
  `vise.log` says `cashier found in <store>` each time.
- **Store positions are approximate.** The 63 stores come from a community map and are accurate
  to about 10 m.
- **Names.** The game's data has no names for gloves, so they are named by kind and number
  (*Work Gloves 3B*).
- **Some pairs don't show on the leads.** A few pairs are only worn by other characters in the
  game. If a pair never appears on your hands, the mod refunds it and removes it from that
  lead's menu.
- **Controllers.** If VISE doesn't see your controller (for example a DualSense through Steam
  Input), the mod reads d-pad left through the game instead.

## Files

```
scripts/
  purchasable_gloves.luau    the mod (the only file you need)
docs/
  gloves-list.md             every pair, its price and the stores that sell it
tools/
  make_gloves_data.py        builds the glove table from the wardrobe data
  make_gloves_list.py        builds docs/gloves-list.md
  make_staff_list.py         builds the list of store staff models
```

Data the mod saves (pinned spots, and a fallback copy of what you own) is in
`scripts\.data\purchasable_gloves.json`. Delete it to start again.

## Credits

- Glove data: the wardrobe dumps from
  [kerosene-protagonist-extra](https://github.com/jhonboy123/kerosene-protagonist-extra) (MIT),
  read by `tools/make_gloves_data.py`.
- Store positions: the [libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) GTA 6
  map, fitted to game coordinates with places from [gtadb.org](https://gtadb.org) (CC BY 4.0).
- By Clairikus. Also see [Sleep In Your Car](https://github.com/Clairikus/Sleep-In-Vehicle-).
