"""Merge Verilator coverage .dat files by RTL source point (union over configurations and instances).

usage: python cov_merge.py <dat dir> [--gaps FILE_SUBSTRING] [--all]
Only points located in AXI_SRAM_4TH/rtl are counted. A point is covered when any instance in any
run hit it at least once. Runs named sf_* (fault injection) and safety_* (forced faults) are reported
separately: the first column and the per-file table exclude them.
"""
import collections
import glob
import os
import re
import sys

REC = re.compile(r"^C '(.*)' (\d+)$")


def parse(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = REC.match(line.rstrip("\n"))
            if not m:
                continue
            kv = dict(p.split("\x02", 1) for p in m.group(1).split("\x01") if "\x02" in p)
            f = kv.get("f", "").replace("\\", "/")
            if "/AXI_SRAM_4TH/rtl/" not in f:
                continue
            kind = kv.get("page", "").split("/")[0].replace("v_", "")
            key = (kind, os.path.basename(f), int(kv.get("l", 0)), int(kv.get("n", 0)), kv.get("o", ""))
            yield key, int(m.group(2))


def main():
    allp, clean, full = set(), set(), set()
    for dat in sorted(glob.glob(os.path.join(sys.argv[1], "*.dat"))):
        name = os.path.basename(dat)[:-4]
        for key, cnt in parse(dat):
            allp.add(key)
            if cnt:
                full.add(key)
                if not name.startswith(("sf_", "safety_")):
                    clean.add(key)
    kinds = sorted({k[0] for k in allp})
    print("%-8s %9s %18s %18s" % ("metric", "points", "no fault runs", "all runs"))
    for kind in kinds:
        tot = [k for k in allp if k[0] == kind]
        a = sum(k in clean for k in tot)
        b = sum(k in full for k in tot)
        print("%-8s %9d %10d %6.1f%% %10d %6.1f%%" % (kind, len(tot), a, 100.0 * a / len(tot), b, 100.0 * b / len(tot)))
    print("\nper file, no fault runs (covered/points)")
    files = sorted({k[1] for k in allp})
    print("%-28s %s" % ("file", "  ".join("%18s" % k for k in kinds)))
    for f in files:
        cells = []
        for kind in kinds:
            tot = [k for k in allp if k[0] == kind and k[1] == f]
            a = sum(k in clean for k in tot)
            cells.append("%11s %5.1f%%" % ("%d/%d" % (a, len(tot)), 100.0 * a / len(tot)) if tot else "%18s" % "-")
        print("%-28s %s" % (f, "  ".join(cells)))
    if "--gaps" in sys.argv:
        want = sys.argv[sys.argv.index("--gaps") + 1]
        gaps = collections.defaultdict(list)
        for k in sorted(allp - (full if "--all" in sys.argv else clean)):
            if want in k[1]:
                gaps[(k[0], k[1], k[2])].append(k[4])
        for (kind, f, ln), names in sorted(gaps.items()):
            print(kind, "%s:%d" % (f, ln), len(names), " ".join(names[:6]))


main()
