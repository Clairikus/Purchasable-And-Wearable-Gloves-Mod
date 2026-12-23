"""Builds the download for GitHub Releases and mod sites.

    python tools/make_release.py 2.0 --vise 0.9.9

Writes dist/PurchasableWearableGloves-v2.0.zip (the scripts folder plus a
README.txt) and dist/mod-page.txt, the description for a mod site.
--vise is the first VISE release with this mod's changes in it.
"""
import argparse
import hashlib
import pathlib
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
REPO = "https://github.com/Clairikus/Purchasable-And-Wearable-Gloves-Mod"

INSTALL = """\
1. Install or update VISE (https://github.com/letilav0/VISE). You need {vise} or newer.
2. Copy the "scripts" folder from this download into your runner's folder.
   For VODKA that is %LOCALAPPDATA%\\VODKA.
3. Start the game and load your story. Back up your saves first, as with any mod.

To uninstall, delete purchasable_gloves.luau from the scripts folder."""

ABOUT = """\
Puts gloves in GTA VI's clothing stores. Buy them at the counter in the game's own store menu,
then pick them in your wardrobe under Accessories > Gloves. Works for both Jason and Lucia.

- 74 types of gloves (45 for Jason, 34 for Lucia, 5 of them fit both)
- Each kind of store sells its own gloves
- Uses the game's own menus, on keyboard and controller
- Saves with your outfits and your story, with no limit on how many you own
- Rob or shoot up a store and it won't sell you gloves for a while"""

KNOWN = """\
- For GTA VI build 1.0.2.1 only.
- Glove names are made up (Work Gloves 3), because the game has none. Some have no picture.
- The wardrobe can say nothing is equipped while you're wearing a pair you tried on and then
  bought. Put on a different pair in the wardrobe, then take it off.
- A store where the mod finds no staff has no BUY GLOVES prompt."""

CREDITS = """\
Made by Clairikus. VISE by letilav0.
Glove data: kerosene-protagonist-extra by jhonboy123 (MIT).
Store positions: libertycity.net and gtadb.org (CC BY 4.0)."""


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("version")
    ap.add_argument("--vise", required=True, help="first VISE version that works")
    a = ap.parse_args()
    parts = [("", ABOUT), ("INSTALL", INSTALL.format(vise=a.vise)), ("GOOD TO KNOW", KNOWN),
             ("HELP", f"Report a problem at {REPO}/issues and add your vise.log."), ("CREDITS", CREDITS)]
    text = f"Purchasable & Wearable Gloves v{a.version}\n\n"
    text += "\n\n".join((f"{h}\n\n" if h else "") + t for h, t in parts) + "\n"
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    out = dist / f"PurchasableWearableGloves-v{a.version}.zip"
    script = (ROOT / "scripts" / "purchasable_gloves.luau").read_bytes()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("scripts/purchasable_gloves.luau", script)
        z.writestr("README.txt", text.replace("\n", "\r\n"))
    (dist / "mod-page.txt").write_text(text, encoding="utf-8")
    print(out, out.stat().st_size, "bytes; script sha256", hashlib.sha256(script).hexdigest())


if __name__ == "__main__":
    main()
