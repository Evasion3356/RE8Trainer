"""Makes the font for Thai, which REFramework's own font does not have.

    python tools/make_fonts.py "NotoSansThai[wdth,wght].ttf"

Needs fontTools. The font is at https://github.com/google/fonts/tree/main/ofl/notosansthai.

ImGui draws one glyph for each character and does no text shaping. Thai puts marks above letters: a tone mark goes higher
over a vowel, and to the left over a tall letter. Those places are extra glyphs here, which lang.visual_thai picks:
    F700 + (vowel - 0E30)  vowel over a tall letter
    F720 / F730            tone mark, over a letter / a tall letter
    F740 / F750            tone mark, over a vowel / a vowel on a tall letter
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT = Path(__file__).resolve().parent.parent / "reframework" / "fonts" / "re8_trainer_thai.ttf"
LEFT, UP = -90, 165  # in units of the font, 1000 to the em


def keep(font, chars):
    options = subset.Options(layout_features=[], hinting=False, notdef_outline=True)
    cutter = subset.Subsetter(options)
    cutter.populate(unicodes=chars)
    cutter.subset(font)


def thai(source):
    font = instantiateVariableFont(TTFont(source), {"wdth": 100, "wght": 400})
    marks = {0xF700 + c - 0xE30: (c, LEFT, 0) for c in (0xE31, 0xE34, 0xE35, 0xE36, 0xE37, 0xE47, 0xE4D)}
    for c in range(0xE48, 0xE4D):
        for start, x, y in ((0xF720, 0, 0), (0xF730, LEFT, 0), (0xF740, 0, UP), (0xF750, LEFT, UP)):
            marks[start + c - 0xE48] = (c, x, y)
    keep(font, [*range(0x20, 0x7F), *range(0xA0, 0x180), *range(0xE01, 0xE5C), 0x2013, 0x2014, 0x2018, 0x2019, 0x201C,
                0x201D, 0x2022, 0x2026])
    glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
    for code, (base, x, y) in marks.items():
        pen, name = TTGlyphPen(None), f"uni{code:04X}"
        drawing = DecomposingRecordingPen(glyphs)
        glyphs[cmap[base]].draw(drawing)
        drawing.replay(TransformPen(pen, (1, 0, 0, 1, x, y)))
        glyph = pen.glyph()
        glyph.recalcBounds(font["glyf"])
        font.setGlyphOrder([*font.getGlyphOrder(), name])
        font["glyf"].glyphs[name] = glyph
        font["hmtx"][name] = (font["hmtx"][cmap[base]][0], glyph.xMin)
        for table in font["cmap"].tables:
            if table.isUnicode():
                table.cmap[code] = name
    # ImGui makes the whole line as high as asked for. Without the unused room above and below, the letters are larger.
    top, bottom = 1020, -280
    font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap = top, bottom, 0
    font["OS/2"].sTypoAscender, font["OS/2"].sTypoDescender, font["OS/2"].sTypoLineGap = top, bottom, 0
    font["OS/2"].usWinAscent, font["OS/2"].usWinDescent = top, -bottom
    return font


if __name__ == "__main__":
    thai(sys.argv[1]).save(OUT)
