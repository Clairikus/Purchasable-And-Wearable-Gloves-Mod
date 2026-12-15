"""Builds the STAFF list for scripts/purchasable_gloves.luau.

Every service ped model (s_f_... / s_m_...) in the wardrobe dumps, without
police, security and the like. A store whose cashiers aren't one of the known
shopkeeper models gets its prompt at the staff the mod does find there.

Usage:
  py tools/make_staff_list.py wardrobe-models.tsv wardrobe-assets.tsv > staff.luau

Paste the output between the STAFF markers in the script.
"""

import re
import sys

SKIP = re.compile(r"secur|police|guard|cop|sheriff|bouncer|swat|marshal|trooper|fib|agent|military|soldier|prison|ranger")


def main(paths):
    names = set()
    for p in paths:
        names.update(m.lower() for m in re.findall(r"\bs_[fm]_[a-z]_[a-z0-9]+_[a-z0-9_]+", open(p, encoding="utf-8").read(), re.I))
    names = sorted(n for n in names if not SKIP.search(n))
    out = ["local STAFF_NAMES = [["]
    row = ""
    for n in names:
        if len(row) + len(n) + 1 > 100:
            out.append(row.rstrip())
            row = ""
        row += n + " "
    out.append(row.rstrip())
    out.append("]]")
    print("\n".join(out))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
