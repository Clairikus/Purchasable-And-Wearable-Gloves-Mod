# Purchasable & Wearable Gloves

Loads of people in GTA VI walk around wearing gloves, but Jason and Lucia can't buy any. This mod
fixes that. Walk up to the counter in a clothing store, buy a pair, and it goes in your wardrobe
with the rest of your clothes.

![Purchasable and Wearable Gloves banner, with work gloves in the wardrobe and Lucia wearing yellow gloves](docs/images/banner.jpg)

> **You need the latest VISE: 0.9.10 or newer.** It includes the changes this mod relies on, so
> [update VISE](https://github.com/letilav0/VISE/releases/latest) first. On older versions the store
> menu and the wardrobe won't work properly.

**[Download the mod](https://github.com/Clairikus/Purchasable-And-Wearable-Gloves-Mod/releases/latest)**

## What it does

- Adds **74 types of gloves**: work gloves, tactical gloves, sports gloves, dress gloves, hand wraps
  and more.
- **Different stores sell different gloves**, so it's worth shopping around.
- Uses the **game's own store menu and wardrobe**, on keyboard and controller.
- Gloves **save with your outfits**, like the rest of your clothes.
- What you own is **saved with your story**, so each playthrough has its own collection.
- There's no limit on how many pairs you can own.

## How many gloves are there?

| | Types of gloves |
|---|---|
| Jason | 45 |
| Lucia | 34 |
| **Total** | **74** |

Five of them fit both, which is why the total isn't 79. The rest are modelled for either a man's or
a woman's hands, so the store only shows you the ones that fit whoever you're playing as.

## Which store sells what?

| Kind of store | What you'll find | Where |
|---|---|---|
| Thrift | Work, disposable, rubber and heat-resistant gloves | Bargain World, Dr Froogal, Hamlet Thrift, Aline's Thrift Store |
| Street | Tactical gloves, hand wraps and novelty gloves | Slinger, This / That, Mid, Suburban, A1 Fashions |
| Sports | Sports gloves and hand wraps | Alpha Sports, Endzone, Eris |
| Designer | Dress gloves | Ferruccio Tucci, Nola, Miller & Sons |

Thrift stores are cheap and designer stores really aren't. Souvenir and swimwear shops don't sell
gloves. The full list with prices is in [docs/gloves-list.md](docs/gloves-list.md).

## Buying gloves

![Jason at the Alpha Sports counter with the BUY GLOVES prompt](docs/images/store.jpg)

Go to the counter and use the **BUY GLOVES** prompt. You can try pairs on before you pay, same as any
other clothes.

Behave yourself in there, though. If you're wanted, start shooting or hurt the staff, that store
won't sell you gloves for about five minutes.

## Wearing them

![The Gloves section in Jason's wardrobe](docs/images/wardrobe.jpg)

Open your wardrobe, or a changing room in a store, and go to **Accessories > Gloves**. Pick a pair to
put it on, and pick it again to take it off.

To keep gloves with an outfit, put them on and save the outfit in the wardrobe like you normally
would. Wear that outfit again and the gloves come with it. An outfit saved without gloves takes them
off.

![A close-up of a pair of work gloves in the wardrobe](docs/images/close-up.jpg)

## How to install

You need GTA VI build **1.0.2.1** and the [VISE](https://github.com/letilav0/VISE) mod loader,
version **0.9.10 or newer**. I made this with the VODKA runner.

1. **Back up your saves.** Always worth doing before you add a mod.
2. **Install or update VISE** by following the steps on its
   [release page](https://github.com/letilav0/VISE/releases/latest).
3. **Download the mod.** Get `PurchasableWearableGloves-v1.0.zip` from the
   [latest release](https://github.com/Clairikus/Purchasable-And-Wearable-Gloves-Mod/releases/latest) and unzip it.
4. **Copy the `scripts` folder from the zip into your runner's folder.** For VODKA, press `Win + R`,
   paste `%LOCALAPPDATA%\VODKA` and press Enter. If Windows asks about merging folders, say yes.
5. **Start the game**, load your story and go to a clothing store.

**Not sure it's working?** Open `vise.log` in the folder above `scripts` and search for
`purchasable_gloves: loaded`. If that line is there, the mod is running.

**To uninstall,** delete `purchasable_gloves.luau` from the `scripts` folder.

## Known issues

- **The wardrobe can say you're not wearing gloves when you are.** This can happen with a pair you
  tried on and then bought. You haven't lost anything. Put on a different pair in the wardrobe, then
  take it off.
- **Some gloves have a grey box instead of a picture** in the menu. They still work.
- **The names are pretty basic**, like *Work Gloves 13*. The game doesn't have names for them, so the
  mod makes them up.
- **You only get one colour of each type for now**, even though the game has more for some of them.
- **No staff, no gloves.** If the mod can't find anyone working in a store, the prompt won't show.
- **Game updates can break it.** If the game updates, wait for VISE to support the new version.

## Found a bug?

Open an [issue](https://github.com/Clairikus/Purchasable-And-Wearable-Gloves-Mod/issues) and tell me
which store you were in and whether you were playing as Jason or Lucia. Please attach your `vise.log`
too, because it helps a lot.

You can also DM me at my Discord/Fluxer @Clairikus if you want to request stuff for the mod or ask general questions that aren't answered here.

## Credits

- Made by Clairikus. I also made [Sleep In Your Car](https://github.com/Clairikus/Sleep-In-Vehicle-).
- [VISE](https://github.com/letilav0/VISE) by letilav0.
- Glove data from [kerosene-protagonist-extra](https://github.com/jhonboy123/kerosene-protagonist-extra)
  by jhonboy123 (MIT).
- Store locations from the [libertycity.net](https://libertycity.net/map/gta6/clothing-stores/) map and
  [gtadb.org](https://gtadb.org) (CC BY 4.0).
