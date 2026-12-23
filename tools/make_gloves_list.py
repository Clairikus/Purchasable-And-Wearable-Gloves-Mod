"""Writes docs/gloves-list.md from the GLOVES table and prices in the script."""
import math, re, sys
src = open("scripts/purchasable_gloves.luau", encoding="utf-8").read()
rows = re.findall(r'kind = "(\w+)", num = "(\w+)", variant = "(\w+)", item = "(\w+)", model = "[^"]+", outfit = 0x\w+, fits = "(\w*)", body = "(\w*)"', src)
names = dict(re.findall(r'(\w+) = "([^"]+ (?:Gloves|Wraps))"', src.split("local KIND_NAMES")[1].split("= {")[1].split("}")[0]))
base = {k: int(v) for k, v in re.findall(r'(\w+) = (\d+)', src.split("local BASE_PRICE")[1].split("= {")[1].split("}")[0])}
tiers = {}
for t, ks in re.findall(r'(\w+) = \{ ([^}]*) \}', src.split("local TIERS")[1].split("\n}\n")[0]):
    tiers[t] = re.findall(r'"(\w+)"', ks)
stores = {}
for n, t in re.findall(r'name = "([^"]+)", tier = "(\w+)"', src):
    stores.setdefault(t, []).append(n.split(",")[0])
TN = {"thrift": "Thrift", "street": "Street", "sports": "Sports", "designer": "Designer"}
seen = {}
out = ["# Gloves list", "", "Every pair the mod sells, by store. Prices come from the script.",
       "\"Fits\" is the lead whose hands the pair is cut for; the mod only offers each lead their own.",
       "A, B and C are colours of the same type. The game's store menu sells one colour of each type for now.", ""]
count = {}
for k, num, v, i, fits, body in rows:
    n = int(re.match(r"\d+", num).group())
    p = math.floor((base[k] + base[k] * ((n * 37) % 5) / 10) / 5 + 0.5) * 5
    seen.setdefault(k, []).append((f"{names[k]} {num}", max(p, base[k]), {"J": "Jason", "L": "Lucia", "JL": "Jason, Lucia"}.get(fits) or {"M": "Jason", "F": "Lucia"}.get(body, "Either"), f"{v}{i}"))
for t in ["thrift", "street", "sports", "designer"]:
    out += [f"## {TN[t]} stores", "", "Known stores: " + ", ".join(dict.fromkeys(stores.get(t, []))) + ".", ""]
    for k in tiers[t]:
        out += [f"### {names[k]} ({len(seen[k])})", "", "| Pair | Price | Fits | Piece |", "|---|---|---|---|"]
        out += [f"| {a} | ${b} | {c} | `{d}` |" for a, b, c, d in seen[k]]
        out.append("")
open("docs/gloves-list.md", "w", encoding="utf-8", newline="\n").write("\n".join(out))
print(sum(len(v) for v in seen.values()), {k: len(v) for k, v in seen.items()})
