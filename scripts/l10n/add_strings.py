"""앱 문구를 다섯 언어 ARB 파일(lib/l10n)에 한꺼번에 넣습니다.

사용: python3 scripts/l10n/add_strings.py < strings.json
strings.json 모양:
  {
    "settingsTitle": {"ko": "설정", "en": "Settings", "ja": "設定", "zh": "设置", "zh_Hant": "設定"},
    "listCount": {"ko": "{count}곳", "en": "{count}", ..., "placeholders": {"count": {"type": "int"}}, "description": "..."}
  }
같은 키가 있으면 덮어씁니다. 원본(ko)에만 설명·placeholders를 둡니다.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2] / "lib" / "l10n"
FILES = {"ko": "app_ko.arb", "en": "app_en.arb", "ja": "app_ja.arb", "zh": "app_zh.arb", "zh_Hant": "app_zh_Hant.arb"}


def main() -> None:
    entries = json.load(sys.stdin)
    arbs = {lang: json.loads((ROOT / f).read_text(encoding="utf-8")) for lang, f in FILES.items()}
    for key, e in entries.items():
        missing = [lang for lang in FILES if lang not in e]
        if missing:
            sys.exit(f"{key}: 빠진 언어 {missing}")
        for lang in FILES:
            arbs[lang][key] = e[lang]
        meta = {k: e[k] for k in ("description", "placeholders") if k in e}
        if meta:
            arbs["ko"]["@" + key] = meta
    for lang, f in FILES.items():
        (ROOT / f).write_text(json.dumps(arbs[lang], ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{len(entries)}개 문구 추가 → {', '.join(FILES.values())}")


if __name__ == "__main__":
    main()
