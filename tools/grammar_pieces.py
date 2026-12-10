#!/usr/bin/env python3
"""절벽 단어 목록의 문법 조각 → 언어감각 「G 문법 조각」 단계 + 단어 화면용 하다 뿌리 표(사용자 12-10 「문법사항은 언어감각익힘으로, 종류별로」).
  python3 tools/grammar_pieces.py
입력 data/grammar_words/out_a.json·out_b.json(BRIEF.md 대로 만든 것) →
  assets/data/grammar/sense_course.json 의 levels 끝에 id 'G' 단계(종류마다 참고 회차 하나, 항목 = 요점 하나)를 넣거나 바꾼다.
  assets/data/grammar/grammar_pieces_ko.json = {"roots": {뿌리: {word, rd, en}}} — 단어 화면은 pos=grammar 중 이 뿌리만 「죄송하다」 꼴로 남긴다."""
import json, pathlib, sys
R = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(R / 'tools'))
from rd_ko import to_rd

CATS = [('particle', 'Particles', '조사'), ('final', 'Sentence endings', '문장 끝 어미'), ('connective', 'Linking endings', '연결 어미'),
        ('prefinal', 'Tense & honorific pieces', '시제·높임'), ('adnominal', 'Noun-making & describing forms', '꾸미는 꼴·명사 꼴'),
        ('bound', 'Bound nouns & set phrases', '의존명사·굳은 표현'), ('affix', 'Prefixes & suffixes', '접사'), ('other', 'Dialect & old forms', '사투리·옛말')]

items = json.load(open(R / 'data/grammar_words/out_a.json')) + json.load(open(R / 'data/grammar_words/out_b.json'))
vocab = {x['rank']: x for x in json.load(open(R / 'assets/seed/vocab.json'))}
want = {r for r, x in vocab.items() if x.get('pos') == 'grammar' and r <= 2000 and x['word'] != '하다'}
got = [r for it in items for r in it['ranks']]
assert sorted(got) == sorted(want), (set(want) - set(got), [r for r in got if got.count(r) > 1 or r not in want])
bad = [it for it in items if it['cat'] not in {c for c, _, _ in CATS} | {'root'}]
assert not bad, bad

extra = json.load(open(R / 'data/grammar_words/out_c.json'))   # pos 가 noun·verb 로 잡힌 의존명사·굳은 표현 — 단어 화면에서 빼고 여기로
hide = json.load(open(R / 'data/grammar_words/hide.json'))        # 이름·분석 조각·욕설(12+) — 단어 화면에서 숨김
assert all(vocab[it['ranks'][0]]['word'] == it['word'] for it in extra)
items += extra
roots = {}
for it in items:
    if it['cat'] == 'root':
        for r in it['ranks']:
            roots[vocab[r]['word']] = {'word': it['head'], 'rd': to_rd(it['head']), 'en': it['en']}

lessons = []
for cat, title, _ in CATS:
    its = sorted((it for it in items if it['cat'] == cat), key=lambda it: min(it['ranks']))
    if not its:
        continue
    pts = []
    for it in its:
        ko = (it.get('ko') or '').strip()
        pts.append({'head': f"{it['head']}  {it['en']}", 'tip': it.get('tip', ''),
                    'sentences': [{'ko': ko, 'rd': to_rd(ko), 'en': it.get('en_ex', '')}] if ko else []})
    lessons.append({'id': f'G-{cat}', 'kind': 'ref', 'title': title, 'points': pts})

sp = R / 'assets/data/grammar/sense_course.json'
d = json.load(open(sp))
d['levels'] = [lv for lv in d['levels'] if lv['id'] != 'G'] + [{'id': 'G', 'title': 'Grammar pieces from the word list', 'lessons': lessons}]
sp.write_text(json.dumps(d, ensure_ascii=False, indent=1) + '\n')
(R / 'assets/data/grammar/grammar_pieces_ko.json').write_text(json.dumps({'roots': roots, 'moved': [it['word'] for it in extra], 'hide': hide}, ensure_ascii=False, indent=1) + '\n')
print('항목', len(items), '| 뿌리', len(roots), '|', ' · '.join(f"{t} {len(l['points'])}" for (c, t, _), l in zip([c for c in CATS if any(l['id'] == f'G-{c[0]}' for l in lessons)], lessons)))
