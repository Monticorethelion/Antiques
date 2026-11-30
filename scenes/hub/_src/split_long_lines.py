"""Splits story lines that would overflow the three-line VN dialogue box (P8 tool).

Run: python3 scenes/hub/_src/split_long_lines.py [max_chars]
Every dialogue or narration line in data/story/*.vn (except P1's demo) longer than max_chars (default 122,
counted without the speaker prefix and *italic* markers) is split at the sentence break nearest its middle
into two consecutive lines by the same speaker. Long choice prompts get their first sentences moved into a
narration line right before the choice.
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STORY = os.path.normpath(os.path.join(HERE, "..", "..", "..", "data", "story"))
MAX = int(sys.argv[1]) if len(sys.argv) > 1 else 122
CMDS = ("label", "bg", "show", "hide", "set", "if", "jump", "call", "rel", "money", "#", "sfx", "wait", "end",
        "zoom", "shake", "hop", "lean")
SAY = re.compile(r'^([a-z_]+)(\[[a-z]+\])?:\s*(.*)$')


def vis(t):
    return len(t.replace("*", ""))


def split_points(t):
    pts = []
    for m in re.finditer(r'([.!?…]["”*]?)\s+(?=\S)', t):
        pts.append((m.end(1), m.end(), 0))
    if not pts:
        for m in re.finditer(r'([;,]|\s—)\s+', t):
            pts.append((m.end(1), m.end(), 1))
    return pts


def split(t):
    best = None
    for (a, b, rank) in split_points(t):
        left, right = t[:a].rstrip(), t[b:]
        if left.count("*") % 2 or left.count('"') % 2:
            continue
        if vis(left) > MAX or vis(right) > MAX:
            continue
        score = abs(vis(left) - vis(right)) + rank * 200
        if best is None or score < best[0]:
            best = (score, left, right)
    if best is None:
        return None
    left, right = best[1], best[2]
    if right and right[0].islower():
        right = right[0].upper() + right[1:]
    return left, right


def process(path):
    out = []
    changed = 0
    for raw in open(path).read().split("\n"):
        s = raw.strip()
        if not s or s.startswith(CMDS) or raw.startswith("  "):
            out.append(raw)
            continue
        if s.startswith("choice "):
            body = s[7:].strip()
            if body.startswith('"') and body.endswith('"') and vis(body[1:-1]) > MAX - 20:
                sp = split(body[1:-1]) if vis(body[1:-1]) > MAX - 20 else None
                if sp:
                    out.append('"%s"' % sp[0])
                    out.append('choice "%s"' % sp[1])
                    changed += 1
                    continue
            out.append(raw)
            continue
        m = SAY.match(s)
        if m and m.group(1) not in CMDS:
            who, ex, t = m.group(1), m.group(2) or "", m.group(3)
            if vis(t) > MAX:
                sp = split(t)
                if sp:
                    out.append("%s%s: %s" % (who, ex, sp[0]))
                    out.append("%s: %s" % (who, sp[1]))
                    changed += 1
                    continue
                print("  cannot split %s: %s" % (os.path.basename(path), t[:60]))
            out.append(raw)
            continue
        if s.startswith('"') and s.endswith('"') and vis(s[1:-1]) > MAX:
            sp = split(s[1:-1])
            if sp:
                out.append('"%s"' % sp[0])
                out.append('"%s"' % sp[1])
                changed += 1
                continue
            print("  cannot split %s: %s" % (os.path.basename(path), s[:60]))
        out.append(raw)
    if changed:
        open(path, "w").write("\n".join(out))
    return changed


def main():
    tot = 0
    for p in sorted(glob.glob(os.path.join(STORY, "*.vn"))):
        if os.path.basename(p).startswith("_"):
            continue
        n = process(p)
        if n:
            print("%-26s %d split" % (os.path.basename(p), n))
        tot += n
    print("total", tot)


if __name__ == "__main__":
    main()
