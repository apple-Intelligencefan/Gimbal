"""Every guide: the words, and the moving picture of each step. {key} and the others become the keys you chose yourself."""
import math
from kit import *

GUIDES = []


def guide(id, title, line, minutes=1, only=None):
    g = clean(dict(id=id, title=title, line=line, only=only, steps=[], tips=[], help=[]))
    GUIDES.append(g)
    return g


def step(g, title, text, scene, win=None, only=None, s=4.5, still=0.6):
    g["steps"].append(clean(dict(title=title, line=text, win=win, only=only, s=s, still=still, scene=scene)))


def tip(g, text, win=None, only=None): g["tips"].append(clean(dict(line=text, win=win, only=only)))
def help(g, ask, text, win=None, only=None): g["help"].append(clean(dict(ask=ask, line=text, win=win, only=only)))


# ---------------------------------------------------------------- Gimbal itself

def launcher(cards, added=None):
    """Gimbal's own window: the tabs on the left and the cards on the right."""
    out = screen() + [B(58, 28, 244, 142, 9, "ink", "line"), B(63, 33, 58, 132, 6, "raised/0.8"), dot(72, 43, 4, "hot"), T(80, 43, "Gimbal", 8, "sand", None, "l")]
    out += [B(68, 53, 48, 11, 4, "hot"), T(73, 58.7, "Apps", 7, "ink", None, "l")]
    for i, name in enumerate(cards):
        x, y = 129 + (i % 2) * 84, 36 + (i // 2) * 64
        out += [B(x, y, 78, 58, 8, "panel", "line"), B(x + 7, y + 7, 16, 16, 5, "hot" if added is not None and i in added else "muted/0.35"), T(x + 7, y + 32, name, 8, "sand", None, "l")]
    return out


g = guide("start", "Getting Started", "Add the apps you like, and leave the rest.")
step(g, "Add An App", "Every app has a card. Press Add on the one you want. What you do not add uses nothing at all.",
     launcher(["Trackpad", "Dock", "Notch", "Clipboard"], [0]) + [e for i in range(4) for e in button(129 + (i % 2) * 84 + 7, 36 + (i // 2) * 64 + 39, 30, "Open" if i == 0 else "Add", i != 0, 13, 7.5)]
     + [B(220, 43, 16, 16, 5, "hot", None, show(0.45)), B(220, 75, 30, 13, 6.5, "raised", "line", show(0.45)), T(235, 81.5, "Open", 7.5, "sand", show(0.45)),
        B(68, 69, 48, 11, 4, "raised", None, show(0.5)), T(73, 74.7, "Dock", 7, "sand", show(0.5), "l"), dot(110, 74.5, 1.7, "hot", None, show(0.5)),
        ring(236, 82, 0.43), pointer([[0, 180], [0.1, 180], [0.38, 236], [0.7, 236], [0.95, 180]], [[0, 160], [0.1, 160], [0.38, 82], [0.7, 82], [0.95, 160]])])
step(g, "Open Its Tab", "An app that you added gets its own tab on the left, with all of its settings. The red dot means it is on.",
     launcher([], []) + [e for i in range(4) for e in (B(129 + (i % 2) * 84, 36 + (i // 2) * 64, 78, 58, 8, "panel", "line", show(0, 0.36)), B(136 + (i % 2) * 84, 43 + (i // 2) * 64, 16, 16, 5, "hot" if i == 1 else "muted/0.35", None, show(0, 0.36)))] + [B(68, 69, 48, 11, 4, "raised"), T(73, 74.7, "Dock", 7, "sand", None, "l"), B(68, 69, 48, 11, 4, "hot", None, show(0.4)), T(73, 74.7, "Dock", 7, "ink", show(0.4), "l"), B(68, 53, 48, 11, 4, "raised", None, show(0.4)), T(73, 58.7, "Apps", 7, "sand", show(0.4), "l"),
        B(130, 36, 20, 20, 6, "hot", None, show(0.42)), T(156, 46, "Dock", 12, "sand", show(0.42), "l")] + [e for i in range(4) for e in (B(130, 66 + i * 24, 160, 19, 6, "panel", "line", show(0.44 + i * 0.03)), B(138, 73.5 + i * 24, 62 - i * 7, 4, 2, "muted/0.6", None, show(0.44 + i * 0.03)), B(266, 70 + i * 24, 18, 11, 5.5, "hot", None, show(0.44 + i * 0.03)), dot(278.5, 75.5 + i * 24, 3.8, "white", None, show(0.44 + i * 0.03)))]
     + [ring(92, 75, 0.37), pointer([[0, 220], [0.32, 92], [0.6, 92], [0.95, 220]], [[0, 140], [0.32, 75], [0.6, 75], [0.95, 140]])])
step(g, "Switch It Off Any Time", "The switch at the top of a tab turns that app off, and nothing of it runs anymore. Remove takes the tab away, but keeps your settings for later.",
     launcher([], []) + [B(68, 53, 48, 11, 4, "raised"), T(73, 58.7, "Apps", 7, "sand", None, "l"), B(68, 69, 48, 11, 4, "hot"), T(73, 74.7, "Dock", 7, "ink", None, "l"), B(130, 36, 20, 20, 6, "hot"), B(130, 36, 20, 20, 6, "raised", "line", show(0.45)), T(156, 46, "Dock", 12, "sand", None, "l"),
        B(268, 40, 22, 13, 6.5, "muted/0.4"), B(268, 40, 22, 13, 6.5, "hot", None, show(0, 0.42)), dot([[0, 283.5], [0.42, 283.5], [0.46, 274.5]], 46.5, 4.6, "white")] + [B(130, 66 + i * 24, 160, 19, 6, "panel", "line") for i in range(4)] + [B(138, 73.5 + i * 24, 62 - i * 7, 4, 2, "muted/0.6") for i in range(4)] + [B(130, 64, 160, 98, 6, "ink/0.55", None, show(0.46))]
     + [ring(280, 47, 0.41), pointer([[0, 220], [0.36, 280], [0.7, 280], [0.95, 220]], [[0, 150], [0.36, 47], [0.7, 47], [0.95, 150]])])
step(g, "Make It Look Like You", "Under Look you choose a color, light or dark, and how the glass looks. On a Mac every app may even have its own.",
     launcher([], []) + [B(68, 53, 48, 11, 4, "raised"), T(73, 58.7, "Apps", 7, "sand", None, "l"), B(68, 146, 48, 11, 4, "hot"), T(73, 151.7, "Look", 7, "ink", None, "l"), T(131, 44, "Look", 13, "sand", None, "l")]
     + [dot(142 + i * 26, 74, 9, c) for i, c in enumerate(["hot", "warm", "blue", "green", "7A5BD0", "muted"])] + [dot([[0, 142], [0.3, 142], [0.38, 194], [0.7, 194], [0.78, 220]], 74, 11.5, None, "white", None, 1.4)]
     + glass(131, 98, 160, 60, 12) + [B(141, 108, 40, 40, 9, "hot", None, show(0, 0.34)), B(141, 108, 40, 40, 9, "blue", None, show(0.36, 0.74)), B(141, 108, 40, 40, 9, "green", None, show(0.76)), B(190, 116, 78, 7, 3.5, "sand/0.8"), B(190, 131, 54, 5, 2.5, "muted/0.7")]
     + [ring(194, 74, 0.34), ring(220, 74, 0.74), pointer([[0, 142], [0.3, 194], [0.62, 194], [0.72, 220]], [[0, 120], [0.3, 76], [0.62, 76], [0.72, 76]])])
step(g, "Test If It All Works", "Test Mode walks through every app that is on and checks it with you. Handy after installing, or when something feels off.",
     launcher([], []) + [B(68, 53, 48, 11, 4, "raised"), T(73, 58.7, "Apps", 7, "sand", None, "l"), B(68, 146, 48, 11, 4, "hot"), T(73, 151.7, "Test Mode", 7, "ink", None, "l"), T(131, 44, "Test Mode", 13, "sand", None, "l")]
     + [e for i, n in enumerate(["Trackpad", "Dock", "Notch", "Clipboard"]) for e in (B(131, 60 + i * 25, 160, 20, 7, "panel", "line"), T(141, 70 + i * 25, n, 9, "sand", None, "l"), dot(279, 70 + i * 25, 6, "muted/0.3"), dot(279, 70 + i * 25, 6, "hot", None, show(0.12 + i * 0.18)), P([276, 70 + i * 25, 278.4, 72.6 + i * 25, 282.4, 67.2 + i * 25], None, "ink", 1.6, [[0, 0], [0.12 + i * 0.18, 0], [0.2 + i * 0.18, 1]], show(0.12 + i * 0.18)))],
     win="Under Test you press Try next to anything you want to check. Handy after installing, or when something feels off.")
tip(g, "Close this window whenever you like. Gimbal keeps running, and its icon in the menu bar opens this window again.", win="Close this window whenever you like. Gimbal keeps running, and its icon next to the clock opens this window again.")
tip(g, "Gimbal updates itself at a quiet moment. What's New shows what changed.")
tip(g, "Every tab has a How It Works button with the guide of that app.")
help(g, "I do not see Gimbal's icon", "Your menu bar may be full. Open Gimbal from Applications: that always works.", win="Click the small arrow next to the clock, or open Gimbal from the Start menu.")
help(g, "It says Gimbal has no permission", "Open System Settings, Privacy & Security, Accessibility, and switch Gimbal on. After an update macOS may ask for it once more: switch it off and on again.", only=MAC)

# ---------------------------------------------------------------- Trackpad

PAD = (70, 22, 220, 140)


def pad(o=None, lit=None):
    x, y, w, h = PAD
    out = [B(x, y, w, h, 14, "panel", "warm/0.6", o)]
    names = ["left", "right", "bottom"]
    zones = [(x + 6, y + 30, 22, h - 36), (x + w - 28, y + 30, 22, h - 36), (x + 34, y + h - 28, w - 68, 22)]
    for n, (a, b, c, d) in zip(names, zones): out.append(B(a, b, c, d, 8, "ink/0.6", "hot" if n == lit else "line", o))
    for i, name in enumerate(["\u25C0\u25C0", "\u25B6 \u275A\u275A", "\u25B6\u25B6"]): out.append(T(x + 45 + i * 65, y + 15, name, 9, "sand", o))
    return out


def level(x, y0, y1, upto, n=9):
    """Dots that light up one by one."""
    out = []
    for i in range(n):
        y = y0 + (y1 - y0) * i / (n - 1)
        out.append(dot(x, y, 2, "muted/0.4"))
        out.append(dot(x, y, 2.4, "hot", None, upto(i)))
    return out


g = guide("trackpad", "How The Trackpad Works", "Hold one key, and your trackpad gets new powers.")
step(g, "Allow It Once", "Gimbal has to hold your pointer still and press keys for you. Open System Settings, Privacy & Security, Accessibility, and switch Gimbal on. You do this once.",
     screen() + [B(70, 28, 220, 140, 9, "panel", "line"), dot(80, 38, 2.4, "hot"), dot(88, 38, 2.4, "yellow"), dot(96, 38, 2.4, "green"), T(180, 38, "Accessibility", 9)]
     + [e for i, n in enumerate(["Gimbal", "Another App"]) for e in (B(84, 56 + i * 32, 192, 26, 7, "raised"), B(91, 62 + i * 32, 14, 14, 4, "hot" if i == 0 else "muted/0.5"), T(113, 69 + i * 32, n, 9.5, "sand", None, "l"))]
     + [B(246, 94.5, 22, 13, 6.5, "muted/0.4"), dot(252.5, 101, 4.6, "white")] + toggle(246, 62.5, 0.5) + [T(180, 146, "Gimbal is ready", 10, "warm", show(0.58)), ring(257, 69, 0.47), pointer([[0, 150], [0.42, 257], [0.8, 257]], [[0, 150], [0.42, 69], [0.8, 69]])], only=MAC)
step(g, "Hold The Key", "Hold {key}. A small picture of your trackpad shows up, with what every part does. Let go and it is gone.",
     screen() + pad(show(0.3, 0.78)) + [T(104, 104, "Brightness", 8.5, "warm", show(0.38, 0.77), "l"), T(236, 104, "Volume", 8.5, "warm", show(0.42, 0.77)), T(180, 145, "Skip In A Song", 8.5, "warm", show(0.46, 0.77)), T(180, 76, "Draw Here", 11, "sand", show(0.5, 0.77))] + key(18, 160, "\u2318", 40, [(0.24, 0.8)], "Ctrl", 34, 15), win="Hold {key}. A small picture of your trackpad shows up, with what every part does. No trackpad? Hold the key and move your mouse.")
up = [[0, 128], [0.2, 128], [0.75, 66], [1, 66]]
step(g, "Slide Along An Edge", "Keep holding the key and slide one finger along the right edge for the volume. The left edge is the brightness, and the bottom edge goes back or ahead in your song.",
     screen() + pad(None, "right") + level(273, 150, 62, lambda i: show(0) if i < 3 else show(0.2 + (i - 2) * 0.09)) + key(18, 160, "\u2318", 40, [(0.02, 0.98)], "Ctrl", 34, 15) + finger(273, up))
step(g, "Press A Button At The Top", "Slide your finger to the top row and lift it: that presses the button. Rest there a little longer and you get its second action, such as mute.",
     screen() + pad() + [B(148, 26, 64, 22, 8, "hot/0.35", "hot", show(0.32, 0.62)), T(180, 88, "Play", 17, "sand", show(0.58, 0.95)), T(180, 106, "Lift to press", 9, "muted", show(0.34, 0.54))]
     + key(18, 160, "\u2318", 40, [(0.02, 0.98)], "Ctrl", 34, 15) + finger([[0, 130], [0.3, 180]], [[0, 90], [0.3, 37]], show(0.02, 0.52)))
c = letter("C", 148, 54, 56, 62)
rough = [v + (4.5 * math.sin(i // 2 * 0.55 + 0.6) if i % 2 else 5 * math.sin(i // 2 * 0.42 + 2)) for i, v in enumerate(c)]
step(g, "Draw To Open An App", "Draw a letter or a figure in the middle, in one line. Gimbal picks the closest one and turns it into a clean drawing. Let go of the key, and it opens. Changed your mind? Tap once before you let go.",
     screen() + pad() + key(18, 160, "\u2318", 40, [(0.02, 0.72)], "Ctrl", 34, 15) + [P(rough, None, "warm", 4, [[0, 0], [0.08, 0], [0.42, 1]], show(0.06, 0.46)), P(c, None, "hot", 5, None, show(0.5, 0.72)), T(180, 122, "C  \u2192  Claude", 9.5, "sand", show(0.52, 0.72))]
     + [B([[0, 180], [0.74, 180], [0.84, 152]], [[0, 88], [0.74, 88], [0.84, 60]], [[0, 0], [0.74, 0], [0.84, 56]], [[0, 0], [0.74, 0], [0.84, 56]], 14, "warm", None, show(0.76)), T(180, 88, "Claude", 11, "ink", show(0.84))]
     + finger(along(rough, 0.08, 0.42, 0), along(rough, 0.08, 0.42, 1), show(0.05, 0.44)), s=6, still=0.62)
step(g, "Make It Yours", "Click any part of the big pad in this tab, and choose what it does. Under Shapes is a list of 36 ready-made drawings: pick one, and pick the app that it opens.",
     launcher([], []) + [B(68, 53, 48, 11, 4, "raised"), T(73, 58.7, "Apps", 7, "sand", None, "l"), B(68, 69, 48, 11, 4, "hot"), T(73, 74.7, "Trackpad", 7, "ink", None, "l"),
        B(130, 40, 104, 74, 9, "panel", "warm/0.6"), B(134, 58, 13, 52, 5, "ink", "line"), B(134, 58, 13, 52, 5, "hot/0.4", "hot", show(0.36)), B(217, 58, 13, 52, 5, "ink", "line"), B(151, 97, 62, 13, 5, "ink", "line"),
        B(130, 122, 160, 38, 7, "panel", "line", show(0.4)), T(138, 133, "Left Edge", 8.5, "sand", show(0.4), "l"), B(200, 126, 84, 14, 5, "raised", "line", show(0.4)), T(242, 133, "Brightness", 8, "sand", show(0.4, 0.68)), T(242, 133, "Zoom", 8, "hot", show(0.72))]
     + [ring(140, 84, 0.34), ring(242, 133, 0.68), pointer([[0, 200], [0.3, 140], [0.46, 140], [0.64, 242]], [[0, 150], [0.3, 84], [0.46, 84], [0.64, 134]])],
     win="In this tab you choose what every edge, button and drawing does. There are 36 ready-made drawings: click one, and pick the app that it opens.")
tip(g, "Tap {key} twice, quickly, and the pad stays open. Esc closes it.", win="Tap {key} twice, quickly, and the pad stays open. Tap it once more to close it.")
tip(g, "A clean drawing starts at the bright dot in its picture. Start there too, and it always works.")
tip(g, "An app can have its own layout. In a video editor the bottom edge can move through your film.", only=MAC)
tip(g, "Does a game use the same key? Put it under Quiet Apps.", win="Does a game use the same key? Put it under Quiet In These Apps.")
help(g, "Nothing happens when I hold the key", "Look at the top of this window. Is there a bar about Accessibility? Follow it, and switch Gimbal off and on in that list. Then try Test Mode.", win="See if Trackpad is on in Gimbal, and if you hold the right key: that is the one on the right side of the space bar. Some laptops do not have it, so choose another key in this tab.")
help(g, "It opens when I only wanted a shortcut", "Choose a longer wait under Key, or another key.", win="Choose a longer Wait in this tab, or another key.")
help(g, "My drawing is not recognized", "Draw it in one line, without lifting your finger. Or press Teach Again and draw it your own way: Gimbal learns your hand.", win="Draw it in one line, without lifting your finger. Or draw it your own way in the field at the bottom of this tab and save it.")

# ---------------------------------------------------------------- Dock

COLORS = ["blue", "green", "yellow", "warm", "7A5BD0", "muted"]


def dock(y=150, extra=True, grow=None):
    out = glass(82, y, 128 if extra else 196, 26, 9)
    for i, c in enumerate(COLORS[:6]):
        big = grow(i) if grow else 15
        x = 90 + i * 20 + 7.5
        if isinstance(big, list): out.append(B([[t, x - v / 2] for t, v in big], [[t, y + 20 - v] for t, v in big], big, big, 4.5, c))
        else: out.append(B(x - big / 2, y + 20 - big, big, big, 4.5, c))
    if extra: out += glass(214, y, 64, 26, 9) + [T(246, y + 13, "10:00", 10)]
    return out


g = guide("dock", "How The Dock Works", "Your apps on glass, with live widgets next to them.")
step(g, "Click To Open", "Gimbal's Dock has the same apps as Apple's Dock, which goes away while Gimbal's is on. Click an app to open it. A dot below it means that it is open.",
     screen() + [w for w in window([[0, 137], [0.42, 137], [0.52, 96]], [[0, 160], [0.42, 160], [0.52, 36]], [[0, 0], [0.42, 0], [0.52, 168]], [[0, 0], [0.42, 0], [0.52, 100]], show(0.45), 5, True, 160)] + dock() + [dot(137.5, 173, 1.6, "hot", None, show(0.44)), ring(137, 163, 0.38), pointer([[0, 230], [0.33, 137], [0.7, 137]], [[0, 90], [0.33, 163], [0.7, 163]])],
     win="Gimbal's Dock floats above your taskbar with your apps. Click one to open it. A dot below it means that it is open.")
step(g, "Point And It Grows", "Apps near the pointer grow and show their name. Right-click one to keep it in the Dock, hide it or quit it.",
     screen() + dock(grow=lambda i: [[t / 10, round(15 + 13 * max(0, 1 - abs((95 + t * 11) - (97.5 + i * 20)) / 34), 1)] for t in range(11)]) + [T([[t / 10, 95 + t * 11] for t in range(11)], 138, "Notes", 9, "sand", show(0.35, 0.55)), T(97.5, 138, "Finder", 9, "sand", show(0, 0.1), None, "Mail"), pointer([[0, 95], [1, 205]], 166)],
     win="Apps near the pointer grow and show their name. Click the app in front again, and it goes down to the taskbar.")
step(g, "Use The Live Widgets", "Click a widget in the Dock and its card opens. Or scroll on it with two fingers: that sets the Timer, or the volume on Sound.",
     screen() + dock() + glass(196, 62, 100, 80, 14, show(0.4)) + [T(246, 92, "10:00", 22, "sand", show(0.4, 0.62)), T(246, 92, "25:00", 22, "sand", show(0.66)), B(222, 114, 48, 16, 8, "hot", None, show(0.4)), T(246, 122, "Start", 9, "ink", show(0.4)), ring(246, 163, 0.36), pointer([[0, 150], [0.3, 246], [0.8, 246]], [[0, 90], [0.3, 163], [0.8, 163]])],
     win="Click a widget in the Dock and its card opens, with your music, the battery or the time.")
step(g, "Downloads And Trash", "Click Downloads for your newest files, and drag one straight into an app. Drop a file on the Trash to throw it away.",
     screen() + dock(150, False) + glass(212, 150, 0.1, 0.1) + [B(222, 155, 15, 15, 4.5, "sand/0.85"), T(229.5, 162.5, "\u2193", 10, "ink"), B(248, 154, 14, 17, 4, "raised", "muted"), B(245, 152, 20, 2.6, 1.3, "muted")]
     + [B([[0, 120], [0.25, 120], [0.6, 246], [1, 246]], [[0, 60], [0.25, 60], [0.6, 150], [1, 150]], [[0, 26], [0.55, 26], [0.68, 8]], [[0, 32], [0.55, 32], [0.68, 10]], 4, "white", None, show(0, 0.64)), B(120, 60, 26, 32, 4, "white/0.18", "white/0.4"), pointer([[0, 136], [0.25, 136], [0.6, 258], [1, 258]], [[0, 80], [0.25, 80], [0.6, 162], [1, 162]])], only=MAC)
step(g, "Choose Apps, Size And Place", "In this tab you make it bigger, move it to a side, and choose your own apps and widgets. With Hides you choose if it makes room for your windows.",
     screen() + [B([[0, 105], [0.3, 105], [0.6, 82], [1, 82]], [[0, 157], [0.3, 157], [0.6, 143], [1, 143]], [[0, 150], [0.3, 150], [0.6, 196], [1, 196]], [[0, 20], [0.3, 20], [0.6, 34], [1, 34]], 10, "ink/0.72", "white/0.35")]
     + [B([[0, 112 + i * 23.5], [0.3, 112 + i * 23.5], [0.6, 91 + i * 31], [1, 91 + i * 31]], [[0, 161], [0.3, 161], [0.6, 149], [1, 149]], [[0, 12], [0.3, 12], [0.6, 22], [1, 22]], [[0, 12], [0.3, 12], [0.6, 22], [1, 22]], 5, c) for i, c in enumerate(COLORS)]
     + [B(100, 60, 160, 34, 9, "panel", "line"), T(110, 77, "Size", 10, "sand", None, "l"), B(144, 75.5, 104, 3, 1.5, "muted/0.5"), B(144, 75.5, [[0, 26], [0.3, 26], [0.6, 82], [1, 82]], 3, 1.5, "hot"), dot([[0, 170], [0.3, 170], [0.6, 226], [1, 226]], 77, 5.5, "white"), pointer([[0, 170], [0.3, 170], [0.6, 226], [1, 226]], 79)],
     win="In this tab you make it bigger, and choose your own apps and widgets. With Hide you choose if it makes room for your windows, and there is a switch that hides the Windows taskbar.")
tip(g, "The Dock moves out of the way when a window needs the room. Point at the bottom of the screen and it is back.")
tip(g, "Drop a file on an app in the Dock to open it with that app.", only=MAC)
help(g, "I see two Docks", "Switch on Hide Apple's Dock in this tab.", only=MAC)
help(g, "I want Apple's Dock back", "Switch the Dock off at the top of this tab. Apple's Dock comes back exactly the way it was.", only=MAC)
help(g, "I want my taskbar back", "Switch off Hide The Windows Taskbar, or switch the Dock off. It comes back at once.", only=WIN)
help(g, "The Dock is gone", "It hides when a window is in its place. Point at the bottom edge, or choose Never next to Hides.", win="It hides when a window is in its place. Point at the bottom edge, or choose Never next to Hide.")

# ---------------------------------------------------------------- Notch

g = guide("island", "How The Notch Works", "A glass pill at the top that shows what is going on.")
opened = lambda t0, t1=1.0: [B([[0, 145], [t0, 145], [t0 + 0.1, 102]] + ([[t1, 102], [min(1, t1 + 0.08), 145]] if t1 < 1 else []), 12, [[0, 70], [t0, 70], [t0 + 0.1, 156]] + ([[t1, 156], [min(1, t1 + 0.08), 70]] if t1 < 1 else []), [[0, 13], [t0, 13], [t0 + 0.1, 86]] + ([[t1, 86], [min(1, t1 + 0.08), 13]] if t1 < 1 else []), 9, "ink", "white/0.25")]
step(g, "Point At The Top", "Rest the pointer on the glass pill in the middle of the top of your screen. It opens. Move away, and it closes.",
     screen() + opened(0.35, 0.82) + [T(180, 58, "10:00", 24, "sand", show(0.46, 0.8)), B(160, 76, 40, 13, 6.5, "hot", None, show(0.46, 0.8)), T(180, 82.5, "Start", 8, "ink", show(0.46, 0.8)), pointer([[0, 240], [0.3, 182], [0.78, 182], [0.95, 240]], [[0, 130], [0.3, 18], [0.78, 18], [0.95, 130]])])
tabs = [B(108 + i * 17, 17, 13, 10, 5, "raised") for i in range(5)]
step(g, "Change Its Tab", "The small icons at the top of the open notch are its tabs: your music, a timer, notes, the battery and more. Click one.",
     screen() + [B(102, 12, 156, 86, 9, "ink", "white/0.25")] + tabs + [B([[0, 108], [0.34, 108], [0.42, 125], [0.68, 125], [0.76, 142], [1, 142]], 17, 13, 10, 5, "hot"),
        B(114, 40, 34, 34, 7, "warm", None, show(0, 0.32)), B(156, 46, 80, 6, 3, "sand/0.8", None, show(0, 0.32)), B(156, 58, 50, 5, 2.5, "muted/0.7", None, show(0, 0.32)), T(180, 60, "10:00", 24, "sand", show(0.4, 0.66)), T(180, 58, "80%", 24, "sand", show(0.74)), B(130, 78, 100, 5, 2.5, "muted/0.4", None, show(0.74)), B(130, 78, 80, 5, 2.5, "hot", None, show(0.74)),
        ring(131, 22, 0.34), ring(148, 22, 0.68), pointer([[0, 200], [0.3, 131], [0.55, 131], [0.65, 148]], [[0, 130], [0.3, 22], [0.55, 24], [0.65, 22]])])
step(g, "It Keeps You Posted", "Start a timer or a song and carry on. The closed notch keeps counting, or shows what plays.",
     screen() + window(70, 44, 220, 118, None, 7) + [B([[0, 145], [0.2, 145], [0.3, 128], [1, 128]], 12, [[0, 70], [0.2, 70], [0.3, 104], [1, 104]], 15, 7.5, "ink", "white/0.25"), dot(139, 19.5, 3.4, "hot", None, show(0.3))]
     + [T(212, 19.5, n, 9, "sand", show(0.3 + i * 0.17, 0.3 + (i + 1) * 0.17 - 0.03, 0.01) if i < 3 else show(0.81, 1, 0.01)) for i, n in enumerate(["9:59", "9:58", "9:57", "9:56"])])
step(g, "Small Signs", "Change the volume or the brightness, press Caps Lock, or plug in the charger: the notch shows it for a moment.",
     screen() + [B([[0, 145], [0.2, 145], [0.28, 110], [0.75, 110], [0.83, 145]], 12, [[0, 70], [0.2, 70], [0.28, 140], [0.75, 140], [0.83, 70]], [[0, 13], [0.2, 13], [0.28, 22], [0.75, 22], [0.83, 13]], 9, "ink", "white/0.25"), T(136, 23, "Volume", 9, "sand", show(0.28, 0.74)), B(166, 21, 74, 4, 2, "muted/0.4", None, show(0.28, 0.74)), B(166, 21, [[0, 24], [0.34, 24], [0.6, 60], [1, 60]], 4, 2, "hot", None, show(0.28, 0.74))]
     + key(158, 108, "+", 44, [(0.2, 0.26), (0.36, 0.42), (0.52, 0.58)], None, 34, 16), win="Change the volume, press Caps Lock, or plug in the charger: the notch shows it for a moment.")
step(g, "Park Your Files", "Drag files onto the notch and let go. They wait on the Shelf, until you drag them out again in another app.",
     screen() + opened(0.36) + [B(116, 34, 128, 52, 8, None, "muted/0.6", show(0.46), 1.2), T(180, 60, "Drop files here", 9, "muted", show(0.46, 0.58)), B([[0, 110], [0.18, 110], [0.55, 166], [0.68, 128]], [[0, 124], [0.18, 124], [0.55, 44], [0.68, 44]], 26, 32, 4, "white"), pointer([[0, 126], [0.18, 126], [0.55, 184], [0.75, 184], [0.95, 230]], [[0, 144], [0.18, 144], [0.55, 62], [0.75, 62], [0.95, 130]])], only=MAC)
tip(g, "In this tab you choose which widgets are in the notch, and in which order.", win="Under What It Opens you choose which widgets are in the notch.")
tip(g, "Does your Mac have a real notch? Gimbal's pill sits around it. On every other Mac it floats at the top.", only=MAC)
help(g, "It opens when I do not want it to", "Switch off Open When You Point. Then it only opens with a click.", win="Switch off Open On Hover. Then it only opens with a click.")
help(g, "It covers something at the top", "Make it narrower with Width in this tab.")

# ---------------------------------------------------------------- Widgets


def widget(x, y, w, h, kind, o=None):
    out = glass(x, y, w, h, 9, o)
    if not kind: return out
    cx, cy = off(x, w / 2), off(y, h / 2)
    if kind == "clock": out.append(T(cx, cy, "10:09", 20 if w > 60 else 12, "sand", o))
    if kind == "moon": out += [dot(cx, cy, 11, "sand/0.9", None, o), dot(off(cx, 5), off(cy, -2), 9, "ink/0.75", None, o)]
    if kind == "ring": out += [dot(cx, cy, 12, None, "hot", o, 2.4), T(cx, cy, "80", 9, "sand", o)]
    if kind == "bars": out += [B(off(x, 10 + i * 7), off(y, h - 10 - v), 4, v, 2, "hot", None, o) for i, v in enumerate((8, 16, 11, 20))]
    return out


g = guide("widgets", "How Widgets Work", "Live cards on your desktop, wherever you want them.")
step(g, "Add One", "Choose a widget below in this tab, and press Small, Medium or Large. It lands on a free place on your desktop.",
     screen() + widget(50, 30, 88, 42, "clock") + widget(50, 78, 42, 42, "ring", show(0.45)) + [B(170, 60, 130, 74, 10, "panel", "line"), dot(186, 78, 6, "hot"), T(198, 78, "Battery", 11, "sand", None, "l")]
     + [dict(e, only=MAC) for e in button(180, 102, 36, "Small", True, 16, 8) + button(220, 102, 36, "Medium", False, 16, 7.5) + button(260, 102, 34, "Large", False, 16, 8)] + [dict(e, only=WIN) for e in button(180, 102, 36, "Add", True, 16, 8)] + [ring(198, 110, 0.4), pointer([[0, 260], [0.34, 200], [0.75, 200]], [[0, 160], [0.34, 111], [0.75, 111]])],
     win="Press Add on a widget below in this tab. It lands on a free place on your desktop.")
mx, my = [[0, 98], [0.25, 98], [0.6, 226], [1, 226]], [[0, 78], [0.25, 78], [0.6, 30], [1, 30]]
step(g, "Move It", "Drag a widget over your desktop. It lines up with the others when you let go. You can also drag it on the small map in this tab.",
     screen() + widget(50, 30, 88, 42, "clock") + widget(50, 78, 42, 42, "ring") + [B(226, 30, 42, 42, 9, None, "white/0.5", show(0.35, 0.62), 1.2)] + widget(mx, my, 42, 42, "moon") + [pointer(off(mx, 24), off(my, 26))])
step(g, "Change Or Remove It", "Right-click a widget for another size, to lock everything in place, or to remove it. On the map in this tab a click also lets you turn it into another widget.",
     screen() + widget(50, 30, [[0, 42], [0.62, 42], [0.72, 88]], 42, "", None) + [T(71, 51, "10:09", 12, "sand", show(0, 0.62)), T(94, 51, "10:09", 20, "sand", show(0.72)), B(84, 60, 84, 66, 7, "raised", "line", show(0.3, 0.62)), B(87, 77, 78, 14, 4, "hot", None, show(0.46, 0.62))]
     + [T(94, 70 + i * 14, n, 8.5, "sand", show(0.3, 0.62), "l") for i, n in enumerate(["Small", "Medium", "Large", "Remove"])] + [ring(80, 58, 0.26), ring(110, 84, 0.58), pointer([[0, 200], [0.24, 80], [0.36, 80], [0.5, 110], [0.7, 110], [0.95, 200]], [[0, 140], [0.24, 58], [0.36, 58], [0.5, 84], [0.7, 84], [0.95, 140]])],
     win="Right-click a widget for another size, or to remove it. On the map in this tab a click also lets you turn it into another widget.")
step(g, "Choose What It Shows", "At the bottom of this tab you choose your city, the days to count down to, the folder of your photos and more.",
     screen() + widget(62, 62, 88, 74, "") + [T(106, 84, "New Year", 10, "muted", show(0, 0.6)), T(106, 108, "7 days", 18, "sand", show(0, 0.6)), T(106, 84, "Holiday", 10, "muted", show(0.64)), T(106, 108, "42 days", 18, "sand", show(0.64)),
        B(176, 62, 126, 74, 10, "panel", "line"), T(186, 78, "Countdown", 9.5, "sand", None, "l"), B(186, 92, 106, 17, 5, "raised", "hot"), T(193, 100.5, "New Year", 9, "sand", show(0, 0.3), "l")] + [T(193, 100.5, "Holiday"[:i + 1], 9, "sand", show(0.34 + i * 0.035, 0.34 + (i + 1) * 0.035 if i < 6 else 1, 0.004), "l") for i in range(7)],
     win="At the bottom of this tab you choose the clocks, the day to count down to, and how far the music buttons jump.")
tip(g, "Press F11 to see your desktop, and F11 again to go back.", only=MAC)
tip(g, "Lock keeps widgets where they are, so you cannot drag one by accident.", win="Click the empty desktop, or press Windows+D, to see them all. Press Windows+D again to go back.")
tip(g, "The battery stays happy: a widget only looks things up while you can see it.", only=MAC)
help(g, "My widgets are gone", "They are behind your windows. Press F11 to look at your desktop, and see if Desktop Widgets is on.", win="They are behind your windows, on the desktop itself. See if Desktop Widgets is on.")
help(g, "A widget stays empty", "Up Next needs your calendar and Mirror your camera. macOS asks the first time. Said no by accident? Change it in System Settings, Privacy & Security.", only=MAC)

# ---------------------------------------------------------------- Menu bar

g = guide("menuBar", "How The Menu Bar Works", "Small live figures at the top right of your screen.", only=MAC)
big = [B(24, 20, 312, 26, 8, "ink", "line"), T(36, 33, "Finder   File   Edit   View", 9.5, "muted", None, "l")]
step(g, "Choose Your Figures", "Pick what you want to see in this tab: the processor, your internet speed, a timer, the battery and more. Two or three is best.",
     [B(0, 0, W, H, 0, "wall")] + big + [T(312, 33, "10:09", 10), T(276, 33, "12%", 10, "sand"), dot(256, 33, 3.4, "hot"), T(226, 33, "8 MB", 10, "sand", show(0.45)), dot(203, 33, 3.4, "hot", None, show(0.45)),
        B(60, 74, 240, 96, 12, "panel", "line"), T(76, 94, "In Your Menu Bar", 11, "sand", None, "l")] + button(76, 112, 62, "Activity", True, 20, 9) + button(144, 112, 62, "Network", False, 20, 9) + [B(144, 112, 62, 20, 10, "hot", None, show(0.44)), T(175, 122, "Network", 9, "ink", show(0.44))] + button(212, 112, 62, "Timer", False, 20, 9) + [ring(175, 122, 0.4), pointer([[0, 250], [0.34, 176], [0.75, 176]], [[0, 160], [0.34, 124], [0.75, 124]])])
step(g, "Click One For Its Card", "Every figure opens a card with more: what uses your processor, how much you download, or the timer itself.",
     [B(0, 0, W, H, 0, "wall")] + big + [T(312, 33, "10:09", 10), T(276, 33, "12%", 10), dot(256, 33, 3.4, "hot")] + glass(196, 54, 130, 112, 14, show(0.4)) + [T(210, 72, "Activity", 11, "sand", show(0.4), "l")]
     + [B(210 + i * 13, off(148, -v), 8, v, 3, "hot", None, show(0.44 + i * 0.03)) for i, v in enumerate((14, 26, 20, 40, 32, 50, 38, 24))] + [ring(270, 33, 0.36), pointer([[0, 150], [0.3, 270], [0.8, 270]], [[0, 150], [0.3, 34], [0.8, 34]])])
step(g, "Figure, Graph Or Both", "Shows at the top of this tab chooses between a figure, a small graph, or both.",
     [B(0, 0, W, H, 0, "wall")] + big + [T(312, 33, "10:09", 10), T(276, 33, "12%", 10, "sand", show(0, 0.3)), T(276, 33, "12%", 10, "sand", show(0.68))] + [B(x + i * 5, off(39, -v), 3.4, v, 1.4, "hot", None, o) for x, o in ((266, show(0.34, 0.64)), (238, show(0.68))) for i, v in enumerate((5, 9, 7, 12, 8))]
     + [B(60, 88, 240, 40, 12, "panel", "line"), T(76, 108, "Shows", 10.5, "sand", None, "l"), B(124, 97, 164, 22, 7, "raised"), B([[0, 126], [0.28, 126], [0.34, 180], [0.62, 180], [0.68, 234]], 99, 52, 18, 6, "hot")] + [T(152 + i * 54, 108, n, 9.5) for i, n in enumerate(["Figure", "Graph", "Both"])]
     + [ring(206, 108, 0.3), ring(260, 108, 0.64), pointer([[0, 152], [0.26, 206], [0.5, 206], [0.6, 260]], [[0, 150], [0.26, 110], [0.5, 110], [0.6, 110]])])
tip(g, "Hold \u2318 and drag a figure to give it another place in the menu bar.")
help(g, "I do not see my figures", "Your menu bar is full, and macOS hides what does not fit. Choose fewer figures, or switch off Symbols.")

# ---------------------------------------------------------------- Windows

g = guide("windows", "How Windows Work", "Put every window in its place without dragging corners.")


def combo(keys, y=168, down=(), win=None, x=None):
    """A row of keys in the middle, below the screen."""
    wide = 34
    names, others = keys, win or keys
    left = x if x is not None else (W - len(names) * (wide + 5) + 5) / 2
    return [e for i, n in enumerate(names) for e in key(left + i * (wide + 5), y, n, wide, down, others[i] if win else None, 30, 13 if len(n) < 3 else 9.5)]


step(g, "Half A Screen", "Press \u2303\u2325\u2190 and the window in front glides to the left half. With \u2192 it goes right, \u2191 is the top half and \u2193 the bottom half.",
     screen() + window([[0, 100], [0.3, 100], [0.5, 42], [1, 42]], [[0, 44], [0.3, 44], [0.5, 25], [1, 25]], [[0, 150], [0.3, 150], [0.5, 137], [1, 137]], [[0, 100], [0.3, 100], [0.5, 140], [1, 140]], None, 5, True, 130) + combo(["\u2303", "\u2325", "\u2190"], 168, [(0.26, 0.42)], ["Ctrl", "Alt", "\u2190"]),
     win="Press Ctrl+Alt+Left and the window in front glides to the left half. Right, Up and Down do the other halves.")
step(g, "Press Again For More", "Press the same keys again: the half becomes two thirds, and then one third.",
     screen() + window(42, 25, [[0, 137], [0.2, 137], [0.32, 183], [0.55, 183], [0.67, 91], [1, 91]], 140, None, 6, True, 90) + combo(["\u2303", "\u2325", "\u2190"], 168, [(0.16, 0.26), (0.5, 0.6)]), only=MAC)
step(g, "Corners And Thirds", "Ctrl+Alt with U, I, J or K puts a window in a corner: they lie on your keyboard the way the corners lie on your screen. With 1, 2 or 3 it takes a third.",
     screen() + window([[0, 42], [0.22, 42], [0.32, 181], [0.72, 181], [0.82, 42]], [[0, 25], [0.47, 25], [0.57, 97], [0.72, 97], [0.82, 25]], 137, 68, None, 3) + [T(180, 202, "U   I   J   K", 8, "muted")] + combo(["Ctrl", "Alt", "U"], 164, [(0.02, 0.1), (0.2, 0.28), (0.45, 0.53), (0.7, 0.78)]), only=WIN)
step(g, "Drag To An Edge", "Drag a window to the side of your screen until you see glass, and let go. Corners make quarters, the top fills the screen, and the bottom gives thirds.",
     screen() + [B([[0, 260], [0.42, 260], [0.52, 181]], 25, [[0, 60], [0.42, 60], [0.52, 137]], 140, 8, "white/0.22", "white/0.7", show(0.44, 0.7))] + window([[0, 80], [0.15, 80], [0.42, 215], [0.68, 215], [0.78, 181]], [[0, 50], [0.15, 50], [0.42, 60], [0.68, 60], [0.78, 25]], [[0, 100], [0.68, 100], [0.78, 137]], [[0, 74], [0.68, 74], [0.78, 140]], None, 4, True, 100)
     + [pointer([[0, 130], [0.15, 130], [0.42, 316], [0.8, 316]], [[0, 56], [0.15, 56], [0.42, 66], [0.8, 66]])], only=MAC)
step(g, "Pick Any Size On The Grid", "Press \u2303\u2325Space. Drag over the dots, and the window takes exactly that part of your screen.",
     screen() + window([[0, 60], [0.78, 60], [0.88, 135]], [[0, 90], [0.78, 90], [0.88, 25]], [[0, 90], [0.78, 90], [0.88, 184]], [[0, 60], [0.78, 60], [0.88, 93]], show(0), 3, True, 90) + glass(120, 46, 120, 90, 12, show(0.15, 0.76)) + [B(151, 57, [[0, 12], [0.3, 12], [0.62, 78]], [[0, 12], [0.3, 12], [0.62, 46]], 5, "hot/0.45", "hot", show(0.3, 0.76))] + [dot(137 + i * 17.2, 63 + j * 18.6, 2.4, "sand/0.8", None, show(0.15, 0.76)) for i in range(6) for j in range(4)]
     + [pointer([[0, 157], [0.3, 157], [0.62, 226]], [[0, 63], [0.3, 63], [0.62, 100]], show(0.18, 0.78))] + combo(["\u2303", "\u2325", "Space"], 168, [(0.08, 0.16)]), only=MAC)
step(g, "Two Next To Each Other", "Press \u2303\u2325B. The window in front goes to the right, and the one behind it stands next to it.",
     screen() + window([[0, 70], [0.35, 70], [0.52, 42]], [[0, 40], [0.35, 40], [0.52, 25]], [[0, 140], [0.35, 140], [0.52, 137]], [[0, 90], [0.35, 90], [0.52, 140]], None, 5, False, 130) + window([[0, 130], [0.3, 130], [0.47, 181]], [[0, 62], [0.3, 62], [0.47, 25]], [[0, 140], [0.3, 140], [0.47, 137]], [[0, 90], [0.3, 90], [0.47, 140]], None, 4, True, 130) + combo(["\u2303", "\u2325", "B"], 168, [(0.22, 0.34)]), only=MAC)
step(g, "Save A Whole Desk", "Press \u2303\u2325\u21E71 to save where all your windows are. Later, \u2303\u23251 puts them all back. There are four desks.",
     screen() + [e for i, (x, y, w, h) in enumerate([(42, 25, 90, 140), (136, 25, 182, 68), (136, 97, 182, 68)]) for e in window([[0, x], [0.25, x], [0.4, x + (30, -20, 24)[i]], [0.62, x + (30, -20, 24)[i]], [0.78, x]], [[0, y], [0.25, y], [0.4, y + (16, 22, -30)[i]], [0.62, y + (16, 22, -30)[i]], [0.78, y]], w, h, None, 2, i == 0)] + [B(140, 86, 80, 24, 12, "hot", None, show(0.08, 0.24)), T(180, 98, "Desk 1 saved", 9.5, "ink", show(0.08, 0.24))]
     + [e for i, (n, down) in enumerate([("\u2303", [(0.04, 0.14), (0.58, 0.68)]), ("\u2325", [(0.04, 0.14), (0.58, 0.68)]), ("\u21E7", [(0.04, 0.14)]), ("1", [(0.04, 0.14), (0.58, 0.68)])]) for e in key(104.5 + i * 39, 168, n, 34, down, None, 30, 13)], only=MAC, s=5.5)
step(g, "Put It Back", "Ctrl+Alt+Backspace gives the window back the place it had before. Ctrl+Alt+Enter fills the screen, and Ctrl+Alt+C puts it in the center.",
     screen() + window([[0, 42], [0.35, 42], [0.52, 100]], [[0, 25], [0.35, 25], [0.52, 50]], [[0, 276], [0.35, 276], [0.52, 160]], [[0, 140], [0.35, 140], [0.52, 90]], None, 5, True, 150) + combo(["Ctrl", "Alt", "Back"], 168, [(0.28, 0.4)]), only=WIN)
step(g, "Choose Your Own Keys", "Every place is in the list below, with its shortcut. Click one and press the keys you like better.",
     screen() + [B(70, 34, 220, 122, 10, "panel", "line")] + [e for i, (n, k, wk) in enumerate([("Left Half", "\u2303\u2325\u2190", "Ctrl+Alt+Left"), ("Right Half", "\u2303\u2325\u2192", "Ctrl+Alt+Right"), ("Center", "\u2303\u2325C", "Ctrl+Alt+C")]) for e in (B(80, 44 + i * 36, 200, 30, 7, "raised"), B(88, 51 + i * 36, 24, 16, 3, None, "muted"), B((90, 100.5, 95)[i], 53 + i * 36, (9.5, 9.5, 14)[i], 12, 1.5, "hot"), T(120, 59 + i * 36, n, 9.5, "sand", None, "l"), B(204, 51 + i * 36, 68, 16, 5, "ink", "line"))]
     + [T(238, 59 + i * 36, k, 9, "sand", None if i != 2 else show(0, 0.4), None, wk if i != 2 else "Ctrl+Alt+C") if i != 2 else T(238, 131, "\u2303\u2325C", 9, "sand", show(0, 0.4), None, "Ctrl+Alt+C") for i, (k, wk) in enumerate([("\u2303\u2325\u2190", "Ctrl+Alt+\u2190"), ("\u2303\u2325\u2192", "Ctrl+Alt+\u2192"), ("", "")])]
     + [B(204, 123, 68, 16, 5, None, "hot", show(0.38, 0.75), 1.4), T(238, 131, "Press Keys", 8, "hot", show(0.42, 0.62)), T(238, 131, "\u2303\u2325M", 9, "sand", show(0.66), None, "Ctrl+Alt+M"), ring(238, 131, 0.36), pointer([[0, 160], [0.3, 240], [0.8, 240]], [[0, 170], [0.3, 133], [0.8, 133]])])
tip(g, "Hold \u2303\u2325 and drag a window by any spot, not only its top. With the right button you resize it.", only=MAC)
tip(g, "\u2303\u2325\u21A9 fills the screen, and \u2303\u2325\u232B puts the window back where it was.", only=MAC)
tip(g, "Drag a window to an edge and Windows shows its own preview. The shortcuts of Gimbal also do thirds, and Ctrl+Alt+Backspace puts a window back where it was.", only=WIN)
help(g, "The keys do nothing", "Gimbal needs Accessibility for this. Look at the top of this window: if there is a bar about it, follow that.", win="Another app may already use that shortcut. Gimbal says so below it: choose another one.")
help(g, "I see two previews when I drag", "macOS 15 has its own window tiling. Switch that off in System Settings, Desktop & Dock.", only=MAC)

# ---------------------------------------------------------------- Clipboard

g = guide("clipboard", "How The Clipboard Works", "Everything you copied, still there when you need it.")


def history(o=None, chosen=0, rows=("Meet at 7?", "github.com", "#E0452B", "Shopping list"), pin=None, y=34):
    out = glass(88, y, 184, 132, 13, o) + [B(98, y + 9, 164, 17, 8, "raised", "line", o)]
    if isinstance(chosen, list): out.append(B(96, [[t, y + 33 + v * 23] for t, v in chosen], 168, 20, 6, "hot", None, o))
    else: out.append(B(96, y + 33 + chosen * 23, 168, 20, 6, "hot", None, o))
    for i, r in enumerate(rows): out += [dot(107, y + 43 + i * 23, 4, "warm", None, o), T(118, y + 43 + i * 23, r, 9.5, "sand", o, "l")]
    return out


step(g, "Copy The Way You Always Do", "Copy texts, links and pictures with \u2318C. Gimbal keeps every one of them, also when you copy something new.",
     screen() + window(50, 34, 120, 110, None, 0) + [B(60, 56 + i * 24, (84, 66, 76)[i], 6, 3, "sand/0.75") for i in range(3)] + [B(57, [[0, 51], [0.3, 51], [0.36, 75], [0.6, 75], [0.66, 99]], [[0, 90], [0.3, 90], [0.36, 72], [0.6, 72], [0.66, 82]], 16, 4, "hot/0.45")]
     + glass(196, 40, 112, 100, 12) + [e for i in range(3) for e in (B(206, 52 + (2 - i) * 28, 92, 20, 6, "raised", None, show(0.2 + i * 0.3)), B(214, 60 + (2 - i) * 28, (70, 54, 64)[i], 5, 2.5, "sand/0.8", None, show(0.2 + i * 0.3)))] + combo(["\u2318", "C"], 166, [(0.14, 0.2), (0.44, 0.5), (0.74, 0.8)], ["Ctrl", "C"]),
     win="Copy texts, links and pictures with Ctrl+C. Gimbal keeps every one of them, also when you copy something new.")
step(g, "Open Your History", "Press {clip} in any app. Your copies are there, the newest one on top.",
     screen() + window(52, 30, 256, 134, None, 5) + history(show(0.3, 0.9)) + [T(108, 51.5, "Search Everything You Copied", 8, "muted", show(0.3, 0.9), "l", "Search What You Copied")] + key(150, 166, "{clip}", 60, [(0.2, 0.32)], None, 30, 12, MAC) + key(130, 166, "{clip}", 100, [(0.2, 0.32)], None, 30, 11, WIN))
step(g, "Find It And Paste It", "Just start typing to search, or go down with the arrow keys. Return pastes it right where you were.",
     screen() + window(52, 30, 256, 134, None, 2) + [B(62, 70, 60, 5, 2.5, "sand/0.9", None, show(0.86))] + history(show(0, 0.8), [[0, 0], [0.3, 0], [0.36, 1], [0.5, 1], [0.56, 2]]) + [T(108, 51.5, "Search Everything You Copied", 8, "muted", show(0, 0.8), "l", "Search What You Copied")] + key(128, 166, "\u2193", 34, [(0.28, 0.35), (0.48, 0.55)]) + key(170, 166, "\u21A9", 62, [(0.74, 0.82)], "Enter", 30, 13),
     win="Just start typing to search, or go down with the arrow keys. Enter pastes it right where you were.")
step(g, "Pin What You Use A Lot", "Press Pin on a copy that you need often, such as your address. Pinned copies always stay. \u2318\u232B forgets the one you chose.",
     screen() + history() + [T(108, 51.5, "Search Everything You Copied", 8, "muted", None, "l", "Search What You Copied"), B(226, 70, 32, 14, 7, "ink/0.8", "white/0.4"), T(242, 77, "Pin", 8, "sand", show(0, 0.42)), T(242, 77, "\u2605", 9, "yellow", show(0.44)), ring(242, 77, 0.4), pointer([[0, 180], [0.34, 243], [0.8, 243]], [[0, 180], [0.34, 79], [0.8, 79]])],
     win="Press Ctrl+P on a copy that you need often, such as your address. Pinned copies always stay. Del forgets the one you chose.")
step(g, "Private Stays Private", "Gimbal skips what a password manager marks as secret, and forgets login codes after 10 minutes. Everything is locked with a key on your own Mac, and never leaves it.",
     screen() + [B(60, 62, 92, 66, 11, "panel", "line"), dot(106, 82, 8, None, "sand", None, 2.4), B(94, 82, 24, 18, 4, "sand"), T(106, 114, "Passwords", 9, "muted")] + glass(208, 62, 92, 66, 11) + [T(254, 95, "Clipboard", 10)] + [T([[0, 118], [0.2, 118], [0.45, 172], [0.6, 160], [0.75, 160]], 91, "\u2022\u2022\u2022\u2022\u2022\u2022", 15, "hot", show(0.1, 0.72)), B(181, 58, 3.4, 74, 1.7, "hot", None, show(0.36, 0.8)), T(182, 146, "Not kept", 10, "warm", show(0.48, 0.9))],
     win="Gimbal skips what a password manager marks as secret. Your history stays on this PC. After a restart it is only there if you switched that on, locked with your Windows account.")
tip(g, "\u21E7 with Return pastes only the text, without colors and big letters.", only=MAC)
tip(g, "\u23181 to \u23189 paste one of the first nine at once.", only=MAC)
tip(g, "Tap the left \u2318 key twice to open it, when you switch that on in this tab.", only=MAC)
tip(g, "Start typing as soon as it opens: it searches in everything you copied.", only=WIN)
help(g, "It opens but does not paste", "Pasting for you needs Accessibility. Without it, your choice is on the clipboard: press \u2318V yourself.", win="Some apps that run as an administrator do not let others paste. Your choice is on the clipboard: press Ctrl+V yourself.")
help(g, "Something is missing from the list", "Copies from password managers are never kept, and old ones go after the number of days that you chose.", win="Copies from password managers are never kept, and the oldest ones go when the list is full.")

# ---------------------------------------------------------------- Wallpapers

def hills(x, y, w, h, a, b, c, o=None, r=5, sun=True):
    """A small wallpaper."""
    return [B(x, y, w, h, r, a, None, o)] + ([dot(x + w * 0.68, y + h * 0.36, h * 0.13, "sand/0.9", None, o)] if sun else []) + [P([x, y + h * 0.62, x + w * 0.24, y + h * 0.46, x + w * 0.5, y + h * 0.68, x + w * 0.78, y + h * 0.5, x + w, y + h * 0.66, x + w, y + h - r, x + w - r, y + h, x + r, y + h, x, y + h - r], b, None, None, None, o, None, None, 1),
            P([x, y + h * 0.82, x + w * 0.34, y + h * 0.7, x + w * 0.66, y + h * 0.86, x + w, y + h * 0.76, x + w, y + h - r, x + w - r, y + h, x + r, y + h, x, y + h - r], c, None, None, None, o, None, None, 1)]


SETS = [("7A2417", "A93A22", "2A0F0C"), ("17324D", "25597A", "0B1A28"), ("2B4A2C", "4C7A45", "132313"), ("4A2A63", "7B4A9C", "1E1030")]
g = guide("wallpapers", "How Wallpapers Work", "Wallpapers that Gimbal draws for exactly your screen.")
step(g, "Click One", "Choose one of the 30 drawings, then click a color. It is on your desktop at once.",
     screen(False) + hills(38, 12, 284, 172, *SETS[0]) + hills(38, 12, 284, 172, *SETS[1], show(0.45)) + glass(62, 122, 236, 50, 10) + [e for i, c in enumerate(SETS) for e in hills(70 + i * 56, 129, 52, 36, *c, None, 5)] + [B(124, 127, 56, 40, 7, None, "white", show(0.42), 1.6), ring(152, 147, 0.4), pointer([[0, 240], [0.34, 152], [0.8, 152]], [[0, 70], [0.34, 149], [0.8, 149]])],
     win="Choose a color, click a wallpaper in this tab, and it is on your desktop at once.")
step(g, "Let It Change By Itself", "Give the ones you like a star. Then choose Every Hour, Every Day or On Wake, and Gimbal picks the next one from your stars.",
     screen(False) + hills(38, 12, 284, 172, *SETS[0]) + hills(38, 12, 284, 172, *SETS[1], show(0.36, 0.66)) + hills(38, 12, 284, 172, *SETS[2], show(0.7)) + glass(122, 26, 116, 30, 12) + [T(180, 41, "Every Day", 11)] + [dict(T(140 + i * 40, 156, "\u2605", 20, "yellow", show(0.02 + i * 0.05)), only="mac") for i in range(3)],
     win="Switch on A New One Every Day, and you wake up to another wallpaper.")
step(g, "Light By Day, Dark By Night", "With Light And Dark Pairs, the same picture gets light colors by day and dark colors at night, together with your Mac.",
     screen(False) + hills(38, 12, 284, 172, "E8C9A8", "D9A06F", "B4693F", None, 5, False) + hills(38, 12, 284, 172, "171327", "2C2247", "0B0914", show(0.5)) + [dot(110, [[0, 60], [0.35, 60], [0.5, 130]], 13, "yellow", None, show(0, 0.42)), T(180, 40, "Day", 12, "ink", show(0, 0.44)), T(180, 40, "Night", 12, "sand", show(0.54))], only=MAC)
step(g, "Use Your Own", "Press My Own Picture for a photo of yourself, or Draw New Ones for a fresh set that nobody else has.",
     screen(False) + hills(38, 12, 284, 172, *SETS[3]) + hills(38, 12, 284, 172, *SETS[2], show(0.48)) + glass(90, 70, 180, 40, 13) + button(100, 80, 78, "Draw New Ones", True, 20, 8.5) + button(184, 80, 78, "My Own Picture", False, 20, 8.5) + [ring(139, 90, 0.42), pointer([[0, 230], [0.36, 140], [0.8, 140]], [[0, 160], [0.36, 92], [0.8, 92]])], only=MAC)
step(g, "Draw New Ones", "Every drawing can fall out in 999 ways. Press Draw New Ones until you see one you like.",
     screen(False) + hills(38, 12, 284, 172, *SETS[3]) + hills(38, 12, 284, 172, *SETS[2], show(0.48)) + glass(118, 70, 124, 40, 13) + button(130, 80, 100, "Draw New Ones", True, 20, 9) + [ring(180, 90, 0.42), pointer([[0, 240], [0.36, 181], [0.8, 181]], [[0, 160], [0.36, 92], [0.8, 92]])], only="win")
tip(g, "They are drawn for the exact size of your screen, so they are never blurry.")
tip(g, "Every Space puts the same wallpaper on all of your desktops.", only=MAC)
help(g, "My wallpaper changed and I want the old one", "Gimbal never deletes a picture of yours. Choose it again in System Settings, Wallpaper, or with My Own Picture.", win="Gimbal never deletes a picture of yours. Choose it again in Settings, Personalization, Background.")

# ---------------------------------------------------------------- Files

g = guide("files", "How Files Works", "Find, look, move and clean up, faster than in the Finder.", only=MAC)


def browser(x=52, y=20, w=256, h=140, side=True):
    out = [B(x, y, w, h, 9, "panel", "line"), dot(x + 9, y + 9, 2.3, "hot"), dot(x + 17, y + 9, 2.3, "yellow"), dot(x + 25, y + 9, 2.3, "green")]
    if side: out += [B(x + 6, y + 18, 48, h - 24, 6, "raised/0.8")] + [B(x + 12, y + 26 + i * 12, (34, 26, 30, 22)[i], 5, 2.5, "muted/0.6") for i in range(4)]
    return out


def rows(x, y, w, names, sizes=None, chosen=None):
    out = [B(x - 4, off([[t, y + v * 17] for t, v in chosen], -7.5) if isinstance(chosen, list) else y + chosen * 17 - 7.5, w + 8, 15, 5, "hot")] if chosen is not None else []
    for i, n in enumerate(names): out += [B(x, y - 4 + i * 17, 9, 8, 2, "warm"), T(x + 14, y + i * 17, n, 9, "sand", None, "l")]
    for i, n in enumerate(sizes or []): out.append(T(x + w - 14, y + i * 17, n, 8.5, "sand/0.75"))
    return out


step(g, "Open It Anywhere", "Press {files} in any app. The sizes behind the folders are real: Gimbal counts what is inside. Click a file and you see it on the right.",
     screen() + browser() + rows(114, 46, 120, ["Photos", "Movies", "School", "Music"], ["14 GB", "32 GB", "210 MB", "6 GB"], [[0, 0], [0.4, 0], [0.46, 2]]) + [B(244, 38, 56, 114, 7, "raised"), B(251, 46, 42, 32, 4, "warm", None, show(0, 0.4)), B(251, 46, 42, 32, 4, "blue", None, show(0.46)), B(251, 86, 36, 4, 2, "muted/0.7"), B(251, 95, 26, 4, 2, "muted/0.5"), ring(150, 80, 0.4), pointer([[0, 200], [0.34, 150], [0.8, 150]], [[0, 140], [0.34, 81], [0.8, 81]])] + key(146, 167, "{files}", 68, [(0.02, 0.1)], None, 28, 12))
step(g, "Move Fast With Keys", "Space shows a file big. Return gives it another name. \u2318\u2193 opens it, \u2318\u2191 goes one folder up, and \u2318Z takes back your last step.",
     screen() + browser() + rows(114, 46, 180, ["Beach.jpg", "Notes.txt", "Song.mp3"], ["4 MB", "2 KB", "8 MB"], 0) + [B(96, 32, 168, 112, 9, "blue", "white/0.4", show(0.28, 0.52)), dot(210, 62, 11, "yellow", None, show(0.28, 0.52)), P([96, 112, 150, 92, 200, 110, 264, 96, 264, 136, 257, 144, 103, 144, 96, 136], "warm", None, None, None, show(0.28, 0.52), None, None, 1), B(124, 38.5, 78, 15, 4, "white", "hot", show(0.72)), T(128, 46, "Holiday.jpg", 9, "black", show(0.78), "l")]
     + key(98, 167, "Space", 78, [(0.22, 0.28), (0.48, 0.54)], None, 28, 10) + key(184, 167, "\u21A9", 60, [(0.66, 0.73)], None, 28, 13))
step(g, "Two Folders At Once", "\u23182 puts two folders next to each other. Drag files from one to the other. Tab jumps to the other side.",
     screen() + browser(side=False) + [B(180, 38, 1.4, 114, 0.7, "line")] + rows(64, 50, 100, ["Beach.jpg", "Notes.txt", "Song.mp3"]) + rows(194, 50, 100, ["Backup", "Old"]) + [B([[0, 60], [0.25, 60], [0.6, 192], [1, 192]], [[0, 59], [0.25, 59], [0.6, 77], [1, 77]], 92, 15, 5, "hot/0.85"), T([[0, 78], [0.25, 78], [0.6, 210], [1, 210]], [[0, 67], [0.25, 67], [0.6, 85], [1, 85]], "Notes.txt", 9, "sand", None, "l"), pointer([[0, 100], [0.25, 100], [0.6, 240], [1, 240]], [[0, 68], [0.25, 68], [0.6, 87], [1, 87]])] + combo(["\u2318", "2"], 166, [(0.04, 0.12)]))
step(g, "Go Anywhere", "Press \u2318K and type: a folder, a path, or something to do. A few letters are enough.",
     screen() + browser() + rows(114, 46, 180, ["Beach.jpg", "Notes.txt"], ["4 MB", "2 KB"]) + glass(86, 40, 188, 96, 12, show(0.18)) + [B(96, 49, 168, 18, 8, "raised", "hot", show(0.18))] + [T(106, 58, "down"[:i + 1], 10, "sand", show(0.26 + i * 0.06, 0.26 + (i + 1) * 0.06 if i < 3 else 1, 0.004), "l") for i in range(4)] + [B(94, 74, 172, 18, 6, "hot", None, show(0.52)), T(106, 83, "Downloads", 10, "sand", show(0.5), "l"), T(106, 103, "Show Download Dates", 9.5, "muted", show(0.5), "l")] + combo(["\u2318", "K"], 166, [(0.1, 0.18)]))
step(g, "Make Room", "In that same list are What Takes Space, Large Files and Duplicates. Duplicates always leaves one copy, and everything goes to the Trash first.",
     screen() + browser(side=False) + [T(64, 48, "Duplicates", 11, "sand", None, "l")] + [e for i, n in enumerate(["Beach.jpg", "Beach copy.jpg", "Beach (2).jpg"]) for e in (B(64, 60 + i * 24, 232, 19, 6, "raised"), T(88, 69.5 + i * 24, n, 9.5, "sand", None, "l"), dot(75, 69.5 + i * 24, 5, None, "muted", None, 1.2))] + [dot(75, 93.5 + i * 24, 5, "hot", None, show(0.3 + i * 0.12)) for i in range(2)] + button(210, 136, 86, "Move To Trash", True, 17, 9) + [B(64, 84, 232, 43, 6, "panel", None, show(0.72)), T(180, 105, "8 MB free again", 11, "warm", show(0.76)), ring(253, 144, 0.68), pointer([[0, 170], [0.28, 77], [0.42, 77], [0.62, 254]], [[0, 170], [0.28, 94], [0.42, 118], [0.62, 146]])])
tip(g, "Choose a few files and press Return: you can rename them all in one go, with numbers behind them.")
tip(g, "\u21E7\u2318. shows the hidden files. In a git project, a letter marks what changed.")
tip(g, "\u2325\u2318C copies the path of a file.")
help(g, "A folder does not open", "macOS protects some folders. It asks the first time you open Desktop, Documents or Downloads: press Allow. For everything else, give Gimbal Files Full Disk Access in System Settings, Privacy & Security.")
help(g, "I moved something by accident", "Press \u2318Z in Files. Things in the Trash can come back too.")

# ---------------------------------------------------------------- Cargo

g = guide("cargo", "How Cargo Works", "Knows what every file is for, and packs it all for a new Mac.", only=MAC)


def cargo(room, body):
    names = ["Overview", "All Files", "Biggest", "Made By Claude", "Kept", "Pack"]
    return screen() + [B(48, 18, 264, 150, 9, "panel", "line"), B(53, 23, 72, 140, 7, "raised/0.8")] + [B(56, 32 + names.index(room) * 18, 66, 14, 5, "hot")] + [T(61, 39 + i * 18, n, 7, "ink" if n == room else "sand", None, "l") for i, n in enumerate(names)] + body


step(g, "See What Is On Your Mac", "Press {cargo}, or open Gimbal Cargo from Applications. Overview shows what takes your space, and what you can safely throw away.",
     cargo("Overview", [T(134, 36, "Your Mac", 12, "sand", None, "l"), B(134, 48, 166, 14, 7, "ink")] + [B(134 + x, 48, [[0, 0], [0.1 + i * 0.1, 0], [0.25 + i * 0.1, w]], 14, 3, c) for i, (x, w, c) in enumerate([(0, 60, "hot"), (62, 40, "warm"), (104, 26, "yellow")])]
           + [e for i, (n, z, c) in enumerate([("Your Files", "120 GB", "hot"), ("Apps", "64 GB", "warm"), ("Safe To Throw Away", "18 GB", "yellow")]) for e in (B(134, 72 + i * 29, 166, 23, 7, "raised"), dot(146, 83.5 + i * 29, 4, c), T(156, 83.5 + i * 29, n, 9, "sand", None, "l"), T(280, 83.5 + i * 29, z, 9, "muted"))]))
step(g, "Read What A File Is For", "Under All Files, every file and folder says what it is for in plain words. Not sure? Ask Claude copies a question that you can paste in Claude.",
     cargo("All Files", [e for i, (n, z) in enumerate([("Caches", "Apps make this again"), ("node_modules", "Parts of a project"), ("School", "Your own work"), ("Logs", "Old reports of apps")]) for e in (B(131, 28 + i * 31, 172, 26, 7, "raised"), B(138, 35 + i * 31, 12, 11, 3, "warm"), T(157, 36.5 + i * 31, n, 9, "sand", None, "l"), T(157, 47 + i * 31, z, 7.8, "hot", show(0.1 + i * 0.12), "l"))]))
glide = [[0, 0], [0.25, 0], [0.8, 5]]
step(g, "Choose A Lot, Slowly", "Hold \u2318 and press on a row. The choice glides down by itself until you let go, so you can read along. \u2318+ makes it faster and \u2318\u2212 slower.",
     cargo("Biggest", [e for i in range(6) for e in (B(131, 27 + i * 22, 172, 18, 6, "raised"), B(131, 27 + i * 22, 172, 18, 6, "hot", None, show(0.25 + i * 0.11)), B(140, 34 + i * 22, (92, 70, 84, 60, 78, 66)[i], 4, 2, "sand/0.85"), T(285, 36 + i * 22, ("9 GB", "6 GB", "4 GB", "2 GB", "1 GB", "900 MB")[i], 8, "sand"))]
           + [pointer(200, 38)]) + key(162, 170, "\u2318", 36, [(0.2, 0.86)], None, 28, 14))
step(g, "Check, Then Clean Up", "Press Move To Trash and Cargo first shows everything you chose, and what needs a second look. Changed your mind? Press Undo.",
     cargo("Biggest", [e for i in range(6) for e in (B(131, 27 + i * 22, 172, 18, 6, "raised"), B(131, 27 + i * 22, 172, 18, 6, "hot/0.8", None, show(0, 0.72)), B(140, 34 + i * 22, (92, 70, 84, 60, 78, 66)[i], 4, 2, "sand/0.85", None, show(0, 0.74)))]
           + [B(142, 54, 150, 76, 11, "ink", "warm/0.7", show(0.14, 0.7)), T(217, 74, "Move 6 Things To The Trash?", 9, "sand", show(0.14, 0.7)), T(217, 89, "22.9 GB", 11, "warm", show(0.14, 0.7)), B(152, 104, 58, 17, 8.5, "raised", "line", show(0.14, 0.7)), T(181, 112.5, "Cancel", 8.5, "sand", show(0.14, 0.7)), B(218, 104, 66, 17, 8.5, "hot", None, show(0.14, 0.7)), T(251, 112.5, "Move To Trash", 8.2, "ink", show(0.14, 0.7)), T(217, 88, "22.9 GB in the Trash", 11, "sand", show(0.8)), ring(251, 112, 0.64), pointer([[0, 200], [0.5, 252], [0.9, 252]], [[0, 150], [0.5, 114], [0.9, 114]])]))
step(g, "Keep What Matters", "Choose something in a list and press Keep. It gets a star, cannot go to the Trash by accident, and always comes along to your next Mac.",
     cargo("Kept", [e for i, n in enumerate(["School", "Photos", "Rocket Clock"]) for e in (B(131, 30 + i * 34, 172, 28, 7, "raised"), B(139, 38 + i * 34, 13, 12, 3, "warm"), T(160, 44 + i * 34, n, 10, "sand", None, "l"), T(288, 44 + i * 34, "\u2605", 14, "muted/0.4"), T(288, 44 + i * 34, "\u2605", 14, "yellow", show(0.2 + i * 0.22)))]))
box = [B(0, 0, 0, 0)]
step(g, "Move To A New Mac", "Connect a disk, open Pack and press Pack Now: what Claude made, its chats, what you kept and your folders. Every byte is read back and compared. On the new Mac you open Unpack.",
     [B(24, 40, 112, 72, 7, "black", "line"), B(29, 45, 102, 62, 3, "wall"), B(12, 114, 136, 6, 3, "raised", "line"), T(80, 134, "Your Mac", 10, "muted"), B(224, 40, 112, 72, 7, "black", "line"), B(229, 45, 102, 62, 3, "wall"), B(212, 114, 136, 6, 3, "raised", "line"), T(280, 134, "New Mac", 10, "muted"), B(150, 150, 60, 34, 7, "raised", "warm"), T(180, 175, "Disk", 9)]
     + [B([[0, 50 + i * 26], [0.08 + i * 0.05, 50 + i * 26], [0.3 + i * 0.05, 158 + i * 15], [0.52 + i * 0.05, 158 + i * 15], [0.76 + i * 0.05, 250 + i * 26], [1, 250 + i * 26]], [[0, 66], [0.08 + i * 0.05, 66], [0.3 + i * 0.05, 150], [0.52 + i * 0.05, 150], [0.76 + i * 0.05, 66], [1, 66]], 13, 13, 4, c, "white/0.4") for i, c in enumerate(["hot", "warm", "yellow"])] + [T(180, 24, "Packed and checked", 11, "warm", show(0.46, 0.66)), T(180, 24, "Everything is home", 11, "warm", show(0.92))], s=6, still=0.5)
tip(g, "Coming from an Intel Mac? Unpack gets the newest version of your apps, made for the M chip.")
tip(g, "Cargo lives in Gimbal and as an app of its own, Gimbal Cargo. It is the same one.")
tip(g, "Things in iCloud are also on your other devices. Cargo warns you before you throw one away.")
help(g, "It says that a folder does not open", "Press Allow In System Settings, and give Gimbal Cargo Full Disk Access. Without it, macOS hides a few folders.")
help(g, "Is Safe To Throw Away really safe?", "Those are copies that apps make again by themselves. An app may start a bit slower once. And it all goes to the Trash first, so nothing is gone right away.")

# ---------------------------------------------------------------- Color Scan


def scan(o=None):
    return [B(20, 8, 320, 184, 10, "white", None, o)]


def swatch(x, y, c="E0452B", o=None):
    """Something to hold up: a piece of cloth in a hand."""
    return [B(x, y, 58, 58, 8, c, "black/0.25", o), B(off(x, 14), off(y, 44), 13, 34, 6.5, "warm", None, o), B(off(x, 30), off(y, 46), 13, 32, 6.5, "warm", None, o)]


g = guide("colors", "How Color Scan Works", "Hold something up, and its color is yours.")
step(g, "Start A Scan", "Press Scan A Color, or {scan} in any app. The first time, Gimbal tells you if your Mac has a color sensor or uses the camera. Then your screen lights up.",
     screen() + [B(80, 60, 200, 74, 13, "panel", "line"), T(180, 82, "Color Scan", 13)] + button(130, 98, 100, "Scan A Color", True, 22, 10.5) + [B([[0, 180], [0.46, 180], [0.6, 20]], [[0, 100], [0.46, 100], [0.6, 8]], [[0, 0], [0.46, 0], [0.6, 320]], [[0, 0], [0.46, 0], [0.6, 184]], 10, "white", None, show(0.46)), dot(180, 40, 18, "E8E2DA", None, show(0.62)), T(180, 78, "Hold A Color Up Here", 13, "black", show(0.64)), ring(180, 109, 0.42), pointer([[0, 260], [0.36, 182], [0.5, 182]], [[0, 160], [0.36, 111], [0.5, 111]], show(0, 0.5))], win="Press Scan A Color, or {scan} in any app. Your screen lights up, so that the color can be seen well.", still=0.75)
hx, hy = [[0, 240], [0.1, 240], [0.4, 151], [1, 151]], [[0, 215], [0.1, 215], [0.4, 48], [1, 48]]
step(g, "Hold It In Front Of The Camera", "The camera is right above your screen, and the waves come out of it. With a color sensor, hold your sweater, book or leaf two or three fingers away. Without one, lay it on white paper and hold both up, so that you see white all around it.",
     scan() + [dot(180, 5, 2.6, "green")] + [dot(180, 60, 26 + i * 20, None, "E0452B/0.25", [[0, 0], [0.42 + i * 0.05, 0], [0.5 + i * 0.05, 1]], 1.6) for i in range(5)] + [dot(180, 60, 27, None, "muted/0.6", None, 1.4)] + swatch(hx, hy) + [T(180, 168, "Hold It Still", 13, "black", show(0.46)), T(180, 168, "Hold A Color Up Here", 13, "black", show(0, 0.4))], win="Lay your sweater, book or leaf on a white sheet of paper, and hold both in front of the webcam, so that you see white all around it.")
drop = [B(20, 8, 320, [[0, 0], [0.12, 0], [0.5, 184]], 10, "E0452B"), B(60, 8, 60, [[0, 0], [0.1, 0], [0.42, 184]], 28, "E0452B"), B(200, 8, 80, [[0, 0], [0.08, 0], [0.38, 184]], 36, "E0452B")]
step(g, "Watch It Flow", "The color runs down over your whole screen, in exactly the color of the code. That code is on your clipboard already: paste it anywhere.",
     scan() + drop + [T(180, 84, "#E0452B", 34, "white", show(0.56)), B(122, 116, 116, 22, 11, "white/0.22", "white/0.5", show(0.64)), T(180, 127, "#E0452B is copied", 10, "white", show(0.64))], still=0.8)
step(g, "Not Quite Right?", "Press Not Right, Scan Again, and the new scan takes its place in your history. Or move the sliders of Fine Tune. With Three Scans switched on, the best two of three count.",
     [B(20, 8, 320, 184, 10, "C9502F"), B(20, 8, 320, 184, 10, "E0452B", None, show(0.6)), T(180, 46, "#C9502F", 24, "white", show(0, 0.56)), T(180, 46, "#E0452B", 24, "white", show(0.62)), B(80, 74, 200, 68, 12, "black/0.25", "white/0.35")]
     + [e for i, n in enumerate(["Shade", "Strength", "Light"]) for e in (T(92, 90 + i * 18, n, 9, "white", None, "l"), B(146, 88.5 + i * 18, 122, 3, 1.5, "white/0.4"), dot([[0, 170 + i * 30], [0.3, 170 + i * 30], [0.55, (160, 236, 244)[i]], [1, (160, 236, 244)[i]]], 90 + i * 18, 4.6, "white"))] + [B(116, 156, 128, 20, 10, "white/0.22", "white/0.5"), T(180, 166, "Not Right, Scan Again", 9.5, "white")], win="Press Not Right, Scan Again, and the new scan takes its place in your history.")
step(g, "Use Your Color", "Set it as your wallpaper, save an A4 sheet to print, share the code, or copy a link to a page with everything about that color.",
     [B(20, 8, 320, 184, 10, "E0452B"), T(180, 30, "#E0452B", 20, "white")] + [B(48, 56, 104, 66, 7, "black/0.6", "white/0.6", show(0.1)), B(53, 61, 94, 56, 4, "F0603F", None, show(0.12)), T(100, 137, "Wallpaper", 10, "white", show(0.1)), B(176, 50, 54, 76, 3, "white", None, show(0.32)), B(181, 55, 44, 58, 2, "E0452B", None, show(0.34)), T(203, 119.5, "#E0452B", 6.4, "black", show(0.34)), T(203, 137, "A4", 10, "white", show(0.32)), dot(284, 88, 28, "white/0.2", "white/0.6", show(0.54)), T(284, 88, "\u2197", 24, "white", show(0.54)), T(284, 137, "Link", 10, "white", show(0.54))] + [B(110, 156, 140, 20, 10, "white/0.22", "white/0.5", show(0.7)), T(180, 166, "Share, print or paste", 9.5, "white", show(0.7))], still=0.85)
tip(g, "Gimbal sees what is at the top of your screen: a notch, its own black pill, or only a camera in the edge. The scan starts from there.", only=MAC)
tip(g, "The color sensor learns white paper once. If colors look off later, press Learn White Paper Again.", only=MAC)
tip(g, "Keep your brightness, Night Shift and True Tone as you like them. They are put back after every scan.", only=MAC)
tip(g, "Click the color or press Space to see nothing else. Esc closes Color Scan.")
tip(g, "Your last colors are at the bottom of the scan screen and in this tab.")
help(g, "The color is not right", "With the color sensor: hold it closer, and keep it still while the screen is dark. With the camera: use plain white paper, and keep shadows off it.", win="Use plain white paper, let it show on every side of the thing, and keep shadows off it.")
help(g, "It says that the camera is off", "Open System Settings, Privacy & Security, Camera, and switch on Gimbal Colors. Then scan again.", win="Open Settings, Privacy, Camera, and let desktop apps use the camera. Then scan again.")
help(g, "Is it exact enough for paint?", "The screen shows exactly the code. But it is no professional measuring device, so compare it with a real sample before you buy paint.")
help(g, "Does it keep pictures of me?", "No. Gimbal only reads a few dots, and never keeps or sends a picture. With the color sensor the camera stays off. Otherwise it goes off as soon as the scan is done.")
