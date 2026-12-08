#!/usr/bin/env python3
"""12-08 추가 번역 묶음(uk 「전체 재개」): 15 = 회화 편 제목(한국어 제목이 열쇠 — en 과 ko 가 같다, 영어 화면용 번역도 필요), 16 = 문법 설명, 17 = TOPIK.
번호는 14번 묶음 뒤에 잇는다. content_chunks.py·extra_titles.py 를 다시 돌려 번호가 바뀌면 이것도 다시."""
import json, glob
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
ch = ROOT / 'data/i18n/content_chunks'
base = {p.stem: json.loads(p.read_text(encoding='utf-8')) for p in sorted(ch.glob('*.json')) if p.stem <= '14'}
have = {v['en'] for d in base.values() for v in d.values()}
last = max(int(k) for d in base.values() for k in d)

titles, seen = [], set()
for p in sorted(glob.glob(str(ROOT / 'assets/data/dialogues/**/*.json'), recursive=True)):
    d = json.loads(Path(p).read_text(encoding='utf-8'))
    if isinstance(d, dict) and 'turns' in d and d.get('title') and d['title'] not in seen and d['title'] not in have:
        seen.add(d['title'])
        titles.append({'en': d['title'], 'ko': d['title'], 'hint': (d.get('goal') or d.get('scene') or '')[:120]})
def rest(name):
    out = []
    for r in json.loads((ROOT / f'data/i18n/content_src/{name}.json').read_text(encoding='utf-8')):
        if r['en'] not in have and r['en'] not in seen:
            seen.add(r['en']); out.append(r)
    return out
for n, rows in (('15', titles), ('16', rest('grammar')), ('17', rest('topik'))):
    d = {}
    for r in rows:
        last += 1; d[str(last)] = r
    (ch / f'{n}.json').write_text(json.dumps(d, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    print(n, len(d), '줄', min(d, key=int), '~', max(d, key=int), sum(len(r['en']) for r in rows), '글자')
