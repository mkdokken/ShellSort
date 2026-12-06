"""Cross-check every recorded worst-case value for N <= 47 across the result files.

  python scripts/crosscheck.py [-v]

For each (N, gap set) it collects the values recorded in summary.json, strong.json, manual_cert.json,
exact_cache.json, witness_cache.json, avgopt.json, anatomy.json and the branch-and-bound logs bb_N*.txt,
re-simulates every stored input, and reports
  ERROR  two different exact values; a lower bound above an exact value; a lower bound whose own stored input
         does not reach it; an input above an exact value
  STALE  a lower bound in a data file below the best value known for that gap set
  NOTE   an exact value stored with an input that does not reach it (allowed, but no worst case is stored)
  LOG    LOWER_BOUND_ONLY values in bb_N*.txt below the final value. Expected: they are the bounds the search
         had when it stopped attacking a table; summary.json holds the final values (listed with -v).
The run histories in strong.json ("runs") are not checked. Exit code 1 on ERROR or STALE.
"""
import json, os, re, sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "results")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from verify import comparisons   # independent pure-Python Shellsort

NMAX = 47


def J(f):
    p = os.path.join(RES, f)
    return json.load(open(p)) if os.path.exists(p) else {}


def collect():
    recs = defaultdict(list)    # (N, gaps) -> [{src, kind: exact|lb|input, W, input}]

    def add(n, seq, src, kind, W, inp=None):
        n = int(n)
        if n <= NMAX:
            recs[(n, tuple(sorted(int(x) for x in seq)))].append({"src": src, "kind": kind, "W": W, "input": inp})

    for k, s in J("summary.json").items():
        for lst in ("optimal", "unresolved", "certified_above"):
            for r in s.get(lst, []):
                add(k, r["seq"], f"summary.json[{k}].{lst}", "exact" if r.get("exact") else "lb", r["W"], r.get("worst_input"))
    for k, r in J("strong.json").items():
        n, sq = k.split(":")
        add(n, sq.split(","), f"strong.json[{k}]", "lb", r["W_lower"], r.get("witness"))
    for k, r in J("manual_cert.json").items():
        n, sq = k.split(":")
        add(n, sq.split(","), f"manual_cert.json[{k}]", "lb" if r.get("lower_bound") else "exact", r["W"], r.get("witness"))
    for k, r in J("exact_cache.json").items():
        n, sq = k.split(":")
        add(n, sq.split(","), f"exact_cache.json[{k}]", "exact", r["W"])
    for k, w in J("witness_cache.json").items():
        n, sq = k.split(":")
        add(n, sq.split(","), f"witness_cache.json[{k}]", "input", None, w)
    for k, r in J("avgopt.json").items():
        if r.get("seq") and r.get("W") is not None:
            add(k, r["seq"], f"avgopt.json[{k}]", "exact" if r.get("exact") else "lb", r["W"], r.get("witness"))
    for k, r in J("anatomy.json").items():
        add(k, r["seq"], f"anatomy.json[{k}]", "exact", r["W"])
    line = re.compile(r"W=(\d+) (exact|LOWER_BOUND_ONLY) seq=\{([\d,]+)\} states=(-?\d+) worst_input=\[([\d,]*)\]")
    for n in range(2, NMAX + 1):
        p = os.path.join(RES, f"bb_N{n}.txt")
        if os.path.exists(p):
            for ln, text in enumerate(open(p), 1):
                m = line.search(text)
                if m:
                    inp = [int(x) for x in m.group(5).split(",")] if m.group(5) else None
                    add(n, m.group(3).split(","), f"bb_N{n}.txt:{ln}", "exact" if m.group(2) == "exact" else "lb",
                        int(m.group(1)), inp)
    return recs


def main():
    verbose = "-v" in sys.argv
    recs = collect()
    errors, stale, notes, logs = [], [], [], []
    ninp = 0
    for (n, sq), rs in sorted(recs.items()):
        tag = f"N={n} {{{','.join(map(str, sq))}}}"
        sims = []
        for r in rs:
            if not r["input"]:
                continue
            ninp += 1
            try:
                c = comparisons(r["input"], sq)
            except AssertionError:
                errors.append(f"{tag}: {r['src']}: stored input is not a permutation of 0..{n - 1}"); continue
            sims.append((c, r["src"]))
            if r["W"] is None:
                continue
            if r["kind"] == "lb" and c != r["W"]:
                errors.append(f"{tag}: {r['src']} records the bound {r['W']}, its input reaches {c}")
            elif r["kind"] == "exact" and c > r["W"]:
                errors.append(f"{tag}: {r['src']} records the exact value {r['W']}, its input reaches {c}")
            elif r["kind"] == "exact" and c < r["W"]:
                notes.append(f"{tag}: {r['src']} exact {r['W']}, stored input reaches only {c}")
        exact = sorted({r["W"] for r in rs if r["kind"] == "exact"})
        bounds = [r["W"] for r in rs if r["kind"] == "lb"] + [c for c, _ in sims]
        if len(exact) > 1:
            errors.append(f"{tag}: different exact values " + "; ".join(f"{r['src']}={r['W']}" for r in rs if r["kind"] == "exact"))
        if exact and bounds and max(bounds) > exact[-1]:
            errors.append(f"{tag}: lower bound {max(bounds)} above the exact value {exact[-1]}")
        top = max(bounds + exact)
        what = "exact" if exact else "best bound"
        for r in rs:
            if r["kind"] == "lb" and r["W"] < top:
                item = f"{tag}: {r['src']} = {r['W']}, {what} {top}"
                (logs if r["src"].startswith("bb_N") else stale).append(item)
    print(f"{len(recs)} gap sets with N <= {NMAX}, {sum(len(v) for v in recs.values())} recorded values, "
          f"{ninp} stored inputs re-simulated")
    for title, items, show in (("ERROR", errors, True), ("STALE", stale, True), ("NOTE", notes, True),
                               ("LOG (search-time bounds in bb_N*.txt; expected)", logs, verbose)):
        print(f"{title}: {len(items)}")
        if show:
            for x in items:
                print("  " + x)
    sys.exit(1 if errors or stale else 0)


if __name__ == "__main__":
    main()
