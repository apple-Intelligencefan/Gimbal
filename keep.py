"""Writes one issue to the feedback folder, and makes the list of all of them again. Everything it gets is only text."""
import glob
import os
import re

number = int(os.environ["NUMBER"])
title = re.sub(r"\s+", " ", os.environ.get("TITLE") or "").strip()[:140] or "Without A Title"
kind = title.split(":")[0].strip().lower() if ":" in title else ""
kind = kind if kind in ("idea", "problem", "compliment") else "other"
os.makedirs("feedback", exist_ok=True)
# The number comes from GitHub and is a number, so a title can never choose where a file goes.
for old in glob.glob(f"feedback/{number:04d}-*.md"):
    os.remove(old)
if os.environ.get("DID") != "deleted":
    words = "-".join(re.findall(r"[a-z0-9]+", title.lower()))[:50].strip("-") or "feedback"
    safe = title.replace("<", "&lt;").replace("[", "(").replace("]", ")")
    # Sent as quoted text, and an @ no longer calls anybody.
    text = (os.environ.get("TEXT") or "").replace("\r", "").replace("<", "&lt;").replace("@", "@\u200b")[:20000]
    quote = "\n".join("> " + line for line in text.split("\n"))
    who = re.sub(r"[^A-Za-z0-9-\[\]]", "", os.environ.get("FROM") or "")
    day = re.sub(r"[^0-9-]", "", (os.environ.get("DAY") or "")[:10])
    link = os.environ.get("LINK") or ""
    link = link if re.fullmatch(r"https://github\.com/[\w./-]+/issues/\d+", link) else ""
    with open(f"feedback/{number:04d}-{words}.md", "w", encoding="utf-8") as f:
        f.write(f"# {safe}\n\n{day}, from {who}, [answer it here]({link})\n\nKind: {kind}\n\n{quote}\n")

rows = []
for name in sorted(glob.glob("feedback/[0-9]*.md"), reverse=True):
    lines = open(name, encoding="utf-8").read().split("\n")
    part = next((x[6:] for x in lines if x.startswith("Kind: ")), "")
    shown = lines[0][2:].replace("|", "/")
    rows.append(f"| {lines[2].split(',')[0]} | {part.capitalize()} | [{shown}]({os.path.basename(name)}) |")
with open("feedback/README.md", "w", encoding="utf-8") as f:
    f.write("# Feedback\n\nEverything people sent about Gimbal, the newest first. ")
    f.write("Send yours from the Feedback page in the app, or [here](https://github.com/apple-Intelligencefan/Gimbal/issues/new).\n\n")
    f.write("| Day | Kind | What |\n|---|---|---|\n" + "\n".join(rows) + "\n" if rows else "Nothing yet.\n")
