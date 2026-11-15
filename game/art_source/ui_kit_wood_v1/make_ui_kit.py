"""Bo khung UI 9-slice kieu go (cam hung Stardew, ve moi) cho Uiters.
Xuat: atlas PNG kich thuoc that + JSON margin cho NinePatchRect + preview + mock HUD 640x360.
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]; FONT = sys.argv[2]; FONT_BIG = sys.argv[3]
os.makedirs(OUT, exist_ok=True)
C = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
INK, W_HI, W_LT, W_MD, W_DK = C("#222034"), C("#dfbf8a"), C("#c49a6c"), C("#987051"), C("#674c3b")
PAPER, PAPER_SH, PAPER_LT = C("#eee5cf"), C("#dfbf8a"), C("#eee5cf")
NAIL_L, NAIL_M, NAIL_D = C("#eee5cf"), C("#c49a6c"), C("#222034")
RED, RED_D, WHITE = C("#c46c56"), C("#914b4b"), C("#eee5cf")
BTN = {"normal": (C("#dfbf8a"), C("#eee5cf")), "hover": (C("#e5ac69"), C("#eee5cf")), "pressed": (C("#c49a6c"), C("#dfbf8a"))}
OK_L, OK_D = C("#a4bb72"), C("#527a49")
CLEAR = (0, 0, 0, 0)

def corner_cut(x, y, w, h, r=2):
    for cx, cy in ((x, y), (w - 1 - x, y), (x, h - 1 - y), (w - 1 - x, h - 1 - y)):
        if cx + cy < r: return "cut"
        if cx + cy == r: return "edge"
    return None

def wood_frame(w, h, open_bottom=False, nails=True, paper=PAPER):
    im = Image.new("RGBA", (w, h), CLEAR)
    for y in range(h):
        for x in range(w):
            cc = corner_cut(x, y, w, h + (8 if open_bottom else 0)) if not open_bottom or y < h - 3 else None
            if cc == "cut": continue
            d = min(x, y, w - 1 - x, (h - 1 - y) if not open_bottom else 99)
            top_left = (y <= x and y <= (h - 1 - y)) or (x < y and x <= (w - 1 - x) and x < (h - 1 - y))
            top_left = (y < h / 2 and y <= min(x, w - 1 - x)) or (x <= y and x < w / 2 and x <= h - 1 - y)
            if cc == "edge" or d == 0: col = INK
            elif d == 1: col = W_HI if top_left else W_MD
            elif d == 2: col = W_LT if top_left else W_MD
            elif d == 3: col = W_MD if top_left else W_DK
            elif d == 4: col = W_DK
            elif d == 5: col = INK
            elif d == 6: col = PAPER_SH if (y == 6 or x == 6) else paper
            else: col = paper
            im.putpixel((x, y), col)
    if nails:
        for nx, ny in ((2, 2), (w - 4, 2), (2, h - 4), (w - 4, h - 4)):
            if open_bottom and ny > h // 2: continue
            im.putpixel((nx, ny), NAIL_L); im.putpixel((nx + 1, ny), NAIL_M)
            im.putpixel((nx, ny + 1), NAIL_M); im.putpixel((nx + 1, ny + 1), NAIL_D)
    return im

def button(w, h, state):
    im = Image.new("RGBA", (w, h), CLEAR)
    top = 1 if state == "pressed" else 0
    face, hi = BTN[state]
    for y in range(top, h):
        for x in range(w):
            cc = corner_cut(x, y - top, w, h - top)
            if cc == "cut": continue
            d = min(x, y - top, w - 1 - x, h - 1 - y)
            if cc == "edge" or d == 0: col = INK
            elif y - top == 1: col = hi
            elif state != "pressed" and h - 1 - y <= 2: col = W_DK
            elif state == "pressed" and h - 1 - y == 1: col = W_DK
            else: col = face
            im.putpixel((x, y), col)
    return im

def slot(n=20):
    im = Image.new("RGBA", (n, n), CLEAR)
    for y in range(n):
        for x in range(n):
            d = min(x, y, n - 1 - x, n - 1 - y)
            if corner_cut(x, y, n, n, 1) == "cut": continue
            col = W_DK if d == 0 else (PAPER_SH if (x == 1 or y == 1) else PAPER_LT if d >= 2 else PAPER)
            if d == 0 and (x == n - 1 or y == n - 1): col = W_HI
            im.putpixel((x, y), col)
    return im

def tooltip(n=16):
    im = Image.new("RGBA", (n, n), CLEAR)
    for y in range(n):
        for x in range(n):
            cc = corner_cut(x, y, n, n, 1)
            if cc == "cut": continue
            d = min(x, y, n - 1 - x, n - 1 - y)
            im.putpixel((x, y), INK if d == 0 else (W_LT if d == 1 else PAPER_LT))
    return im

def bar(w, h, fill):
    im = Image.new("RGBA", (w, h), CLEAR)
    for y in range(h):
        for x in range(w):
            if corner_cut(x, y, w, h, 1) == "cut": continue
            d = min(x, y, w - 1 - x, h - 1 - y)
            if d == 0: col = INK
            elif fill: col = OK_D if y == h - 2 else OK_L
            else: col = W_DK
            im.putpixel((x, y), col)
    return im

def close_btn(n=13):
    im = button(n, n, "normal")
    for y in range(n):
        for x in range(n):
            p = im.getpixel((x, y))
            if p[3] and p not in (INK,): im.putpixel((x, y), RED_D if n - 1 - y <= 2 else RED)
    for i in range(3, n - 4):
        im.putpixel((i, i), WHITE); im.putpixel((n - 1 - i, i), WHITE)
    return im

def keycap(n=13):
    im = Image.new("RGBA", (n, n), CLEAR)
    for y in range(n):
        for x in range(n):
            cc = corner_cut(x, y, n, n, 1)
            if cc == "cut": continue
            d = min(x, y, n - 1 - x, n - 1 - y)
            im.putpixel((x, y), INK if d == 0 else (RED if n - 1 - y > 2 else RED_D))
    return im

def sun(n=11):
    im = Image.new("RGBA", (n, n), CLEAR); c = n // 2
    for y in range(n):
        for x in range(n):
            r2 = (x - c) ** 2 + (y - c) ** 2
            if r2 <= 6: im.putpixel((x, y), C("#ffd23f") if r2 <= 3 else C("#f39a1d"))
    for x, y in ((c, 0), (c, n - 1), (0, c), (n - 1, c), (1, 1), (n - 2, 1), (1, n - 2), (n - 2, n - 2)):
        im.putpixel((x, y), C("#f39a1d"))
    return im

# ---------- Atlas ----------
pieces = {
 "panel": (wood_frame(48, 48), [8, 8, 8, 8]),
 "dialogue": (wood_frame(48, 48, paper=PAPER_LT), [8, 8, 8, 8]),
 "tab_active": (wood_frame(24, 26, open_bottom=True, nails=False), [6, 6, 6, 0]),
 "tab_idle": (wood_frame(24, 22, nails=False, paper=PAPER_SH), [6, 6, 6, 6]),
 "button_normal": (button(32, 18, "normal"), [5, 4, 5, 5]),
 "button_hover": (button(32, 18, "hover"), [5, 4, 5, 5]),
 "button_pressed": (button(32, 18, "pressed"), [5, 4, 5, 5]),
 "slot": (slot(20), [4, 4, 4, 4]),
 "tooltip": (tooltip(16), [4, 4, 4, 4]),
 "bar_bg": (bar(32, 8, False), [3, 3, 3, 3]),
 "bar_fill": (bar(32, 8, True), [3, 3, 3, 3]),
 "close": (close_btn(13), [0, 0, 0, 0]),
 "keycap": (keycap(13), [4, 4, 4, 4]),
 "icon_sun": (sun(11), [0, 0, 0, 0]),
}
atlas = Image.new("RGBA", (128, 112), CLEAR)
layout = {"panel": (0, 0), "dialogue": (48, 0), "tab_active": (96, 0), "tab_idle": (96, 28),
          "button_normal": (0, 50), "button_hover": (34, 50), "button_pressed": (68, 50),
          "slot": (0, 72), "tooltip": (22, 72), "bar_bg": (40, 72), "bar_fill": (40, 82),
          "close": (74, 72), "keycap": (89, 72), "icon_sun": (104, 72)}
meta = {}
for k, (img, m) in pieces.items():
    x, y = layout[k]; atlas.alpha_composite(img, (x, y))
    meta[k] = {"region": [x, y, img.width, img.height], "patch_margin_ltrb": m}
atlas.save(f"{OUT}/ui_kit_wood_v1.png")
json.dump(meta, open(f"{OUT}/ui_kit_wood_v1.json", "w"), indent=1)

def nine(name, w, h):
    img, (l, t, r, b) = pieces[name]
    sw, sh = img.size; out = Image.new("RGBA", (w, h), CLEAR)
    xs = [(0, l, 0, l), (l, sw - r, l, w - r), (sw - r, sw, w - r, w)]
    ys = [(0, t, 0, t), (t, sh - b, t, h - b), (sh - b, sh, h - b, h)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            if sx1 > sx0 and sy1 > sy0 and dx1 > dx0 and dy1 > dy0:
                out.alpha_composite(img.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.NEAREST), (dx0, dy0))
    return out

# ---------- Mock HUD 640x360 ----------

class BMF:
    def __init__(self, path):
        self.chars = {}; self.img = None
        for line in open(path, encoding="utf-8"):
            if line.startswith("page"): self.img = Image.open(os.path.join(os.path.dirname(path), line.split('file="')[1].split('"')[0])).convert("RGBA")
            if line.startswith("char "):
                kv = dict(t.split("=") for t in line.split()[1:])
                self.chars[chr(int(kv["id"]))] = tuple(int(kv[k]) for k in ("x", "y", "width", "height", "xadvance"))
    def getlength(self, s): return sum(self.chars.get(c, self.chars["?"])[4] for c in s)
    def draw(self, im, xy, s, col):
        x, y = xy
        for c in s:
            gx, gy, gw, gh, adv = self.chars.get(c, self.chars["?"])
            g = self.img.crop((gx, gy, gx + max(gw, 1), gy + gh))
            tint = Image.new("RGBA", g.size, col); tint.putalpha(g.split()[3])
            im.alpha_composite(tint, (int(x), int(y) - 2)); x += adv
f = BMF(FONT); fb = BMF(FONT_BIG)
TXT, TXT2, SH = C("#3f3f55"), C("#987051"), C("#dfbf8a")
scene = Image.new("RGBA", (640, 360), C("#7fb84e"))
d = ImageDraw.Draw(scene); d.fontmode = "1"
for yy in range(0, 360, 16):
    for xx in range(0, 640, 16):
        if (xx * 7 + yy * 3) % 11 == 0: d.rectangle([xx + 5, yy + 6, xx + 6, yy + 7], fill=C("#6aa23f"))
d.rectangle([0, 214, 639, 272], fill=C("#d9c49a")); d.rectangle([0, 214, 639, 216], fill=C("#c4ad80"))
d.rectangle([180, 20, 460, 150], fill=C("#c9b79c")); d.rectangle([180, 140, 460, 150], fill=C("#a8957a"))
f.draw(scene, (268, 70), "Sảnh tòa A", C("#6b5a45"))
d.rectangle([292, 160, 348, 196], fill=C("#4a2c20")); d.rectangle([296, 164, 344, 172], fill=C("#f4ecd8"))
for i in range(7): d.rectangle([298 + i * 7, 164, 298 + i * 7, 170], fill=C("#2b1d2a"))

def text(img, xy, s, font=f, col=TXT, shadow=True):
    if shadow: font.draw(img, (xy[0] + 1, xy[1] + 1), s, SH)
    font.draw(img, xy, s, col)

sprite = Image.open(sys.argv[4]).crop((0, 0, 16, 32))
for (px, py, name) in ((312, 200, "Bạn"), (250, 214, "Minh Anh"), (390, 222, "Gia Huy")):
    scene.alpha_composite(sprite, (px, py))
    tw = int(f.getlength(name)); tag = nine("tooltip", tw + 8, 15)
    scene.alpha_composite(tag, (px + 8 - (tw + 8) // 2, py - 17)); text(scene, (px + 12 - (tw + 8) // 2, py - 17), name, shadow=False)
bub = nine("tooltip", 120, 17); scene.alpha_composite(bub, (198, 172)); text(scene, (203, 172), "ra sân bóng ko?", shadow=False)

# Goi y [E]
p = nine("panel", 116, 26); scene.alpha_composite(p, (262, 124))
k = pieces["keycap"][0]; scene.alpha_composite(k, (270, 130)); text(scene, (275, 129), "E", col=WHITE, shadow=False)
text(scene, (287, 129), "Chơi đàn")

# Cum dong ho goc tren phai
clk = nine("panel", 132, 64); scene.alpha_composite(clk, (500, 6))
text(scene, (512, 13), "T7, 15/11")
scene.alpha_composite(pieces["icon_sun"][0], (606, 16))
text(scene, (512, 30), "07:45 · Sáng")
text(scene, (512, 47), "8/20 · 34% khám phá", col=TXT2)

# Phong goc tren trai
rm = nine("panel", 150, 30); scene.alpha_composite(rm, (6, 6))
text(scene, (16, 13), "Phòng K7F2Q")
b = nine("button_normal", 40, 16); scene.alpha_composite(b, (106, 13)); text(scene, (112, 12), "Mã", shadow=False)

# Chat goc duoi trai
ch = nine("dialogue", 220, 84); scene.alpha_composite(ch, (6, 270))
text(scene, (16, 278), "Minh Anh: ra sân bóng ko?", shadow=False)
text(scene, (16, 293), "Gia Huy: đợi xíu nha", shadow=False)
text(scene, (16, 308), "Thu Trang đã vào phòng", col=C("#4f7a2a"), shadow=False)
inp = nine("slot", 200, 18); scene.alpha_composite(inp, (16, 327)); text(scene, (21, 328), "Enter để chat…", col=TXT2, shadow=False)

# Thanh emote giua duoi
eb = nine("panel", 176, 34); scene.alpha_composite(eb, (232, 320))
scene.alpha_composite(k, (240, 330)); text(scene, (245, 329), "T", col=WHITE, shadow=False)
for i in range(6):
    scene.alpha_composite(pieces["slot"][0], (258 + i * 22, 327))
# Menu nhanh goc duoi phai
for i, (kk, lb) in enumerate((("M", "Bản đồ"), ("Esc", "Menu"))):
    w = 70 if i == 0 else 62; x0 = 640 - 6 - 70 - 6 - 62 + (0 if i == 0 else 76)
    bb = nine("button_normal", w, 18); scene.alpha_composite(bb, (x0, 334)); text(scene, (x0 + 6, 334), f"{kk} {lb}", shadow=False)

scene.save(f"{OUT}/mock_hud_640x360.png")
scene.resize((1280, 720), Image.NEAREST).save(f"{OUT}/mock_hud_x2.png")

# Mock khung thoai + menu tab (nen toi)
dlg = scene.copy(); ov = Image.new("RGBA", dlg.size, (34, 32, 52, 150)); dlg.alpha_composite(ov)
menu = nine("panel", 400, 240); dlg.alpha_composite(menu, (120, 70))
tabs = ["Thẻ SV", "Bản đồ", "Bạn bè", "Xếp hạng", "Sổ tay", "Cài đặt"]
for i, t in enumerate(tabs):
    img = nine("tab_active" if i == 3 else "tab_idle", 58, 26 if i == 3 else 22)
    dlg.alpha_composite(img, (132 + i * 60, 46 if i == 3 else 50))
    tw = f.getlength(t); text(dlg, (132 + i * 60 + int(29 - tw / 2), 52), t, shadow=False)
dlg.alpha_composite(pieces["close"][0], (510, 62))
text(dlg, (140, 86), "Bảng xếp hạng · Piano", font=f)
rows = [("#1", "Minh Anh", "98.2%"), ("#2", "Gia Huy", "97.5%"), ("#3", "Thu Trang", "95.0%"), ("#4", "Bạn", "91.3%")]
for i, (r, n, s) in enumerate(rows):
    y = 110 + i * 26
    dlg.alpha_composite(nine("slot", 360, 22), (140, y))
    text(dlg, (148, y + 3), r, col=TXT2, shadow=False); text(dlg, (180, y + 3), n, shadow=False); text(dlg, (440, y + 3), s, shadow=False)
dlg.alpha_composite(nine("bar_bg", 200, 8), (140, 226)); dlg.alpha_composite(nine("bar_fill", 120, 8), (140, 226))
text(dlg, (348, 221), "Tuần này: 3 ngày nữa", col=TXT2, shadow=False)
bb = nine("button_hover", 96, 20); dlg.alpha_composite(bb, (404, 270)); text(dlg, (416, 271), "Chơi ngay", shadow=False)
dlg.resize((1280, 720), Image.NEAREST).save(f"{OUT}/mock_menu_tabs_x2.png")

# Preview atlas x4
pv = Image.new("RGBA", atlas.size, C("#7fb84e")); pv.alpha_composite(atlas)
pv.resize((atlas.width * 5, atlas.height * 5), Image.NEAREST).save(f"{OUT}/ui_kit_preview_x5.png")
print("ok")

# ================= v2: emote + man Vao game + Tao nhan vat =================
FB = BMF(FONT.replace("Regular", "Bold"))
SKIN, SKIN_D, FACE, FACE_D = C("#f6cfa6"), C("#e3a77d"), C("#e5ac69"), C("#c49a6c")
def ascii_img(rows, cmap):
    im = Image.new("RGBA", (len(rows[0]), len(rows)), CLEAR)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c in cmap: im.putpixel((x, y), cmap[c])
    return im
EMO_HELLO = ascii_img([
 "....####....","..##aaaa##..",".#aaaaaaaa#.",".#aa#aa#aa#.","#aaa#aa#aaa#","#aaaaaaaaaa#",
 "#aa#aaaa#aa#","#aaa####aaa#",".#aaaaaaaa#.",".#bbaaaabb#.","..##bbbb##..","....####...."],
 {"#": INK, "a": FACE, "b": FACE_D})
EMO_BYE = ascii_img([
 "..##.##.##..",".#ss#ss#ss#.",".#ss#ss#ss#m",".#ss#ss#ss#m",".#ssssssss#.","#s#sssssss#m",
 "#ss#ssssss#m",".#ss#sssss#.","..#sssssss#.","..#ddsssd#..","...######...","............"],
 {"#": INK, "s": SKIN, "d": SKIN_D, "m": W_MD})
EMOTES = [("Chào", EMO_HELLO), ("Tạm biệt", EMO_BYE)]
for nm, im in (("emote_hello", EMO_HELLO), ("emote_bye", EMO_BYE)):
    im.save(f"{OUT}/{nm}.png")

def btn_text(img, xy, w, label, state="normal", h=18, font=None):
    b = nine("button_" + state, w, h); img.alpha_composite(b, xy)
    font = font or f
    tw = int(font.getlength(label))
    text(img, (xy[0] + (w - tw) // 2, xy[1] + (1 if state == "pressed" else 0) + 1), label, font=font, shadow=False)

def centered(img, y, s, font, col=TXT, shadow=True, x0=0, w=640):
    tw = int(font.getlength(s)); text(img, (x0 + (w - tw) // 2, y), s, font=font, col=col, shadow=shadow)

def logo_img(s, scale=3):
    tw = FB.getlength(s)
    base = Image.new("RGBA", (tw + 2, 18), CLEAR)
    FB.draw(base, (1, 3), s, INK); FB.draw(base, (0, 2), s, W_HI)
    return base.resize((base.width * scale, base.height * scale), Image.NEAREST)

# ---- HUD v2: emote bar co icon + bong bong emote ----
hud = Image.open(f"{OUT}/mock_hud_640x360.png").convert("RGBA")
for i, (nm, ic) in enumerate(EMOTES):
    hud.alpha_composite(ic, (262 + i * 22, 331))
emb = nine("tooltip", 18, 18); hud.alpha_composite(emb, (388, 184)); hud.alpha_composite(EMO_BYE, (391, 187))
hud.resize((1280, 720), Image.NEAREST).save(f"{OUT}/mock_hud_x2.png")

# ---- Man 1: Vao game ----
s1 = Image.new("RGBA", (640, 360), C("#a9d3e8"))
d1 = ImageDraw.Draw(s1)
for cx, cy, cw in ((60, 40, 70), (420, 28, 90), (540, 70, 60), (250, 90, 50)):
    d1.rectangle([cx, cy, cx + cw, cy + 10], fill=C("#f4f8fb")); d1.rectangle([cx + 10, cy - 6, cx + cw - 16, cy], fill=C("#f4f8fb"))
d1.rectangle([0, 286, 639, 359], fill=C("#7fb84e")); d1.rectangle([0, 286, 639, 288], fill=C("#6aa23f"))
d1.rectangle([0, 300, 639, 330], fill=C("#d9c49a"))
for gx in (150, 470):
    d1.rectangle([gx, 170, gx + 20, 300], fill=C("#c9b79c")); d1.rectangle([gx, 170, gx + 20, 174], fill=C("#dfd2ba"))
d1.rectangle([140, 156, 500, 172], fill=C("#a8957a")); d1.rectangle([260, 150, 380, 172], fill=C("#8a7a63"))
text(s1, (296, 155), "UIT", font=FB, col=C("#eee5cf"), shadow=False)
lg = logo_img("UITERS", 4); s1.alpha_composite(lg, ((640 - lg.width) // 2, 22))
centered(s1, 98, "Đời sống sinh viên UIT · Online", FB, col=INK, shadow=False)
pnl = nine("panel", 250, 132); s1.alpha_composite(pnl, (195, 150))
centered(s1, 160, "Chào Uiter!", FB, x0=195, w=250)
centered(s1, 178, "Đăng nhập để nhận thẻ sinh viên", f, col=TXT2, shadow=False, x0=195, w=250)
btn_text(s1, (213, 198), 214, "Đăng nhập Google UIT", "hover", 20, FB)
btn_text(s1, (213, 224), 214, "Vào với tư cách khách", "normal", 20)
centered(s1, 252, "Chỉ nhận email @gm.uit.edu.vn", f, col=TXT2, shadow=False, x0=195, w=250)
text(s1, (8, 340), "v0.1", col=INK, shadow=False)
btn_text(s1, (566, 336), 66, "Cài đặt")
s1.resize((1280, 720), Image.NEAREST).save(f"{OUT}/mock_title_x2.png")

# ---- Man 2: Tao nhan vat ----
s2 = Image.new("RGBA", (640, 360), C("#7fb84e")); d2 = ImageDraw.Draw(s2)
d2.rectangle([0, 214, 639, 272], fill=C("#d9c49a")); d2.rectangle([180, 20, 460, 150], fill=C("#c9b79c"))
s2.alpha_composite(Image.new("RGBA", (640, 360), (34, 32, 52, 170)))
plate = nine("panel", 170, 26); s2.alpha_composite(plate, (235, 6)); centered(s2, 11, "Tạo nhân vật", FB)
comp = Image.open(sys.argv[4])
# Trai: xem truoc
lp = nine("panel", 150, 286); s2.alpha_composite(lp, (10, 40))
text(s2, (24, 50), "Xem trước", font=FB)
sl = nine("slot", 110, 160); s2.alpha_composite(sl, (30, 70))
big = comp.crop((0, 0, 16, 32)).resize((64, 128), Image.NEAREST); s2.alpha_composite(big, (53, 86))
btn_text(s2, (30, 238), 50, "<"); btn_text(s2, (90, 238), 50, ">")
text(s2, (52, 238 + 22), "Xoay", col=TXT2, shadow=False)
btn_text(s2, (30, 288), 110, "Ngẫu nhiên", "normal", 20)
# Giua: tuy bien
mp = nine("panel", 300, 286); s2.alpha_composite(mp, (170, 40))
def selector(y, label, value):
    text(s2, (186, y + 1), label, font=FB)
    btn_text(s2, (300, y), 18, "<"); btn_text(s2, (434, y), 18, ">")
    centered(s2, y + 1, value, f, col=TXT, shadow=False, x0=318, w=116)
def swatches(y, label, cols, sel=0):
    text(s2, (186, y + 1), label, font=FB)
    for i, h in enumerate(cols):
        x = 300 + i * 22; s2.alpha_composite(pieces["slot"][0], (x, y - 1))
        ImageDraw.Draw(s2).rectangle([x + 4, y + 3, x + 15, y + 14], fill=C(h))
        if i == sel: ImageDraw.Draw(s2).rectangle([x - 1, y - 2, x + 20, y + 19], outline=INK)
selector(56, "Kiểu tóc", "Ngắn gọn")
swatches(84, "Màu tóc", ["#2b1d2a", "#6e432b", "#9b6440", "#c99a5b", "#8a8f99", "#b5524a"], 2)
swatches(112, "Màu da", ["#f6cfa6", "#e3a77d", "#b9775a"], 0)
selector(142, "Áo", "Polo UIT")
selector(168, "Quần", "Jeans")
text(s2, (186, 196), "Phụ kiện", font=FB)
for i, (nm, cond) in enumerate((("Tai nghe", "Piano hạng A"), ("Băng đô", "20 quả bóng rổ"), ("Mũ tân SV", "Qua cổng lần đầu"))):
    y = 216 + i * 24; s2.alpha_composite(nine("slot", 270, 22), (186, y))
    text(s2, (194, y + 3), nm, shadow=False); text(s2, (290, y + 3), "Khóa · " + cond, col=TXT2, shadow=False)
text(s2, (186, 292), "Màu áo đổi được ở áo thun, hoodie", col=TXT2, shadow=False)
# Phai: the SV
rp = nine("panel", 160, 286); s2.alpha_composite(rp, (474, 40))
hdr = nine("button_pressed", 136, 18); s2.alpha_composite(hdr, (486, 50)); centered(s2, 51, "THẺ SINH VIÊN", FB, col=INK, shadow=False, x0=486, w=136)
ps = nine("slot", 40, 40); s2.alpha_composite(ps, (488, 76))
por = comp.crop((0, 2, 16, 18)).resize((32, 32), Image.NEAREST); s2.alpha_composite(por, (492, 80))
text(s2, (534, 76), "Nguyễn Văn A", font=FB)
text(s2, (534, 92), "KTPM · K2026", col=TXT2, shadow=False)
text(s2, (486, 124), "Tên hiển thị", font=FB)
s2.alpha_composite(nine("slot", 136, 20), (486, 142)); text(s2, (492, 144), "Nguyễn Văn A", shadow=False)
text(s2, (486, 170), "Ngành", font=FB)
btn_text(s2, (486, 188), 18, "<"); btn_text(s2, (604, 188), 18, ">")
centered(s2, 189, "Kỹ thuật PM", f, col=TXT, shadow=False, x0=504, w=100)
text(s2, (486, 216), "Emote đã có", font=FB)
for i, (nm, ic) in enumerate(EMOTES):
    s2.alpha_composite(pieces["slot"][0], (486 + i * 24, 234)); s2.alpha_composite(ic, (490 + i * 24, 238))
btn_text(s2, (486, 292), 136, "Tiếp tục", "hover", 22, FB)
s2.resize((1280, 720), Image.NEAREST).save(f"{OUT}/mock_create_x2.png")
EMO = Image.new("RGBA", (30, 14), CLEAR); EMO.alpha_composite(EMO_HELLO, (1, 1)); EMO.alpha_composite(EMO_BYE, (17, 1))
bgE = Image.new("RGBA", EMO.size, C("#eee5cf")); bgE.alpha_composite(EMO); bgE.resize((EMO.width * 8, EMO.height * 8), Image.NEAREST).save(f"{OUT}/emotes_x8.png")
print("v2 ok")
