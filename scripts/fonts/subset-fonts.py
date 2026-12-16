"""앱 글꼴 줄이기: Pretendard 1.309 원본(OTF)에서 자주 쓰는 글자만 남겨 assets/fonts/OffhourSans-*.otf로 저장합니다.

남기는 글자: 영문·숫자·기호, 한글 자모, KS X 1001 완성형 한글 2,350자, 그리고 lib/ 화면 문구에 나오는 모든 글자.
그 밖의 드문 글자(예: 똠·펲)는 기기의 시스템 글꼴로 보입니다(깨지지 않음).

Pretendard는 OFL의 예약 글꼴 이름(Reserved Font Name)이 있어 고친 글꼴은 다른 이름을 써야 하므로
글꼴 안의 이름을 OffhourSans로 바꿉니다. 라이선스 원문은 assets/fonts/Pretendard-LICENSE.txt.

준비: pip install fonttools
사용: python3 scripts/fonts/subset-fonts.py <Pretendard 원본 OTF 폴더>
"""
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
WEIGHTS = ["Regular", "Medium", "SemiBold", "Bold"]
NEW_FAMILY = "OffhourSans"

RANGES = [
    (0x20, 0x7E), (0xA0, 0xFF),            # 기본 라틴·라틴-1 (·, × 포함)
    (0x2000, 0x206F), (0x20A9, 0x20A9),    # 문장 부호, ₩
    (0x2100, 0x218F), (0x2190, 0x21FF),    # ℃·™ 등, 화살표
    (0x2200, 0x22FF), (0x2460, 0x24FF),    # 수학 기호, ①
    (0x25A0, 0x26FF),                      # 도형·기타 기호 (★♥)
    (0x3000, 0x303F), (0x3131, 0x318E),    # CJK 기호(「」), 한글 자모(ㅋㅋ)
    (0xFF01, 0xFF5E),                      # 전각 문자
]


def ks_x_1001_hangul() -> str:
    out = []
    for b1 in range(0xB0, 0xC9):
        for b2 in range(0xA1, 0xFF):
            try:
                out.append(bytes([b1, b2]).decode("euc-kr"))
            except UnicodeDecodeError:
                pass
    return "".join(out)


def ui_text() -> str:
    chars = set()
    for f in (ROOT / "lib").rglob("*.dart"):
        chars.update(f.read_text(encoding="utf-8"))
    return "".join(sorted(c for c in chars if ord(c) > 0x7E))


def rename(font: TTFont, weight: str) -> None:
    names = {
        1: NEW_FAMILY, 3: f"{NEW_FAMILY}-{weight}", 4: f"{NEW_FAMILY} {weight}",
        6: f"{NEW_FAMILY}-{weight}", 16: NEW_FAMILY,
    }
    table = font["name"]
    for rec in table.names:
        if rec.nameID in names:
            rec.string = names[rec.nameID]
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames = [names[6]]
        top = cff.topDictIndex[0]
        top.FamilyName = NEW_FAMILY
        top.FullName = names[4]


def main(src_dir: str) -> None:
    unicodes = [u for a, b in RANGES for u in range(a, b + 1)]
    text = ks_x_1001_hangul() + ui_text()
    for weight in WEIGHTS:
        src = pathlib.Path(src_dir) / f"Pretendard-{weight}.otf"
        options = subset.Options()
        options.layout_features = ["*"]
        options.name_IDs = ["*"]
        options.name_languages = ["*"]
        options.notdef_outline = True
        font = subset.load_font(str(src), options)
        sub = subset.Subsetter(options)
        sub.populate(unicodes=unicodes, text=text)
        sub.subset(font)
        rename(font, weight)
        dst = ROOT / "assets" / "fonts" / f"{NEW_FAMILY}-{weight}.otf"
        subset.save_font(font, str(dst), options)
        print(f"{src.name} {src.stat().st_size:,} → {dst.name} {dst.stat().st_size:,} bytes")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
