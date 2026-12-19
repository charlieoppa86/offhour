"""App Store 제품 페이지 헤더(3840x1646)·검색 결과(3840x2560) 이미지 (1.1.0, 2026-12-19).

사용: python tool/store_shots/product_page.py <결과 폴더> [언어: en ko ja zh zh_Hant] ["첫째 줄(라임)" "둘째 줄(흰색)"]
      언어를 주지 않으면 영어. 문구를 주지 않으면 TEXT의 그 언어 문구
      일본어·중국어는 macOS 내장 글꼴(히라기노, 헤이티)을 씀
필요: Pillow (pip install pillow)

양쪽에 스플래시 그래피티(assets/brand/splash-bg.jpg)를 깔고, 가운데에 앱 아이콘 + OFFHOUR + 두 줄 문구.
글자는 가로 62% 안쪽 가운데에 모아 스토어가 이미지를 잘라도 가려지지 않게 함. 투명 없는 RGB PNG.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / 'assets/fonts/OffhourSans-Bold.otf'
STREET = ROOT / 'assets/brand/splash-bg.jpg'
ICON = ROOT / 'assets/brand/app-icon.png'
INK = (15, 15, 18); LIME = (212, 255, 58); WHITE = (245, 245, 247)
SYSFONTS = Path('/System/Library/Fonts')
# 언어별 (첫째 줄, 둘째 줄, 아이콘 옆 이름, (글꼴, 컬렉션 번호))
TEXT = {
    'en': ("Pop-ups, Fairs & Exhibitions", "in Seoul", "OFFHOUR", (FONT, 0)),
    'ko': ("팝업스토어·박람회·전시", "서울에서 한눈에", "오프아워", (FONT, 0)),
    'ja': ("ポップアップ・見本市・展示会", "ソウルでまとめてチェック", "OFFHOUR", (SYSFONTS / 'ヒラギノ角ゴシック W6.ttc', 0)),
    'zh': ("快闪店·博览会·展览", "首尔一站掌握", "OFFHOUR", (SYSFONTS / 'Hiragino Sans GB.ttc', 2)),
    'zh_Hant': ("快閃店、博覽會、展覽", "首爾一站掌握", "OFFHOUR", (SYSFONTS / 'STHeiti Medium.ttc', 0)),
}
LINES, BRAND, (TEXT_FONT, TEXT_INDEX) = TEXT['en'][:2], TEXT['en'][2], TEXT['en'][3]


def font(size):
    return ImageFont.truetype(str(TEXT_FONT), size, index=TEXT_INDEX)

def rounded(im, r):
    m = Image.new('L', im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, *im.size), r, fill=255)
    im = im.convert('RGBA'); im.putalpha(m); return im

def background(w, h):
    """스플래시 그래픽을 높이에 맞춰 왼쪽(그대로)·오른쪽(180도 돌려 다른 무늬)에 깔고, 가운데는 어둡게."""
    canvas = Image.new('RGB', (w, h), INK)
    st = Image.open(STREET).convert('RGB')
    sw = int(st.width * h / st.height)
    st = st.resize((sw, h), Image.LANCZOS)
    for img, x, fade_left in ((st, 0, False), (st.rotate(180), w - sw, True)):
        mask = Image.new('L', (sw, h), 255)
        d = ImageDraw.Draw(mask)
        ramp = int(sw * 0.6)
        for i in range(ramp):  # 가운데 쪽으로 사라지게
            a = int(255 * (i / ramp) ** 1.3)
            xx = i if fade_left else sw - 1 - i
            d.line((xx, 0, xx, h), fill=a)
        canvas.paste(img, (x, 0), mask)
    # 글자 뒤 가운데를 한 번 더 어둡게 (타원 비네트)
    shade = Image.new('L', (w, h), 0)
    ImageDraw.Draw(shade).ellipse((w * 0.2, h * 0.1, w * 0.8, h * 0.9), fill=200)
    shade = shade.filter(ImageFilter.GaussianBlur(int(w * 0.06)))
    canvas.paste(Image.new('RGB', (w, h), INK), (0, 0), shade)
    return canvas

def make(w, h, name, out: Path):
    c = background(w, h)
    d = ImageDraw.Draw(c)
    # 제목: 가로 62% 안에 들어오는 가장 큰 크기
    size = int(h * 0.16)
    while True:
        f = font(size)
        if max(d.textlength(t, font=f) for t in LINES) <= w * 0.62: break
        size -= 4
    icon_size = int(size * 1.25)
    brand = ImageFont.truetype(str(FONT), int(size * 0.52))  # 이름은 앱 글꼴 (한글·영문)
    gap = int(size * 0.55)
    line_h = int(size * 1.18)
    block = icon_size + gap + line_h * 2
    y = (h - block) // 2
    # 아이콘 + OFFHOUR (가운데 한 줄)
    icon = rounded(Image.open(ICON).convert('RGB').resize((icon_size, icon_size), Image.LANCZOS), int(icon_size * 0.225))
    bw = d.textlength(BRAND, font=brand)
    total = icon_size + int(size * 0.35) + bw
    x = (w - total) / 2
    c.paste(icon, (int(x), y), icon)
    bb = d.textbbox((0, 0), BRAND, font=brand)
    d.text((x + icon_size + int(size * 0.35), y + (icon_size - (bb[3] - bb[1])) / 2 - bb[1]), BRAND, font=brand, fill=WHITE)
    y += icon_size + gap
    for t, col in zip(LINES, (LIME, WHITE)):
        tw = d.textlength(t, font=f)
        d.text(((w - tw) / 2, y), t, font=f, fill=col)
        y += line_h
    out.mkdir(parents=True, exist_ok=True)
    p = out / name
    c.save(p, optimize=True)
    print(p.name, c.size, c.mode, p.stat().st_size // 1024, 'KB')

if __name__ == '__main__':
    if len(sys.argv) not in (2, 3, 5):
        sys.exit(__doc__)
    lang = sys.argv[2] if len(sys.argv) >= 3 else 'en'
    if lang not in TEXT:
        sys.exit(f"모르는 언어: {lang} (en ko ja zh zh_Hant)")
    *LINES, BRAND, (TEXT_FONT, TEXT_INDEX) = TEXT[lang]
    LINES = tuple(LINES)
    if len(sys.argv) == 5:
        LINES = (sys.argv[3], sys.argv[4])
    out = Path(sys.argv[1])
    make(3840, 1646, 'header_3840x1646.png', out)
    make(3840, 2560, 'search_result_3840x2560.png', out)
