#!/usr/bin/env python3
"""화면 문구 번역 묶음 만들기(한국어앱) — data/i18n/tr/<코드>.json(번역 원고) → assets/data/i18n/<코드>.json(앱·서버 원고).

  python3 tools/i18n/pack_ui.py           # 검사하고 묶음을 쓴다
  python3 tools/i18n/pack_ui.py --seed    # 먼저 빈 자리를 채운다: en·ja = 앱 안 사전, 그 밖 = vi 묶음에서 원문이 같은 것

검사: 원본(data/i18n/ui_src.json)에 없는 키는 버리고, 자리표 {0}{1}… 가 원문과 다르거나 원문에 없는 한글이 남은 번역은 빼고 알린다
(앱에서는 영어로 나온다). 한국어앱 문구에는 한국어 예시(…요, 반말 등)가 들어 있어 원문에 있는 한글은 남아도 된다.
새 문구가 생기면 extract_ui.py → 빠진 키만 번역해 tr/<코드>.json 에 더함 → 이 도구 → tools/script_publish.py --publish.
"""
import glob, json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HAN = re.compile('[가-힣]+')
PH = re.compile(r'\{\d+\}')
CODES = ['en', 'ja', 'zh-Hant', 'vi', 'th', 'id', 'ms', 'fil', 'my', 'km', 'lo', 'hi', 'uz', 'kk', 'mn', 'es', 'pt', 'de', 'fr', 'it', 'nl', 'zh-Hans', 'ru', 'tr', 'pl', 'hu', 'el', 'ar', 'fa']
VI = Path.home() / 'talkverse/vi/assets/data/i18n'


# 한글을 남겨도 되는 문구 = 배울 거리 자체(예시 낱말·자모)뿐 — 그 밖은 한글 남김 0(uk e4801da1)
KEEP_HAN = {'예: 안녕하세요 = {0}', '첫소리 ㅇ은 소리가 없어요 — 그림은 받침 ㅇ(ng)'}


def ok(k, v):
    if not v or v == k and HAN.search(k):
        return False
    if sorted(PH.findall(k)) != sorted(PH.findall(v)):
        return False
    hs = HAN.findall(v)
    return not hs or (k in KEEP_HAN and all(h in k for h in hs))


def seed(src):
    sys.path.insert(0, str(ROOT / 'tools/i18n'))
    from extract_ui import dict_map
    builtin = {'en': dict_map('kDictEn'), 'ja': dict_map('kDictJa')}
    for c in CODES:
        p = ROOT / f'data/i18n/tr/{c}.json'
        d = json.loads(p.read_text(encoding='utf-8')) if p.exists() else {'s': {}}
        s = d['s']
        add = 0
        vi = {}
        if (VI / f'{c}.json').exists():
            vi = json.loads((VI / f'{c}.json').read_text(encoding='utf-8')).get('s', {})
        for k in src:
            if s.get(k):
                continue
            v = builtin.get(c, {}).get(k) or vi.get(k)
            if v and ok(k, v):
                s[k] = v
                add += 1
        p.write_text(json.dumps({'s': {k: s[k] for k in sorted(s)}}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
        print(f'{c}: 채움 {add} · 있음 {sum(1 for k in src if s.get(k))}/{len(src)}')


def main():
    src = [r['ko'] for r in json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s']]
    if '--seed' in sys.argv:
        seed(src)
        return
    S = set(src)
    out_dir = ROOT / 'assets/data/i18n'
    out_dir.mkdir(parents=True, exist_ok=True)
    for c in CODES:
        p = ROOT / f'data/i18n/tr/{c}.json'
        if not p.exists():
            continue
        d = json.loads(p.read_text(encoding='utf-8')).get('s', {})
        s = {k: v for k, v in d.items() if k in S and ok(k, v)}
        bad = sum(1 for k, v in d.items() if k in S and v and not ok(k, v))
        (out_dir / f'{c}.json').write_text(json.dumps({'s': s}, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
        print(f'{c}: {len(s)}/{len(S)} · 검사에서 뺀 것 {bad}')


if __name__ == '__main__':
    main()
