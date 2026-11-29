#!/usr/bin/env python3
"""Stage VN choices so the menu never covers a face (P8).
The choice menu sits at screen centre. When one character is on stage at centre/left/right, slide them to
farleft just before the `choice`, and slide them back at the start of each option's target label (when that
label is reached only from this choice). Idempotent: each added line follows a '# staged' comment line.
Usage: python3 scenes/hub/_src/stage_choices.py data/story/*.vn"""
import re, sys

MARK = "# staged: keeps the face clear of the choice menu"
POS = ["farleft", "left", "center", "right", "farright"]

def process(path):
    src = open(path).read().split("\n")
    lines = []
    skip = False
    for l in src:
        if l.startswith("# staged"):
            skip = True
            continue
        if not skip:
            lines.append(l)
        skip = False
    refs = {}
    for l in lines:
        for m in re.finditer(r"->\s*([A-Za-z0-9_]+)", l):
            refs[m.group(1)] = refs.get(m.group(1), 0) + 1
        m = re.match(r"\s*jump\s+([A-Za-z0-9_]+)", l)
        if m:
            refs[m.group(1)] = refs.get(m.group(1), 0) + 1
    vis = {}   # id -> pos
    out = []
    restore = {}  # label -> (id, pos)
    i = 0
    while i < len(lines):
        l = lines[i]
        s = l.strip()
        m = re.match(r"label\s+([A-Za-z0-9_]+)", s)
        if m:
            out.append(l)
            if m.group(1) in restore:
                cid, pos = restore.pop(m.group(1))
                out.append(MARK)
                out.append("show %s %s" % (cid, pos))
                vis[cid] = pos
            i += 1
            continue
        if s.startswith("show "):
            toks = s.split("#")[0].split()
            cid = toks[1]
            pos = next((t for t in toks[2:] if t in POS), None)
            vis[cid] = pos or vis.get(cid, "center")
        elif s.startswith("hide "):
            vis.pop(s.split()[1], None)
        elif s.startswith("choice"):
            if len(vis) == 1:
                cid, pos = list(vis.items())[0]
                if pos in ("left", "center", "right"):
                    out.append(MARK)
                    out.append("show %s farleft" % cid)
                    vis[cid] = "farleft"
                    j = i + 1
                    while j < len(lines) and lines[j].startswith("  "):
                        mm = re.search(r"->\s*([A-Za-z0-9_]+)", lines[j])
                        if mm and refs.get(mm.group(1), 0) == 1:
                            restore[mm.group(1)] = (cid, pos)
                        j += 1
        out.append(l)
        i += 1
    if out != src:
        open(path, "w").write("\n".join(out))
        print("staged", path)

for p in sys.argv[1:]:
    if not p.split("/")[-1].startswith("_"):
        process(p)
