"""Makes everything out of content.py: make.py data | look | docs"""
import json, os, re, sys
from concurrent.futures import ProcessPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
from content import GUIDES
from draw import frame

root = os.path.dirname(here)
TOKENS = {"mac": {"{key}": "the right \u2318 key", "{clip}": "\u21E7\u2318V", "{files}": "\u2303\u2325\u2318F", "{cargo}": "\u2303\u2325\u2318G", "{scan}": "\u2303\u2325\u2318C"}, "win": {"{scan}": "Ctrl+Alt+Shift+C", "{key}": "the right Ctrl key", "{clip}": "Ctrl+Shift+V"}}


def flat(scene):
    for s in scene:
        if isinstance(s, list): yield from flat(s)
        else: yield s


for g in GUIDES:
    for s in g["steps"]: s["scene"] = list(flat(s["scene"]))


def check():
    for g in GUIDES:
        assert 3 <= len(g["steps"]) and g["help"] and g["tips"], g["id"]
        for s in g["steps"]:
            for one in s["scene"]:
                for n in "xywhopg":
                    v = one.get(n)
                    if isinstance(v, list): assert all(a[0] <= b[0] for a, b in zip(v, v[1:])) and all(0 <= a[0] <= 1 for a in v), (g["id"], s["title"], n, v)


def look(job):
    g, s, platform = job
    from PIL import Image
    return [frame(s["scene"], t, 1, platform, TOKENS[platform]) for t in (0.05, 0.3, 0.5, 0.7, 0.97)]


check()
what = sys.argv[1]
if what == "data":
    text = json.dumps(GUIDES, ensure_ascii=False, separators=(",", ":"))
    assert '"""' not in text and '##' not in text.replace('"##', '')
    open(root + "/windows/art/guides.json", "w", encoding="utf-8").write(text)
    open(root + "/source/Settings/GuideData.swift", "w", encoding="utf-8").write("// Made by guides/make.py out of guides/content.py. Do not change it here.\nlet guideData = ##\"\"\"\n" + text.replace("},{\"title\"", "},\n{\"title\"") + "\n\"\"\"##\n")
    print(len(GUIDES), "guides,", sum(len(g["steps"]) for g in GUIDES), "steps,", len(text) // 1024, "KB")
elif what == "look":
    from PIL import Image, ImageDraw
    platform = sys.argv[4] if len(sys.argv) > 4 else "mac"
    jobs = [(g, s, platform) for g in GUIDES if g["id"] in sys.argv[2].split(",") and g.get("only", platform) == platform for s in g["steps"] if s.get("only", platform) == platform]
    with ProcessPoolExecutor(3) as pool: done = list(pool.map(look, jobs))
    sheet = Image.new("RGB", (5 * 366, len(jobs) * 216), (120, 120, 120))
    for r, row in enumerate(done):
        for c, im in enumerate(row): sheet.paste(im, (c * 366, r * 216))
    sheet.save(sys.argv[3]); print(sheet.size)
elif what == "docs":
    # One page per app for GitHub, with a moving picture of every step.
    import shutil
    NAMES = {"start": "Getting Started", "trackpad": "Trackpad", "dock": "Dock", "island": "Notch", "widgets": "Desktop Widgets", "menuBar": "Menu Bar", "windows": "Windows", "clipboard": "Clipboard", "wallpapers": "Wallpapers", "files": "Files", "cargo": "Cargo", "colors": "Color Scan"}
    out = root + "/repo-parts/docs/tutorials"
    if os.path.isdir(out): shutil.rmtree(out)  # everything in it is made here
    os.makedirs(out)
    slug = lambda i: NAMES[i].lower().replace(" ", "-")
    def say(text, platform):
        for a, b in TOKENS[platform].items(): text = text.replace(a, b)
        assert "{" not in text, text
        return text
    def film(job):
        path, step, platform = job
        shots = [frame(step["scene"], i / 67, 1, platform, TOKENS[platform]).resize((600, 350), Image.LANCZOS) for i in range(68)]
        shots[0].save(path, save_all=True, append_images=shots[1:], duration=[66] * 67 + [1066], loop=0, quality=62, method=4, minimize_size=True)
        return os.path.getsize(path)
    from PIL import Image
    jobs, pages = [], []
    for g in GUIDES:
        name, both = NAMES[g["id"]], g.get("only") is None
        page = [f"# {name}", "", g["line"], "", f"[All tutorials](README.md) · [Download Gimbal](../../README.md)", ""]
        if not both: page += ["This app is only on the Mac.", ""]
        for n, s in enumerate(g["steps"], 1):
            platform = s.get("only") or "mac"
            file = f"{slug(g['id'])}-{n}.webp"
            jobs.append((f"{out}/{file}", s, platform))
            only = "" if s.get("only") is None or not both else " (Mac)" if s["only"] == "mac" else " (Windows)"
            page += [f"## {n}. {s['title']}{only}", "", f'<img src="{file}" width="600" alt="{s["title"]}">', "", say(s["line"], platform), ""]
            if both and s.get("only") is None:
                win = say(s.get("win") or s["line"], "win")
                if win != say(s["line"], "mac"): page += [f"**On Windows:** {win}", ""]
        def both_lines(one, key="line"):
            only = one.get("only")
            text = say(one[key], only or "mac")
            if both and only: return text + (" *(Mac)*" if only == "mac" else " *(Windows)*")
            win = say(one["win"], "win") if both and one.get("win") else None
            return text + (f" **On Windows:** {win}" if win and win != text else "")
        page += ["## Good To Know", ""] + ["- " + both_lines(t) for t in g["tips"]] + ["", "## If It Does Not Work", ""]
        for h in g["help"]: page += [f"**{h['ask']}**", "", both_lines(h), ""]
        i = GUIDES.index(g)
        more = [f"[← {NAMES[GUIDES[i - 1]['id']]}]({slug(GUIDES[i - 1]['id'])}.md)"] if i else []
        more += [f"[{NAMES[GUIDES[i + 1]['id']]} →]({slug(GUIDES[i + 1]['id'])}.md)"] if i + 1 < len(GUIDES) else []
        open(f"{out}/{slug(g['id'])}.md", "w").write("\n".join(page + ["---", "", " · ".join(more), ""]))
        pages.append(f"| [**{name}**]({slug(g['id'])}.md) | {g['line']} | {len(g['steps'])} | {'Mac, Windows' if both else 'Mac'} |")
    open(f"{out}/README.md", "w").write("\n".join(["# Tutorials", "", "How everything in Gimbal works, one step at a time, with a moving picture of every step. The same tutorials are in Gimbal itself: press How It Works in the tab of an app.", "", "| App | In short | Steps | For |", "|---|---|---|---|"] + pages + ["", "New to Gimbal? Begin with [Getting Started](getting-started.md).", ""]))
    with ProcessPoolExecutor(5) as pool: sizes = list(pool.map(film, jobs))
    print(len(jobs), "films,", sum(sizes) // 1024, "KB, the largest", max(sizes) // 1024, "KB")
