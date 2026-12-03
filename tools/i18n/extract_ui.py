#!/usr/bin/env python3
"""화면 문구 뽑기(한국어앱) — 번역 원본 `data/i18n/ui_src.json` 을 만든다.

  python3 tools/i18n/extract_ui.py

한국어앱은 화면 문구를 tr('…')·trf('…', […]) 로만 옮긴다(회화·단어 콘텐츠가 한국어라 vi 처럼 Text 전체를 옮기지 않는다).
원본 = lib/**/*.dart 의 tr/trf 문자열(붙여 쓴 조각은 이어서) ∪ 앱 안 영어 사전(kDictEn) 키(변수로 tr 에 넘기는 문구까지 잡힘).
ui_src.json = {"s": [{"ko": 원문, "en": 앱 안 영어(있으면)}]} — 번역 담당은 en 을 참고로 옮긴다.
"""
import glob, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HAN = re.compile('[가-힣]')
STR = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")"""
CALL = re.compile(r"\btrf?\(\s*((?:" + STR + r"\s*)+)[,)]")


def unq(lit):
    body = lit[1:-1]
    return re.sub(r"\\(.)", lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), body)


def dict_map(name):
    s = (ROOT / 'lib/core/l10n_dict.dart').read_text(encoding='utf-8')
    m = re.search(name + r" = \{(.*?)\n\};", s, re.S)
    out = {}
    body = re.sub(r"^\s*//.*$", "", m.group(1), flags=re.M)  # 주석 줄은 뺀다
    for k, v in re.findall(r"(" + STR + r")\s*:\s*(" + STR + r")\s*,", body):
        out[unq(k)] = unq(v)
    return out


def main():
    keys = set()
    for p in sorted(glob.glob(str(ROOT / 'lib/**/*.dart'), recursive=True)):
        if p.endswith('l10n_dict.dart'):
            continue
        src = Path(p).read_text(encoding='utf-8')
        for m in CALL.finditer(src):
            if '$' in m.group(1):
                continue  # 보간이 든 tr 은 옮길 수 없다(trf 로 바꿀 것)
            k = ''.join(unq(x) for x in re.findall(STR, m.group(1)))
            if HAN.search(k):
                keys.add(k)
    en = dict_map('kDictEn')
    keys |= {k for k in en if HAN.search(k)}
    rows = [{'ko': k, 'en': en.get(k, '')} for k in sorted(keys)]
    out = ROOT / 'data/i18n/ui_src.json'
    out.write_text(json.dumps({'s': rows}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    print('문구', len(rows), '영어 없음', sum(1 for r in rows if not r['en']), '→', out.relative_to(ROOT))


if __name__ == '__main__':
    main()
