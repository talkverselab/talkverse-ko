#!/usr/bin/env python3
"""학습 자료 뜻풀이 뽑기(한국어앱) — assets/data 의 **영어** 뜻풀이·설명을 번역 원본 `data/i18n/content_src/<갈래>.json` 으로.

  python3 tools/i18n/extract_content.py

한국어앱은 뜻풀이(회화 뜻·메모·낱말 뜻·문법 설명·TOPIK 안내)가 처음부터 영어라, 영어 문장을 키로 삼는다.
· 뽑는 칸: en · note · goal · meaning · tip · title · head · subtitle · rule · plan · *_en(그 칸 값에 로마자가 있을 때).
  로마자 독음(rd)·도구 메모(_meta)·한국어 본문(ko)은 뽑지 않는다.
· 항목 = {"en": 영어, "ko": 같은 자리의 한국어(있으면 — 뜻을 잡는 데 쓴다)}.
· 갈래 차례 = 배우는 차례. 앞 갈래에 나온 문장은 뒤 갈래에서 뺀다. 화면 문구(ui_src.json 의 en)와 같은 문장도 뺀다.
· 번역 원고 data/i18n/content_tr/<코드>/<갈래>.json {영어: 번역} → tools/i18n/pack_content.py 가 서버 묶음으로.
지침 data/i18n/TRANSLATE_CONTENT_BRIEF.md. 번역은 나중에(사용자 12-03 「내용은 Sonnet 으로 나중에」).
"""
import glob, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / 'assets/data'
LAT = re.compile('[A-Za-z]')
KEYS = {'en', 'note', 'goal', 'meaning', 'tip', 'title', 'head', 'subtitle', 'rule', 'plan'}
AREAS = ['sentences', 'grammar', 'freq', 'vocab', 'hanja', 'topik', 'map_places.json', 'dialogues']


def want(k, v):
    return isinstance(v, str) and (k in KEYS or k.endswith('_en')) and LAT.search(v) and v.strip()


def walk(o, out):
    if isinstance(o, dict):
        ctx = o.get('ko') if isinstance(o.get('ko'), str) else (o.get('word') if isinstance(o.get('word'), str) else '')
        for k, v in o.items():
            if k in ('_meta', 'rd', 'lemmas'):
                continue
            if want(k, v):
                out.append((v, ctx))
            elif isinstance(v, list) and (k in KEYS or k.endswith('_en')):
                out.extend((x, ctx) for x in v if isinstance(x, str) and LAT.search(x))
            elif isinstance(v, (dict, list)):
                walk(v, out)
    elif isinstance(o, list):
        for v in o:
            walk(v, out)


def main():
    ui = {r['en'] for r in json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s'] if r['en']}
    seen, dst = set(ui), ROOT / 'data/i18n/content_src'
    dst.mkdir(parents=True, exist_ok=True)
    tot = 0
    for a in AREAS:
        files = [DATA / a] if a.endswith('.json') else sorted(Path(p) for p in glob.glob(str(DATA / a / '**/*.json'), recursive=True))
        out = []
        for p in files:
            walk(json.loads(p.read_text(encoding='utf-8')), out)
        rows = []
        for en, ko in out:
            if en in seen:
                continue
            seen.add(en)
            rows.append({'en': en, 'ko': ko} if ko else {'en': en})
        name = a.replace('.json', '')
        (dst / f'{name}.json').write_text(json.dumps(rows, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
        tot += len(rows)
        print(f'{name}: {len(rows)}문장 · {sum(len(r["en"]) for r in rows):,}글자')
    # 낱말 뜻풀이: 앱 자체 빈도 단어장(assets/seed/vocab.json 의 gloss_en) — 어미·조사 설명 「(ending)」 은 뺀다
    rows = []
    for w in json.loads((ROOT / 'assets/seed/vocab.json').read_text(encoding='utf-8')):
        en = (w.get('gloss_en') or '').strip()
        if en and not en.startswith('(') and LAT.search(en) and en not in seen:
            seen.add(en); rows.append({'en': en, 'ko': w['word']})
    (dst / 'words.json').write_text(json.dumps(rows, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    tot += len(rows)
    print(f'words: {len(rows)}문장 · {sum(len(r["en"]) for r in rows):,}글자')
    print('합계', tot)


if __name__ == '__main__':
    main()
