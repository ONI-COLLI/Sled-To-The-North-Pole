# Лист иконок интерфейса: 8 x 5 ячеек по 128 px. Палитра — Ui.Colors.
# Запуск: python assets/icons/build.py  (нужен Google Chrome)
import os, time, subprocess, tempfile, shutil
W, D, B, L, G, GL, O, OL, R, RL, Y, S, SD, N, ND = (
    "#FFFFFF", "#1E2A38", "#1565C0", "#64B5F6", "#43A047", "#81C784", "#FFA000", "#FFCC80",
    "#E53935", "#FF8A80", "#FFC107", "#B0BEC5", "#78909C", "#A1662F", "#6D4420")
def p(d, f="none", s=D, w=3.5, x=""): return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {x}/>'
def c(x, y, r, f, s=D, w=3.5): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" stroke="{s}" stroke-width="{w}"/>'
def q(x, y, w, h, f, r=4, s=D, sw=3.5): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" stroke="{s}" stroke-width="{sw}"/>'
def rot(a, s, o="32 32"): return f'<g transform="rotate({a} {o})">{s}</g>'
def line(d, f, w): return p(d, "none", D, w + 6) + p(d, "none", f, w)   # линия с тёмным контуром
flame = p("M32 5C36 17 52 22 52 40A20 20 0 0 1 12 40C12 30 19 27 21 18C26 21 27 25 27 28C31 22 33 14 32 5Z", O) + p("M33 28C36 36 43 37 43 45A11 10 0 0 1 21 45C21 39 26 38 27 34C30 35 31 37 31 39C33 36 34 32 33 28Z", Y, "none", 0)
gear = "".join(rot(a, q(26, 4, 12, 14, S, 3)) for a in range(0, 360, 45)) + c(32, 32, 19, S) + "".join(rot(a, q(28, 7.5, 8, 12, S, 2, "none", 0)) for a in range(0, 360, 45)) + c(32, 32, 8, D, "none", 0)
def arms(col, w): return "".join(rot(a, p("M32 32V7M32 17L24 10M32 17L40 10", "none", col, w)) for a in range(0, 360, 60))
spark = lambda x, y, r, f: p(f"M{x} {y-r}Q{x+r*.18} {y-r*.18} {x+r} {y}Q{x+r*.18} {y+r*.18} {x} {y+r}Q{x-r*.18} {y+r*.18} {x-r} {y}Q{x-r*.18} {y-r*.18} {x} {y-r}Z", f)
can = q(10, 18, 40, 40, R, 6) + p("M18 18V10H34V18", "none", D, 5) + p("M40 18L48 8L57 14L50 23", Y) + p("M20 28L40 48M40 28L20 48", "none", RL, 5)
ICONS = [
 ("Scrap", "⚙", gear),
 ("Gift", "🎁", q(9, 26, 46, 32, R) + q(5, 17, 54, 13, RL) + q(27, 17, 10, 41, Y, 0) + p("M32 17C18 18 14 4 23 5C29 6 32 12 32 17C32 12 35 6 41 5C50 4 46 18 32 17Z", Y)),
 ("Snow", "❄", arms(B, 10) + arms(W, 5)),
 ("Fire", "🔥", flame),
 ("Warn", "⚠", p("M32 7L59 55H5Z", Y, D, 5) + p("M32 25V39", "none", D, 6) + c(32, 47.5, 3.4, D, "none", 0)),
 ("Broken", "❌", line("M16 16L48 48M48 16L16 48", R, 10)),
 ("Aurora", "✨", spark(27, 35, 22, GL) + spark(50, 15, 11, Y)),
 ("Boom", "💥", p("M32 4L38 18L52 10L48 25L61 31L48 38L53 53L38 46L32 60L26 46L11 53L16 38L3 31L16 25L12 10L26 18Z", O) + p("M32 18L36 27L46 30L37 35L33 45L28 36L18 32L28 27Z", Y, "none", 0)),
 ("Plow", "🚜", p("M8 10C22 10 20 46 6 54H34C46 42 44 20 32 10Z", O) + p("M16 18C22 26 22 38 16 46", "none", OL, 4) + q(38, 27, 20, 10, SD)),
 ("WolfGuard", "🛡", p("M32 5L55 13V31C55 45 45 54 32 60C19 54 9 45 9 31V13Z", B) + p("M32 12L48 18V31C48 41 41 48 32 52Z", L, "none", 0)),
 ("Canopy", "⛺", p("M32 9L60 54H4Z", O) + p("M32 9L44 54H20Z", OL) + p("M32 26L40 54H24Z", D, "none", 0) + p("M32 9L27 4M32 9L37 4")),
 ("Lanterns", "💡", p("M22 14C22 3 42 3 42 14", "none", D, 4) + q(20, 13, 24, 8, SD) + q(17, 21, 30, 29, Y, 6) + p("M32 26C38 33 38 37 36 41A5 5 0 0 1 28 41C26 37 28 32 32 26Z", W, "none", 0) + q(14, 49, 36, 9, SD)),
 ("Propeller", "🚁", "".join(rot(a, p("M32 32C20 24 24 5 32 4C42 6 40 24 32 32Z", L)) for a in (0, 120, 240)) + c(32, 32, 7, O)),
 ("Fuel", "⛽", can),
 ("Rider", "🛷", p("M10 22H46L54 38H14Z", R) + p("M10 22H46L48 27H12Z", RL, "none", 0) + p("M20 38V48M44 38V48", "none", D, 5) + line("M6 49H50C60 49 60 37 54 36", S, 4)),
 ("Wrench", "🔧", rot(45, p("M24 5V17H40V5C48 8 50 24 39 29V53A7 7 0 0 1 25 53V29C14 24 16 8 24 5Z", S) + c(32, 52, 2.6, D, "none", 0))),
 ("Backpack", "🎒", p("M23 13C23 2 41 2 41 13", "none", D, 5) + q(12, 11, 40, 47, G, 13) + q(18, 35, 28, 18, GL, 5) + p("M18 41H46") + q(28, 38, 8, 8, Y, 2) + p("M22 23H42", "none", D, 4)),
 ("Stunt", "🤸", line("M32 24L32 40M32 27L14 15M32 27L50 15M32 40L18 55M32 40L46 55", O, 7) + c(32, 13, 8, Y)),
 ("Pickaxe", "⛏", rot(45, q(28, 12, 8, 48, N, 3) + p("M4 24C14 4 50 4 60 24C46 15 18 15 4 24Z", S))),
 ("Axe", "🪓", rot(35, q(27, 5, 8, 55, N, 3) + p("M35 9C44 9 48 5 54 4C59 14 59 26 54 34C48 31 44 28 35 28Z", S) + p("M52 9C55 16 55 23 52 29", "none", W, 3))),
 ("Soup", "🍲", p("M20 22C16 17 24 14 20 8M32 22C28 17 36 14 32 8M44 22C40 17 48 14 44 8", "none", W, 4) + p("M8 32H56C56 48 46 57 32 57C18 57 8 48 8 32Z", R) + f'<ellipse cx="32" cy="32" rx="24" ry="7" fill="{O}" stroke="{D}" stroke-width="3.5"/>' + c(25, 32, 2.6, Y, "none", 0) + c(38, 31, 2.6, GL, "none", 0)),
 ("Fish", "🐟", p("M42 32L60 18V46Z", B) + p("M4 33C14 14 36 14 48 32C36 50 14 50 4 33Z", L) + p("M24 22C29 29 29 37 24 44", "none", B, 3.5) + c(15, 30, 2.8, D, "none", 0)),
 ("Pistol", "🔫", p("M5 15H57V30H36C36 37 32 38 27 38L24 57H9L14 30H5Z", SD) + p("M9 19H53", "none", S, 4) + p("M14 34L11 54H21L24 35Z", N, "none", 0)),
 ("Ammo", "📦", "".join(p(f"M{x} 34V18C{x} 10 {x+5} 6 {x+5} 6C{x+5} 6 {x+10} 10 {x+10} 18V34Z", Y) for x in (12, 27, 42)) + q(6, 29, 52, 29, G) + q(14, 38, 36, 11, GL, 3, "none", 0)),
 ("Torch", "🕯", p("M25 34H39L35 60H29Z", N) + p("M32 3C35 12 46 17 46 28A14 12 0 0 1 18 28C18 21 23 19 25 12C28 14 29 17 29 19C32 15 33 9 32 3Z", O) + p("M32 19C34 24 38 26 38 31A6 5 0 0 1 26 31C26 27 30 25 32 19Z", Y, "none", 0)),
 ("Dynamite", "🧨", p("M40 18C42 8 50 12 54 7", "none", D, 4) + spark(55, 8, 8, Y) + rot(20, q(22, 16, 20, 43, R, 5) + q(22, 28, 20, 13, OL, 0))),
 ("Wolf", "🐺", p("M9 5L25 17H39L55 5L54 32L32 60L10 32Z", SD) + p("M16 35L32 60L48 35L38 32L32 38L26 32Z", W, "none", 0) + p("M20 26L27 29M44 26L37 29", "none", Y, 4.5) + p("M27 48H37L32 55Z", D, "none", 0) + p("M9 5L25 17H39L55 5L54 32L32 60L10 32Z")),
 ("Tree", "🌲", q(27, 46, 10, 14, N, 2) + p("M32 24L54 50H10Z", G) + p("M32 14L49 36H15Z", G) + p("M32 4L44 22H20Z", W)),
 ("Spyglass", "🔭", rot(-30, q(5, 24, 20, 16, N) + q(22, 21, 20, 22, O) + q(39, 17, 18, 30, N) + q(51, 15, 8, 34, Y, 3))),
 ("Horn", "📯", p("M6 27H24L52 9V55L24 37H6Z", Y) + q(4, 25, 8, 14, O, 3) + p("M17 37C17 56 37 55 36 45", "none", D, 5)),
 ("Moon", "🌙", p("M40 6A26 26 0 1 0 58 42A20 20 0 1 1 40 6Z", Y) + c(26, 40, 3.5, O, "none", 0) + c(34, 50, 2.5, O, "none", 0) + spark(50, 14, 6, W)),
 ("Sun", "☀", "".join(rot(a, p("M32 3L37 13H27Z", O)) for a in range(0, 360, 45)) + c(32, 32, 15, Y) + p("M25 30Q26 27 28 30M36 30Q37 27 39 30M26 37Q32 42 38 37", "none", D, 3)),
 ("SteelRunners", "⛸", p("M6 44H50C58 44 60 36 56 30", "none", D, 9) + p("M6 44H50C58 44 60 36 56 30", "none", S, 4.5) + q(14, 18, 8, 26, SD, 2) + q(36, 18, 8, 26, SD, 2) + q(8, 12, 40, 10, B, 3) + p("M12 50H48", "none", W, 3)),
 ("Spikes", "🦔", p("M4 40H52C60 40 61 32 57 27", "none", D, 9) + p("M4 40H52C60 40 61 32 57 27", "none", S, 4.5) + "".join(p(f"M{x} 42L{x+4} 56L{x+8} 42Z", W) for x in (8, 20, 32, 44)) + q(10, 14, 36, 12, R, 3) + q(16, 26, 6, 14, SD, 2) + q(34, 26, 6, 14, SD, 2)),
 ("Skis", "🎿", rot(-18, q(6, 22, 52, 9, B, 4) + p("M54 22C60 22 62 17 60 13", "none", D, 8) + p("M54 22C60 22 62 17 60 13", "none", B, 4)) + rot(-18, q(6, 37, 52, 9, L, 4) + p("M54 37C60 37 62 32 60 28", "none", D, 8) + p("M54 37C60 37 62 32 60 28", "none", L, 4)) + q(26, 14, 8, 38, SD, 2)),
 ("Rocket", "🚀", rot(45, p("M32 4C42 12 44 26 42 42H22C20 26 22 12 32 4Z", W) + c(32, 22, 5, L) + p("M22 34L12 46L22 44ZM42 34L52 46L42 44Z", R) + p("M25 44C26 52 30 56 32 60C34 56 38 52 39 44Z", O) + p("M29 44C30 50 31 52 32 55C33 52 34 50 35 44Z", Y, "none", 0))),
 ("Reindeer", "🦌", p("M22 22C16 14 18 6 12 2M20 12L12 12M42 22C48 14 46 6 52 2M44 12L52 12", "none", N, 5) + p("M18 24C18 18 46 18 46 24L42 50C40 58 24 58 22 50Z", N) + c(32, 50, 5, R) + c(25, 34, 3, D, "none", 0) + c(39, 34, 3, D, "none", 0) + p("M14 26L22 30M50 26L42 30", "none", ND, 5)),
 ("Hitch", "🔗", rot(-35, q(4, 22, 30, 20, "none", 10, D, 12) + q(4, 22, 30, 20, "none", 10, S, 6) + q(30, 22, 30, 20, "none", 10, D, 12) + q(30, 22, 30, 20, "none", 10, SD, 6))),
]
if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    cells = "".join(f'<svg x="{(i%8)*128+6}" y="{(i//8)*128+6}" width="116" height="116" viewBox="0 0 64 64">{s}</svg>' for i, (_, _, s) in enumerate(ICONS))
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="640">{cells}</svg>'
    open(os.path.join(here, "icons.svg"), "w", encoding="utf-8").write(svg)
    t = tempfile.mkdtemp(); h = os.path.join(t, "i.html")
    open(h, "w", encoding="utf-8").write(f"<style>*{{margin:0}}svg{{display:block}}</style>{svg}")
    subprocess.run([r"C:\Program Files\Google\Chrome\Application\chrome.exe", "--headless", "--disable-gpu", "--user-data-dir=" + os.path.join(t, "u"), "--hide-scrollbars",
        "--default-background-color=00000000", "--force-device-scale-factor=1", "--window-size=1024,640", "--screenshot=" + os.path.join(t, "o.png"), "file:///" + h.replace("\\", "/")], capture_output=True, timeout=90)
    for _ in range(40):
        if os.path.exists(os.path.join(t, "o.png")): break
        time.sleep(0.25)
    shutil.copy(os.path.join(t, "o.png"), os.path.join(here, "icons.png"))
    shutil.rmtree(t, ignore_errors=True)
