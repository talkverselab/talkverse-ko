#!/usr/bin/env python3
"""12-10 남은 번역 묶음 19 — assets/seed(조사·어미 19개 화면, 「기본 회화 8장면」 장면·대사·주석, 낱말 꼴 표시 「(ending)」 등)와
번역 묶음에 빠진 회화 대사 줄. 앞 묶음(01~18)에 이미 있는 영어는 뺀다."""
import json, glob, re
from pathlib import Path
R = Path(__file__).resolve().parents[2]
ch = R / 'data/i18n/content_chunks'
have = set(); last = 0
for p in sorted(ch.glob('*.json')):
    if p.stem >= '19': continue
    for k, v in json.load(open(p, encoding='utf-8')).items():
        have.add(v['en']); last = max(last, int(k))
rows, seen = [], set()
def add(en, ko='', hint=''):
    if not isinstance(en, str) or not re.search('[A-Za-z]{2}', en) or en in have or en in seen: return
    seen.add(en); r = {'en': en, 'ko': ko or ''}
    if hint: r['hint'] = hint
    rows.append(r)
S = lambda n: json.load(open(R / f'assets/seed/{n}.json', encoding='utf-8'))
for r in S('particles'): add(r.get('gloss_en'), r.get('morph', ''), 'particle/ending meaning'); add(r.get('notes_en'), '', 'note about ' + r.get('morph', ''))
for r in S('scenarios'): add(r.get('title_en'), '', 'scene title'); add(r.get('setting_en'), '', 'scene setting'); add(r.get('summary_en'), '', 'scene summary')
for r in S('turns'): add(r.get('en_gloss'), r.get('ko', ''), 'line meaning'); add(r.get('learner_note_en'), '', 'learner note')
for r in S('annotations'): add(r.get('gloss_en'), r.get('surface', '') or r.get('text', ''), 'grammar annotation')
v = S('vocab'); v = v if isinstance(v, list) else next(x for x in v.values() if isinstance(x, list))
for r in v: add(r.get('gloss_en'), r.get('word', ''), 'word meaning')
for p in glob.glob(str(R / 'assets/data/dialogues/R*/*/*.json')):
    for t in json.load(open(p, encoding='utf-8')).get('turns', []): add(t.get('en'), t.get('ko', ''), 'dialogue line meaning')
d = {}
for r in rows:
    last += 1; d[str(last)] = r
(ch / '19.json').write_text(json.dumps(d, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
print(len(d), '줄', min(d, key=int), '~', max(d, key=int), sum(len(r['en']) for r in rows), '글자')
