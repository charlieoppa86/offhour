"""스토어 스크린샷·그래픽 이미지: 시뮬레이터 캡처에 배경과 문구를 입힙니다.

사용: python frame.py <캡처 폴더> <결과 폴더> <크기 종류> [언어: ko en ja zh zh_Hant]
      python frame.py feature <결과 폴더>          (Google Play 그래픽 이미지 1024x500)
크기 종류:
  iphone          1320x2868  App Store iPhone 6.9인치
  ipad            2064x2752  App Store iPad 13인치
  android-phone   1080x1920  Google Play 휴대전화 (9:16, 긴 변이 짧은 변의 2배 이하)
  android-foldable 장마다 비율이 다름 (FOLDABLE_SIZES): 1:1·4:3 펼친 화면, 10:16 접은 화면 필수, 나머지 3:4·1:1·10:16
                   Google Play 폴더블 조건: 3~8장, 각 변 960~3840px, 8MB 이하
  android-tablet7 1080x1920  Google Play 7인치 태블릿 (16:9 또는 9:16, 각 변 320~3840px)
  android-tablet10 1440x2560 Google Play 10인치 태블릿
  android-all     위 Android 4종을 <결과 폴더>/<종류>/에 한꺼번에
필요: Pillow (pip install pillow)

캡처 폴더 안의 파일 이름이 CAPTIONS에 있으면 그 문구를 붙이고, 이름 순서대로 번호를 매깁니다.
언어(다국어 5단계)를 주면 CAPTIONS_I18N의 그 언어 문구와 그 언어 글꼴(일본어 히라기노, 중국어 헤이티·히라기노 GB, macOS 내장)을 씁니다.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
# 앱과 같은 글꼴 (Pretendard 서브셋, scripts/fonts/subset-fonts.py). 화면 문구에 없는 드문 글자는 빠져 있을 수 있음
FONT = ROOT / "assets/fonts/OffhourSans-Bold.otf"
FONT_SUB = ROOT / "assets/fonts/OffhourSans-Medium.otf"
APP_ICON = ROOT / "assets/brand/app-icon.png"
STREET_BG = ROOT / "assets/brand/splash-bg.jpg"

# 언어별 글꼴: (경로, 컬렉션 안 번호). 한국어·영어는 앱 글꼴. macOS 내장 글꼴이라 다른 컴퓨터에서는 경로를 바꿔야 할 수 있음
SYSFONTS = Path("/System/Library/Fonts")
LANG_FONTS = {
    "ja": ((SYSFONTS / "ヒラギノ角ゴシック W6.ttc", 0), (SYSFONTS / "ヒラギノ角ゴシック W4.ttc", 0)),
    "zh": ((SYSFONTS / "Hiragino Sans GB.ttc", 2), (SYSFONTS / "Hiragino Sans GB.ttc", 0)),
    "zh_Hant": ((SYSFONTS / "STHeiti Medium.ttc", 0), (SYSFONTS / "STHeiti Light.ttc", 0)),
}
LANG = "ko"


def title_font(size: int) -> ImageFont.FreeTypeFont:
    if LANG in LANG_FONTS:
        path, index = LANG_FONTS[LANG][0]
        return ImageFont.truetype(str(path), size, index=index)
    return ImageFont.truetype(str(FONT), size)


def sub_font(size: int) -> ImageFont.FreeTypeFont:
    if LANG in LANG_FONTS:
        path, index = LANG_FONTS[LANG][1]
        return ImageFont.truetype(str(path), size, index=index)
    return ImageFont.truetype(str(FONT_SUB), size)


INK = (15, 15, 18)
LIME = (212, 255, 58)
WHITE = (245, 245, 247)
GRAY = (161, 161, 170)

SIZES = {
    "iphone": (1320, 2868),
    "ipad": (2064, 2752),
    "android-phone": (1080, 1920),
    "android-tablet7": (1080, 1920),
    "android-tablet10": (1440, 2560),
}
ANDROID = ["android-phone", "android-foldable", "android-tablet7", "android-tablet10"]

# 폴더블: n번째 캡처에 쓸 (크기, 비율 이름). 앞의 세 장이 Play가 요구하는 필수 비율
FOLDABLE_SIZES = [
    ((2160, 2160), "1x1"),   # 펼친 화면 1:1 (필수)
    ((2560, 1920), "4x3"),   # 펼친 화면 4:3 (필수)
    ((1200, 1920), "10x16"),  # 접은 외부 화면 세로 10:16 (필수)
    ((1920, 2560), "3x4"),
    ((2160, 2160), "1x1"),
    ((1200, 1920), "10x16"),
    ((2560, 1920), "4x3"),
    ((1920, 2560), "3x4"),
]
MAX_BYTES = 8 * 1024 * 1024

# 캡처 이름 → (강조 줄, 보통 줄, 작은 설명)
CAPTIONS = {
    # tool/store_shots/main.dart 시연 앱 캡처
    "01_home_calendar": ("서울 팝업·전시", "캘린더 한 장에", "성수·용산·홍대 등 11개 지역"),
    "02_home_list": ("오늘 열린 곳만", "바로 골라 보기", "종료 임박순·새로 열린 순 정렬"),
    "03_event_detail": ("기간·주소·운영 시간", "가기 전에 한눈에", "지도 앱 길찾기와 공유까지"),
    "04_my_calendar": ("찜해 두면", "끝나기 3일 전 알림", "놓치기 전에 내 캘린더로"),
    "05_day_sheet": ("날짜를 누르면", "그날 열린 곳이 쭉", "주말 계획이 쉬워져요"),
    "06_exhibition_list": ("전시도", "밀어서 바로", "팝업과 전시를 탭 하나로"),
    "07_onboarding_region": ("내가 가는 지역만", "골라서 보기", "회원가입 없이 바로 시작"),
    # 실데이터 화면 캡처 (2026-12-17, 박람회 탭 포함)
    "11_home_popup": ("핫한 서울 팝업", "오늘 열린 곳만", "성수·용산·홍대 등 지역별로"),
    "12_home_exhibition": ("전시도", "날짜별로 한눈에", "종료 임박순·새로 열린 순 정렬"),
    "13_home_fair": ("박람회까지", "탭 하나로", "코엑스·세텍 박람회 일정"),
    "14_my_calendar": ("찜해 두면", "끝나기 3일 전 알림", "놓치기 전에 내 캘린더로"),
    "15_day_sheet": ("날짜를 누르면", "그날 열린 곳이 쭉", "주말 계획이 쉬워져요"),
    "16_region": ("내가 가는 지역만", "골라서 보기", "회원가입 없이 바로 시작"),
}

# 다국어 5단계 (2026-12-18): 시연 앱 캡처(01~07)의 언어별 문구
CAPTIONS_I18N = {
    "en": {
        # 실데이터 화면 캡처 (11~16, 2026-12-18)
        "11_home_popup": ("Seoul's hottest pop-ups", "only what's open today", "Seongsu, Yongsan, Hongdae and more"),
        "12_home_exhibition": ("Exhibitions too", "by date at a glance", "Sort by ending soon or newly opened"),
        "13_home_fair": ("Fairs as well", "all in one tab", "Fair schedules at COEX and SETEC"),
        "14_my_calendar": ("Save it and get", "a reminder before it ends", "Your own calendar, so you never miss out"),
        "15_day_sheet": ("Tap a date", "see all that's open that day", "Weekend plans made easy"),
        "16_region": ("Pick the areas", "you actually visit", "No sign-up needed"),
        "01_home_calendar": ("Seoul pop-ups & exhibitions", "on one calendar", "Seongsu, Yongsan, Hongdae and 8 more areas"),
        "02_home_list": ("Only what's open today", "pick in a tap", "Sort by ending soon or newly opened"),
        "03_event_detail": ("Dates, address & hours", "before you go", "Directions in Google Maps and easy sharing"),
        "04_my_calendar": ("Save it and get", "a reminder before it ends", "Your own calendar, so you never miss out"),
        "05_day_sheet": ("Tap a date", "see all that's open that day", "Weekend plans made easy"),
        "06_exhibition_list": ("Exhibitions too", "just a swipe away", "Pop-ups and exhibitions in one tab"),
        "07_onboarding_region": ("Pick the areas", "you actually visit", "No sign-up needed"),
    },
    "ja": {
        # 실데이터 화면 캡처 (11~16, 2026-12-18)
        "11_home_popup": ("話題のソウルのポップアップ", "今日開催中だけ", "ソンス・ヨンサン・ホンデなどエリア別に"),
        "12_home_exhibition": ("展示も", "日付別にひと目で", "終了が近い順・新着順で並べ替え"),
        "13_home_fair": ("見本市まで", "タブひとつで", "COEX・SETECの見本市スケジュール"),
        "14_my_calendar": ("お気に入りに入れておけば", "終了前にお知らせ", "見逃す前にマイカレンダーへ"),
        "15_day_sheet": ("日付をタップすると", "その日の開催中がずらり", "週末の計画がラクに"),
        "16_region": ("よく行くエリアだけ", "選んで見る", "会員登録なしですぐ始められる"),
        "01_home_calendar": ("ソウルのポップアップ・展示", "カレンダー1枚で", "ソンス・ヨンサン・ホンデなど11エリア"),
        "02_home_list": ("今日開催中だけ", "すぐに選べる", "終了が近い順・新着順で並べ替え"),
        "03_event_detail": ("期間・住所・営業時間", "行く前にひと目で", "Googleマップで経路、共有もかんたん"),
        "04_my_calendar": ("お気に入りに入れておけば", "終了前にお知らせ", "見逃す前にマイカレンダーへ"),
        "05_day_sheet": ("日付をタップすると", "その日の開催中がずらり", "週末の計画がラクに"),
        "06_exhibition_list": ("展示も", "スワイプですぐ", "ポップアップと展示をタブひとつで"),
        "07_onboarding_region": ("よく行くエリアだけ", "選んで見る", "会員登録なしですぐ始められる"),
    },
    "zh": {
        # 실데이터 화면 캡처 (11~16, 2026-12-18)
        "11_home_popup": ("首尔热门快闪店", "只看今天开放的", "圣水、龙山、弘大等按地区查看"),
        "12_home_exhibition": ("展览也有", "按日期一目了然", "按即将结束·最新开幕排序"),
        "13_home_fair": ("博览会也有", "一个标签搞定", "COEX、SETEC博览会日程"),
        "14_my_calendar": ("收藏之后", "结束前提醒你", "别错过，存进我的日历"),
        "15_day_sheet": ("点一下日期", "当天开放的全列出", "周末计划更轻松"),
        "16_region": ("只选", "你常去的地区", "无需注册，马上开始"),
        "01_home_calendar": ("首尔快闪店与展览", "一张日历全掌握", "圣水、龙山、弘大等11个地区"),
        "02_home_list": ("只看今天开放的", "一键挑选", "按即将结束·最新开幕排序"),
        "03_event_detail": ("日期·地址·营业时间", "出发前一目了然", "Google地图导航，一键分享"),
        "04_my_calendar": ("收藏之后", "结束前提醒你", "别错过，存进我的日历"),
        "05_day_sheet": ("点一下日期", "当天开放的全列出", "周末计划更轻松"),
        "06_exhibition_list": ("展览也有", "滑一下就到", "快闪店和展览一个标签搞定"),
        "07_onboarding_region": ("只选", "你常去的地区", "无需注册，马上开始"),
    },
    "zh_Hant": {
        # 실데이터 화면 캡처 (11~16, 2026-12-18)
        "11_home_popup": ("首爾熱門快閃店", "只看今天開放的", "聖水、龍山、弘大等依地區查看"),
        "12_home_exhibition": ("展覽也有", "依日期一目了然", "依即將結束·最新開幕排序"),
        "13_home_fair": ("博覽會也有", "一個分頁搞定", "COEX、SETEC博覽會日程"),
        "14_my_calendar": ("收藏之後", "結束前提醒你", "別錯過，存進我的日曆"),
        "15_day_sheet": ("點一下日期", "當天開放的全列出", "週末計畫更輕鬆"),
        "16_region": ("只選", "你常去的地區", "無需註冊，馬上開始"),
        "01_home_calendar": ("首爾快閃店與展覽", "一張日曆全掌握", "聖水、龍山、弘大等11個地區"),
        "02_home_list": ("只看今天開放的", "一鍵挑選", "依即將結束·最新開幕排序"),
        "03_event_detail": ("日期·地址·營業時間", "出發前一目了然", "Google地圖導航，一鍵分享"),
        "04_my_calendar": ("收藏之後", "結束前提醒你", "別錯過，存進我的日曆"),
        "05_day_sheet": ("點一下日期", "當天開放的全列出", "週末計畫更輕鬆"),
        "06_exhibition_list": ("展覽也有", "滑一下就到", "快閃店和展覽一個分頁搞定"),
        "07_onboarding_region": ("只選", "你常去的地區", "無需註冊，馬上開始"),
    },
}


def caption(stem: str):
    """지금 언어의 문구 (한국어는 CAPTIONS)"""
    return CAPTIONS_I18N[LANG].get(stem) if LANG in CAPTIONS_I18N else CAPTIONS.get(stem)


FEATURE_SIZE = (1024, 500)
FEATURE_TAGLINE = ("핫한 서울 팝업, 전시, 박람회", "정보를 한 번에!")


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *img.size), radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def glow(canvas: Image.Image, box: tuple[float, float, float, float], alpha: int, blur: int) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(box, fill=(*LIME, alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    canvas.paste(layer, (0, 0), layer)


def frame_wide(shot: Path, size: tuple[int, int], lines: tuple[str, str, str]) -> Image.Image:
    """가로가 넓은 화면(1:1·4:3 등, 폴더블 펼친 화면): 문구는 왼쪽, 앱 화면은 오른쪽"""
    w, h = size
    canvas = Image.new("RGB", size, INK)
    draw = ImageDraw.Draw(canvas)
    glow(canvas, (-w * 0.35, -h * 0.4, w * 0.75, h * 0.7), 38, min(w, h) // 6)

    # 오른쪽 앱 화면: 세로 88%
    src = Image.open(shot).convert("RGB")
    sh = int(h * 0.86)
    sw = int(src.width * sh / src.height)
    screen = src.resize((sw, sh), Image.LANCZOS)
    radius = int(sw * 0.11)
    right_center = int(w - sw / 2 - w * 0.07)
    x0 = right_center - sw // 2
    y0 = (h - sh) // 2
    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x0 - 6, y0 + 18, x0 + sw + 6, y0 + sh + 30), radius, fill=(0, 0, 0, 170))
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(12, h // 60)))
    canvas.paste(shadow, (0, 0), shadow)
    bezel = int(sw * 0.018)
    draw.rounded_rectangle((x0 - bezel, y0 - bezel, x0 + sw + bezel, y0 + sh + bezel), radius + bezel, fill=(44, 44, 52))
    canvas.paste(rounded(screen, radius), (x0, y0), rounded(screen, radius))

    # 왼쪽 문구: 앱 화면 왼쪽 공간 안에서 세로 가운데
    left = int(w * 0.07)
    room = x0 - bezel - left - int(w * 0.05)
    size_t = int(min(h * 0.09, room / max(len(lines[0]), len(lines[1]), 1) * 1.6))
    title = title_font(size_t)
    while max(draw.textlength(lines[0], font=title), draw.textlength(lines[1], font=title)) > room:
        title = title_font(title.size - 4)
    sub = sub_font(max(24, int(title.size * 0.42)))
    while draw.textlength(lines[2], font=sub) > room:
        sub = sub_font(sub.size - 2)
    block = int(title.size * 1.22) * 2 + int(sub.size * 0.35) + sub.size
    y = (h - block) // 2
    for text, color in ((lines[0], LIME), (lines[1], WHITE)):
        draw.text((left, y), text, font=title, fill=color)
        y += int(title.size * 1.22)
    y += int(sub.size * 0.35)
    draw.text((left, y), lines[2], font=sub, fill=GRAY)
    return canvas


def frame(shot: Path, size: tuple[int, int], lines: tuple[str, str, str]) -> Image.Image:
    w, h = size
    if w / h >= 0.95:  # 1:1·4:3 등 가로가 넓은 화면만 좌우 배치 (3:4는 위아래)
        return frame_wide(shot, size, lines)
    canvas = Image.new("RGB", size, INK)
    draw = ImageDraw.Draw(canvas)

    # 은은한 라임 빛 (위쪽)
    glow(canvas, (-w * 0.3, -h * 0.25, w * 1.3, h * 0.35), 38, w // 6)

    title = title_font(int(w * 0.085))
    sub = sub_font(int(w * 0.036))
    # 긴 언어(영어 등)는 화면 폭의 90% 안에 들어올 때까지 줄임
    while max(draw.textlength(lines[0], font=title), draw.textlength(lines[1], font=title)) > w * 0.9:
        title = title_font(title.size - 4)
    while draw.textlength(lines[2], font=sub) > w * 0.9:
        sub = sub_font(sub.size - 2)
    top = int(h * 0.055)
    y = top
    for text, color in ((lines[0], LIME), (lines[1], WHITE)):
        tw = draw.textlength(text, font=title)
        draw.text(((w - tw) / 2, y), text, font=title, fill=color)
        y += int(title.size * 1.22)
    y += int(sub.size * 0.35)
    tw = draw.textlength(lines[2], font=sub)
    draw.text(((w - tw) / 2, y), lines[2], font=sub, fill=GRAY)
    text_bottom = y + sub.size

    # 기기 화면: 남은 공간에 맞춰 줄이고, 둥근 모서리 + 얇은 테두리 + 그림자
    src = Image.open(shot).convert("RGB")
    margin_top = text_bottom + int(h * 0.04)
    avail_h = h - margin_top - int(h * 0.035)
    scale = min(avail_h / src.height, (w * 0.86) / src.width)
    sw, sh = int(src.width * scale), int(src.height * scale)
    screen = src.resize((sw, sh), Image.LANCZOS)
    radius = int(sw * (0.11 if w < h * 0.6 else 0.045))
    x0 = (w - sw) // 2

    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x0 - 6, margin_top + 18, x0 + sw + 6, margin_top + sh + 30), radius, fill=(0, 0, 0, 170)
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(12, w // 47)))
    canvas.paste(shadow, (0, 0), shadow)

    bezel = int(sw * 0.018)
    ImageDraw.Draw(canvas).rounded_rectangle(
        (x0 - bezel, margin_top - bezel, x0 + sw + bezel, margin_top + sh + bezel),
        radius + bezel,
        fill=(44, 44, 52),
    )
    canvas.paste(rounded(screen, radius), (x0, margin_top), rounded(screen, radius))
    return canvas


def feature(shot: Path | None = None) -> Image.Image:
    """Google Play 그래픽 이미지 (1024x500, 투명 없음).

    왼쪽: 앱 아이콘 + "오프아워" + 한 줄 소개. 오른쪽: 스플래시의 스트리트 그래픽을 어둡게 깔고(왼쪽으로 사라지게),
    캡처가 있으면 화면 한 장을 살짝 기울여 올림. 가장자리 50px와 가운데(동영상 재생 버튼 자리)는 글자를 피함.
    """
    w, h = FEATURE_SIZE
    canvas = Image.new("RGB", (w, h), INK)

    # 오른쪽 스트리트 그래픽: 가로 띠로 잘라 어둡게, 왼쪽으로 갈수록 투명
    bg = Image.open(STREET_BG).convert("RGB")
    bw = int(w * 0.62)
    scale = bw / bg.width
    bg = bg.resize((bw, int(bg.height * scale)), Image.LANCZOS)
    top = max(0, (bg.height - h) // 2)
    bg = bg.crop((0, top, bw, top + h))
    bg = Image.blend(bg, Image.new("RGB", bg.size, INK), 0.35)
    fade = Image.new("L", bg.size, 255)
    fd = ImageDraw.Draw(fade)
    ramp = int(bw * 0.55)
    for x in range(ramp):
        fd.line((x, 0, x, h), fill=int(255 * (x / ramp) ** 1.4))
    canvas.paste(bg, (w - bw, 0), fade)

    glow(canvas, (-w * 0.25, -h * 0.6, w * 0.55, h * 0.9), 34, 90)

    # 앱 화면 한 장 (선택): 오른쪽에 살짝 기울여
    if shot is not None:
        src = Image.open(shot).convert("RGB")
        sh = int(h * 0.98)
        sw = int(src.width * sh / src.height)
        screen = rounded(src.resize((sw, sh), Image.LANCZOS), int(sw * 0.11))
        bezel = int(sw * 0.03)
        phone = Image.new("RGBA", (sw + bezel * 2, sh + bezel * 2), (0, 0, 0, 0))
        ImageDraw.Draw(phone).rounded_rectangle((0, 0, *phone.size), int(sw * 0.11) + bezel, fill=(44, 44, 52, 255))
        phone.paste(screen, (bezel, bezel), screen)
        phone = phone.rotate(-8, resample=Image.BICUBIC, expand=True)
        shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        px, py = w - phone.width - 40, int(h * 0.18)
        shadow.paste((0, 0, 0, 160), (px + 10, py + 18), phone.split()[3])
        shadow = shadow.filter(ImageFilter.GaussianBlur(18))
        canvas.paste(shadow, (0, 0), shadow)
        canvas.paste(phone, (px, py), phone)

    draw = ImageDraw.Draw(canvas)
    left = 64
    icon_size = 112
    icon = rounded(Image.open(APP_ICON).convert("RGB").resize((icon_size, icon_size), Image.LANCZOS), int(icon_size * 0.225))
    name = title_font(64)
    tag = title_font(38)

    block_h = icon_size + 28 + name.size + 22 + int(tag.size * 1.3) * 2
    y = (h - block_h) // 2
    canvas.paste(icon, (left, y), icon)
    y += icon_size + 28
    draw.text((left, y), "오프아워", font=name, fill=WHITE)
    y += name.size + 22
    for i, line in enumerate(FEATURE_TAGLINE):
        draw.text((left, y), line, font=tag, fill=LIME if i == 0 else WHITE)
        y += int(tag.size * 1.3)
    return canvas


def check_glyphs(texts: list[str]) -> None:
    """서브셋 글꼴에 없는 글자가 있으면 미리 알림 (빈 네모로 찍히지 않게)"""
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        return
    cmap = TTFont(str(FONT)).getBestCmap()
    missing = sorted({c for t in texts for c in t if not c.isspace() and ord(c) not in cmap})
    if missing:
        sys.exit(f"글꼴에 없는 글자: {''.join(missing)} — scripts/fonts/subset-fonts.py에 추가하거나 문구를 바꾸세요")


def render(src_dir: Path, out_dir: Path, kind: str) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    n = 0
    for shot in sorted(src_dir.glob("*.png")):
        lines = caption(shot.stem)
        if lines is None:
            print(f"문구 없음(건너뜀): {shot.name}")
            continue
        n += 1
        if kind == "android-foldable":
            if n > len(FOLDABLE_SIZES):
                print(f"폴더블은 최대 {len(FOLDABLE_SIZES)}장 (건너뜀): {shot.name}")
                continue
            size, ratio = FOLDABLE_SIZES[n - 1]
            name = f"{kind}_{n:02d}_{shot.stem[3:]}_{ratio}.png"
        else:
            size = SIZES[kind]
            name = f"{kind}_{n:02d}_{shot.stem[3:]}.png"
        img = frame(shot, size, lines)
        assert img.size == size
        path = out_dir / name
        img.save(path, optimize=True)
        if path.stat().st_size > MAX_BYTES:  # Play 8MB 제한: 넘으면 JPEG로
            path.unlink()
            path = path.with_suffix(".jpg")
            img.save(path, quality=92)
        print(f"저장: {path.name} {img.size} {path.stat().st_size // 1024}KB")


def main() -> None:
    if len(sys.argv) >= 3 and sys.argv[1] == "feature":
        check_glyphs(["오프아워", *FEATURE_TAGLINE])
        out_dir = Path(sys.argv[2])
        out_dir.mkdir(parents=True, exist_ok=True)
        shot = Path(sys.argv[3]) if len(sys.argv) > 3 else None
        img = feature(shot)
        assert img.size == FEATURE_SIZE
        img.save(out_dir / "feature_graphic_1024x500.png", optimize=True)
        print("저장: feature_graphic_1024x500.png", img.size)
        return
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    src_dir, out_dir, kind = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    global LANG
    LANG = sys.argv[4] if len(sys.argv) == 5 else "ko"
    if LANG != "ko" and LANG not in CAPTIONS_I18N:
        sys.exit(f"모르는 언어: {LANG} (ko en ja zh zh_Hant)")
    if LANG in ("ko", "en"):
        texts = [t for lines in (CAPTIONS.values() if LANG == "ko" else CAPTIONS_I18N["en"].values()) for t in lines]
        check_glyphs(texts)  # 앱 글꼴(서브셋)에 있는 글자인지
    kinds = ANDROID if kind == "android-all" else [kind]
    for k in kinds:
        render(src_dir, out_dir / k if kind == "android-all" else out_dir, k)


if __name__ == "__main__":
    main()
