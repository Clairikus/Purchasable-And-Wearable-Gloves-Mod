# Purchasable & Wearable Gloves

A GTA VI story mod that puts gloves in the clothing stores. Buy them at the counter in the game's
own store menu, then pick them in your wardrobe under **Accessories > Gloves**, like any other
piece of clothing. Works for both Jason and Lucia.

<!-- IMAGE 1 (main picture): save as docs/images/main.jpg, then replace this line with:
![Gloves in the wardrobe](docs/images/main.jpg) -->

- **74 pairs in 125 colours:** work gloves, tactical gloves, sports gloves, dress gloves, hand
  wraps and more.
- **Every store sells its own kind.** Cheap work gloves at the thrift store, dress gloves at the
  designer store.
- **The game's own menus.** Names, prices, trying on and buying all work as they do for other
  clothes, on keyboard and controller.
- **Own as many as you like.** Everything you buy shows in the wardrobe.
- **Saved with your story.** Each playthrough has its own gloves, just like normal clothes.

## What you need

| | |
|---|---|
| Game | GTA VI, build 1.0.2.1 |
| Mod loader | [VISE](https://github.com/letilav0/VISE) **(VERSION TO FILL IN: the first release with this mod's VISE changes)** |
| Tested with | the VODKA runner |

On an older VISE the mod still loads, but it may use a plain list of its own instead of the game's
store menu, and gloves can be missing from the wardrobe.

## Install

1. Install or update VISE.
2. Download `purchasable_gloves.luau` from this page's **Releases**, or from the `scripts` folder.
3. Put it in the `scripts` folder VISE uses. For VODKA that is `%LOCALAPPDATA%\VODKA\scripts\`.
4. Start the game and load your story.

It's a good idea to back up your saves first, as with any mod.

To check that it loaded, open `vise.log` (next to the `scripts` folder) and look for a line that
starts with `purchasable_gloves: loaded; 125 gloves`.

**To uninstall,** delete `purchasable_gloves.luau` from the `scripts` folder.

## Buying gloves

<!-- IMAGE 2: save as docs/images/store.jpg, then replace this line with:
![Buying gloves in a store](docs/images/store.jpg) -->

Walk up to the counter in a clothing store and use the **BUY GLOVES** prompt. The store menu opens
on the gloves that store sells.

| Store type | Examples | Gloves |
|---|---|---|
| Thrift | Bargain World, Dr Froogal, Hamlet Thrift, Aline's | work, disposable, rubber, heat-resistant |
| Street | Slinger, This / That, Mid, Suburban, A1 Fashions | tactical, hand wraps, novelty |
| Sports | Alpha Sports, Endzone, Eris | sports gloves, hand wraps |
| Designer | Ferruccio Tucci, Nola, Miller & Sons | dress gloves |

Souvenir and swimwear shops don't sell gloves. Every pair, with its price and stores, is in
[docs/gloves-list.md](docs/gloves-list.md).

**Behave in the store.** If you're wanted, start shooting or hurt the staff, that store won't sell
you gloves for about five minutes.

**Jason and Lucia have their own gloves.** Most pairs are cut for one of them, so each is only
offered what fits. That's why their lists aren't the same length.

## Wearing gloves

<!-- IMAGE 3: save as docs/images/wardrobe.jpg, then replace this line with:
![The Gloves section in the wardrobe](docs/images/wardrobe.jpg) -->

Open a wardrobe or a store's changing room and go to **Accessories > Gloves**. All the pairs you own
for that character are there. Pick one to wear it.

## Good to know

- **Only this game build.** The menus are offered on GTA VI 1.0.2.1 only. After a game update, wait
  for VISE to support the new build.
- **Glove names** are made up from the kind and a number (*Work Gloves 3*), because the game has no
  names for them. Some have a plain grey box instead of a picture in the menu.
- **The prompt needs staff.** It's placed at the cashier. In a store where the mod finds no staff,
  there's no prompt.
- **The wardrobe can say nothing is equipped while you're wearing gloves.** This can happen with a pair
  you tried on and then bought in a store. Nothing is lost. Put on a different pair in the wardrobe, then
  take it off.
- **New stories start with no gloves.** The mod looks for the start of the story to do this. If gloves
  ever carry over into a new game, please report it.

## Something wrong?

Open an issue and add your `vise.log`, the store you were in, and whether you were playing as Jason
or Lucia.

## Files

```
scripts/purchasable_gloves.luau    the mod, the only file you need
docs/gloves-list.md                every pair, its price and the stores that sell it
docs/images/                       pictures for this page
tools/                             scripts that build the glove table and lists
```

## Credits

- Made by Clairikus. Also see [Sleep In Your Car](https://github.com/Clairikus/Sleep-In-Vehicle-).
- [VISE](https://github.com/letilav0/VISE) by letilav0.
- Glove data: the wardrobe dumps from
  [kerosene-protagonist-extra](https://github.com/jhonboy123/kerosene-protagonist-extra) (MIT).
- Store positions: the [libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) GTA 6
  map, fitted to game coordinates with places from [gtadb.org](https://gtadb.org) (CC BY 4.0).
