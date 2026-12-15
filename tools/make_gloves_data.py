"""Builds the GLOVES table for scripts/purchasable_gloves.luau.

Reads the wardrobe dumps from the MIT-licensed Kerosene fork
(github.com/jhonboy123/kerosene-protagonist-extra, data/wardrobe-models.tsv and
data/wardrobe-assets.tsv), finds every item whose garment type starts with
"gloves", and for each colour (variant) picks one ped model and outfit that
wears it, so the game can be asked to load it. Models of the two leads come
first, then story characters, then the rest.

Usage:
  py tools/make_gloves_data.py wardrobe-models.tsv wardrobe-assets.tsv > gloves_rows.luau

Paste the rows between the GLOVES markers in the script.
"""

import collections
import re
import sys

LUCIA, JASON = "player_story000_00", "player_story000_01"
# The order kinds appear in, in the stores and the wardrobe.
ORDER = ["work", "disposable", "chemical", "heatresistant", "casual", "tactical", "wrap", "novelty", "sports"]


def main(paths):
    kind = {}  # item hash -> glove kind
    sources = collections.defaultdict(list)  # (variant, item) -> [(model, outfit)]
    # The dumps list each outfit by its own id; the game is asked for it by the
    # id its "T ... alias" row points to (VISE::_REQUEST_MODEL_OUTFIT refuses the other).
    alias = {}  # (model, outfit id) -> id to ask for
    files = [[line.rstrip("\n").split("\t") for line in open(p, encoding="utf-8")] for p in paths]
    for rows in files:
        for p in rows:
            if p[0] == "I" and p[-1].startswith("gloves"):
                kind[p[1]] = p[-1][len("gloves"):]
    for rows in files:
        model = None
        for p in rows:
            if p[0] == "M":
                model = p[1]
            elif p[0] == "T" and len(p) >= 4 and p[3] == "alias":
                alias[(model, p[1])] = p[2]
            elif p[0] == "O" and len(p) >= 4:
                for piece in p[3].split(","):
                    if len(piece) == 16 and piece[8:] in kind:
                        key = (piece[:8], piece[8:])
                        if (model, p[1]) not in sources[key]:
                            sources[key].append((model, p[1]))

    def rank(mo):
        m = mo[0]
        return (0 if mo in alias else 1, 0 if m in (LUCIA, JASON) else 1 if m.startswith("cs_") else 2, mo)

    def body(item):
        # "M" / "F" / "MF": the bodies of every model that wears the item, by the
        # model's name (a_f_..., s_m_..., ..._f_01); "" when no name tells.
        out = set()
        for (v, i), mos in sources.items():
            if i == item:
                for m, _ in mos:
                    if m in (JASON, "cs_jason") or re.match(r"^[a-z]+_m_", m) or re.search(r"_m_\d+$", m):
                        out.add("M")
                    if m in (LUCIA, "cs_lucia") or re.match(r"^[a-z]+_f_", m) or re.search(r"_f_\d+$", m):
                        out.add("F")
        return "".join(sorted(out, reverse=True))

    def worn_by(item):
        who = set()
        for (v, i), mos in sources.items():
            if i == item:
                for m, _ in mos:
                    if m in (LUCIA, "cs_lucia"):
                        who.add("L")
                    elif m in (JASON, "cs_jason"):
                        who.add("J")
        return "".join(sorted(who))

    for k in ORDER:
        items = sorted({i for (_, i) in sources if kind[i] == k}, key=lambda i: (worn_by(i) == "", i))
        for n, item in enumerate(items, 1):
            variants = sorted(v for (v, i) in sources if i == item)
            for j, v in enumerate(variants):
                model, outfit = sorted(sources[(v, item)], key=rank)[0]
                outfit = alias.get((model, outfit), outfit)
                num = f"{n}{chr(65 + j)}" if len(variants) > 1 else f"{n}"
                print(
                    f'    {{ kind = "{k}", num = "{num}", variant = "{v.upper()}", item = "{item.upper()}", '
                    f'model = "{model}", outfit = 0x{outfit.upper()}, fits = "{worn_by(item)}", body = "{body(item)}" }},'
                )


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
