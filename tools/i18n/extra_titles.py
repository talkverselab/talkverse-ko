#!/usr/bin/env python3
"""짧은 제목(언어감각 회차·급 제목, TOPIK 주제·과제 이름)을 뜻풀이 번역 14번 묶음으로 — content_chunks.py 가 만든 13묶음 뒤에 번호를 이어 붙인다.
content_chunks.py 를 다시 돌려 번호가 바뀌면 이 파일도 다시 돌릴 것."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
rows = []
d = json.loads((ROOT / 'assets/data/grammar/sense_course.json').read_text(encoding='utf-8'))
for lv in d['levels']:
    rows.append({'en': lv['title'], 'ko': ''})
    rows += [{'en': ls['title'], 'ko': ''} for ls in lv.get('lessons', [])]
for p in sorted((ROOT / 'assets/data/topik').glob('*.json')):
    t = json.loads(p.read_text(encoding='utf-8'))
    rows += [{'en': x['en'], 'ko': x.get('ko', '')} for x in t.get('tasks', [])]
    rows += [{'en': x['title_en'], 'ko': x.get('title', '')} for x in t.get('topics', []) if x.get('title_en')]
# 화면 문구와 영어가 같아 화면 번역이 대신 들어가던 낱말·한자 뜻(공통 수정 1번, 12-08) — 낱말 뜻으로 따로 옮긴다
rows += [{'en': 'high', 'ko': '높다'}, {'en': 'All', 'ko': '다, 모두'}, {'en': 'Flat', 'ko': '납작하다'}]
ch = ROOT / 'data/i18n/content_chunks'
have = {v['en'] for p in sorted(ch.glob('*.json')) if p.stem != '14' for v in json.loads(p.read_text(encoding='utf-8')).values()}
last = max(int(k) for k in json.loads((ch / '13.json').read_text(encoding='utf-8')))
out, seen = {}, set()
for r in rows:
    if r['en'] in have or r['en'] in seen or not r['en']:
        continue
    seen.add(r['en']); last += 1; out[str(last)] = r
(ch / '14.json').write_text(json.dumps(out, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
print(len(out), '줄 →', ch / '14.json')
