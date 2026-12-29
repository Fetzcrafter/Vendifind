"""Erzeugt aus einer Zeichnung das App-Icon: SVG, Android-Vektoren und PNGs.

Aufruf im Projektordner: python3 design/make_icon.py  (braucht rsvg-convert)
"""
import pathlib
import subprocess

BG, WHITE, DARK, MINT = '#121212', '#F2F2F2', '#17181A', '#8FE3D9'


def box(x, y, w, h, r):
    return (f'M{x+r},{y}h{w-2*r}a{r},{r} 0 0 1 {r},{r}v{h-2*r}a{r},{r} 0 0 1 {-r},{r}'
            f'h{-(w-2*r)}a{r},{r} 0 0 1 {-r},{-r}v{-(h-2*r)}a{r},{r} 0 0 1 {r},{-r}z')


# Zeichenfläche 108x108; alles liegt im sicheren Kreis der adaptiven Icons.
PIN = 'M54,85C44,74 30,62 30,46a24,24 0 0 1 48,0C78,62 64,74 54,85z'
MACHINE = box(41.5, 30, 25, 35, 4)
WINDOW = box(45, 33.5, 12.5, 21, 1.5)
PRODUCTS = [box(x, y, 3.8, 4.4, 1) for y in (35.5, 41.8, 48.1) for x in (46.6, 52.1)]
BUTTONS = [box(60, y, 3.2, 3.2, 1.6) for y in (35.5, 41, 46.5)]
TRAY = box(45, 57.5, 18, 4, 1.5)

SHAPES = [(PIN, WHITE), (MACHINE, DARK), (WINDOW, WHITE)]
SHAPES += [(p, MINT) for p in PRODUCTS] + [(b, WHITE) for b in BUTTONS] + [(TRAY, WHITE)]
# Einfarbig (Android 13, „Themensymbole“): Löcher per evenOdd.
MONO = ''.join([PIN, MACHINE, WINDOW, *PRODUCTS, *BUTTONS, TRAY])

# Etwas kleiner um die Mitte, damit rundherum Luft bleibt.
SCALE = 0.87
SHIFT = round(54 * (1 - SCALE), 2)

root = pathlib.Path(__file__).resolve().parent.parent
res = root / 'ci/icon/res'


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def svg(background, view='0 0 108 108'):
    paths = ''.join(f'<path d="{d}" fill="{c}"/>' for d, c in SHAPES)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}">{background}<g transform="translate({SHIFT} {SHIFT}) scale({SCALE})">{paths}</g></svg>\n'


def vector(paths):
    body = ''.join(
        f'    <path android:fillColor="{c}" android:fillType="evenOdd" android:pathData="{d}"/>\n'
        for d, c in paths)
    return ('<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="108dp" android:height="108dp"\n'
            '    android:viewportWidth="108" android:viewportHeight="108">\n'
            f'  <group android:pivotX="54" android:pivotY="54"\n'
            f'      android:scaleX="{SCALE}" android:scaleY="{SCALE}">\n'
            f'{body}  </group>\n</vector>\n')


# Vollflächig für Store und Web, abgerundet für alte Android-Versionen.
write(root / 'design/icon.svg', svg(f'<rect width="108" height="108" fill="{BG}"/>'))
legacy = root / 'design/icon-legacy.svg'
write(legacy, svg(f'<rect x="18" y="18" width="72" height="72" rx="16" fill="{BG}"/>', '15 15 78 78'))
write(res / 'drawable/ic_launcher_foreground.xml', vector(SHAPES))
write(res / 'drawable/ic_launcher_monochrome.xml', vector([(MONO, '#FFFFFF')]))
write(res / 'values/ic_launcher_colors.xml',
      f'<resources>\n    <color name="ic_launcher_background">{BG}</color>\n</resources>\n')
write(res / 'mipmap-anydpi-v26/ic_launcher.xml',
      '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
      '    <background android:drawable="@color/ic_launcher_background"/>\n'
      '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
      '    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>\n'
      '</adaptive-icon>\n')


def png(source, target, size):
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(size), str(source), '-o', str(target)],
                   check=True)


for density, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    png(legacy, res / f'mipmap-{density}/ic_launcher.png', size)
png(root / 'design/icon.svg', root / 'design/icon-1024.png', 1024)
legacy.unlink()
