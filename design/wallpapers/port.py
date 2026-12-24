"""Turns motifs.js into Look/Motifs.swift and windows/Motifs.cs. The drawings are only ever changed in motifs.js."""
import re, os
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here)
read = lambda f: [x.split("\n", 1) for x in open(here + "/" + f).read().split("//# ")[1:]]
parts = read("motifs.js")
# The Mac draws the first ten with older code of its own.
both = read("first.js") + parts
name = lambda n: "draw" + n.replace(" ", "")


def swift(body):
    out = []
    for line in body.rstrip().split("\n"):
        l = line
        l = re.sub(r"(\w+) => \{", r"{ \1 in", l)
        l = re.sub(r"\bconst (\w+) =", r"let \1 =", l)
        l = re.sub(r"^(\s*)let (\w+) = (.*)$", lambda m: m.group(0) if "const" in line else f"{m.group(1)}var {m.group(2)} = {m.group(3)}", l)
        # A name that is never used after `in` only gives a warning.
        l = l.replace(";", ";").replace("else if (kind", "else if (kind")
        out.append(l)
    text = "\n".join(out)
    # Swift wants to know what kind of number a loose whole number is.
    text = re.sub(r"\b(let|var) (\w+) = (-?\d+)(;| \+| \*)", r"\1 \2 = \3.0\4", text)
    return text


def sharp(body):
    l = re.sub(r"\bconst (\w+) =", r"var \1 =", body.rstrip())
    l = re.sub(r"\blet (\w+) =", r"var \1 =", l)
    # Halves of whole numbers would be rounded down.
    l = re.sub(r"(?<![\w.])(\d+) / (\d+)(?![\w.])", r"\1.0 / \2", l)
    l = re.sub(r"\b(near0|line0)\b", r"\1", l)
    l = re.sub(r"\bbase\b", "ground", l)
    l = re.sub(r"\blong\b", "far1", l)
    l = l.replace(" => { each(", " => { each(")
    return l


def dedent(body, by): return "\n".join((by + l) if l else l for l in body.split("\n"))


def inner(body):
    body = body.strip(); assert body[0] == "{" and body[-1] == "}"
    return body[1:-1].strip("\n")


head = "// Made by wallpaper-design/port.py out of motifs.js. Do not change it here.\n"
s = head + "import CoreGraphics\nimport Foundation\n\n// swiftlint:disable all\nextension Pen {\n    static let motifs = [" + ", ".join(f'"{n.strip()}"' for n, _ in parts) + "]\n\n    func draw(_ motif: String) {\n        switch motif {\n"
s += "".join(f'        case "{n.strip()}": {name(n.strip())}()\n' for n, _ in parts) + "        default: break\n        }\n    }\n"
for n, b in parts: s += f"\n    private func {name(n.strip())}() {{\n" + dedent(inner(swift(b)), "      ") + "\n    }\n"
open(root + "/source/Look/Motifs.swift", "w").write(s + "}\n")
c = head + "namespace Gimbal {\n    sealed partial class Sketch {\n        public static readonly string[] Motifs = { " + ", ".join(f'"{n.strip()}"' for n, _ in both) + " };\n\n        public void Draw(string motif) {\n            switch (motif) {\n"
c += "".join(f'                case "{n.strip()}": {name(n.strip())}(); break;\n' for n, _ in both) + "            }\n        }\n"
for n, b in both:
    t = inner(sharp(b))
    # Every call that ends a line with }) needs its semicolon here.
    t = re.sub(r"\}\)[ ]*$", "});", t, flags=re.M)
    t = re.sub(r"\}\) \}\) \}\);", "}); }); });", t); t = re.sub(r"\}\) \}\);", "}); });", t)
    t = re.sub(r"\}\) \}", "}); }", t)
    c += f"\n        void {name(n.strip())}() {{\n" + dedent(t, "          ") + "\n        }\n"
open(root + "/windows/Motifs.cs", "w").write(c + "    }\n}\n")
print(len(parts), "motifs")
