"""Build the bundled fonts in assets/fonts/ from the Google Fonts variable fonts.

Run (needs `pip install fonttools`):

    python tool/fonts/make_fonts.py <dir with Unbounded.ttf and GolosText.ttf> assets/fonts

Sources: https://github.com/google/fonts/tree/main/ofl/unbounded and
.../ofl/golostext (files `Unbounded[wght].ttf`, `GolosText[wght].ttf`).

What it does:
- cuts the static weights the design uses out of the variable fonts;
- gives Golos Text a U+02BB glyph (ʻ, Uzbek oʻ/gʻ), which it lacks, by
  mapping it to the font's own U+2018 (‘), the same shape. Neither font
  declares a Reserved Font Name, so the OFL allows this under the same name;
- keeps only the characters an uz/ru app needs, with every layout feature
  (tnum for the countdown digits, locl, case).
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

WEIGHTS = {
    'Unbounded': {500: 'Medium', 700: 'Bold', 800: 'ExtraBold'},
    'GolosText': {400: 'Regular', 500: 'Medium', 600: 'SemiBold', 700: 'Bold'},
}

UNICODES = [
    *range(0x0020, 0x007F),  # Basic Latin
    *range(0x00A0, 0x0100),  # Latin-1 Supplement
    *range(0x0100, 0x0180),  # Latin Extended-A
    0x02BB, 0x02BC,  # ʻ ʼ (Uzbek)
    0x02C6, 0x02DA, 0x02DC,
    *range(0x0400, 0x0500),  # Cyrillic, incl. Uzbek ў қ ғ ҳ
    *range(0x2000, 0x2070),  # General Punctuation
    0x20AC, 0x2116,  # € №
    *range(0x2190, 0x2194),  # ← ↑ → ↓
    0x2212,  # −
]


def main(src: Path, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    options = subset.Options()
    options.layout_features = ['*']
    options.name_IDs = ['*']
    options.notdef_outline = True
    for family, weights in WEIGHTS.items():
        for wght, style in weights.items():
            font = instancer.instantiateVariableFont(
                TTFont(src / f'{family}.ttf'), {'wght': wght}, updateFontNames=True,
            )
            if family == 'GolosText':
                for table in font['cmap'].tables:
                    if table.isUnicode() and 0x2018 in table.cmap:
                        table.cmap.setdefault(0x02BB, table.cmap[0x2018])
            subsetter = subset.Subsetter(options)
            subsetter.populate(unicodes=UNICODES)
            subsetter.subset(font)
            path = out / f'{family}-{style}.ttf'
            font.save(path)
            print(f'{path.name}: {path.stat().st_size // 1024} KB')


if __name__ == '__main__':
    main(Path(sys.argv[1]), Path(sys.argv[2]))
