#!/usr/bin/env python3
"""문법 한 장 차례(사용자 12-03 「드문 것 먼저」) — 문법 사항마다 그것이 나오는 회화 편 수를 세어
assets/data/grammar/points_ko.json 의 `eps` 에 적는다. 앱은 eps 가 적은 사항부터 보인다.
찾는 식은 lib/drama/episode_grammar_intro.dart 의 expand 와 같다. 회화나 사항을 바꾸면 다시 돌린다."""
import glob, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
P = ROOT / 'assets/data/grammar/points_ko.json'
END = r'(?=[\s\U0001F000-\U0001FFFF☀-➿️‍]*(?:[.!?…~,;:)"' + "'" + r'」ㅋㅎㅠㅜ]|$))'
FIN = {'ㄴ': 4, 'ㄹ': 8, 'ㅂ': 17, 'ㅆ': 20}

def expand(s):
    s = s.replace('{E}', END)
    for k, f in FIN.items():
        s = s.replace('{%s}' % k, '[' + ''.join(chr(0xAC00 + i * 28 + f) for i in range(399)) + ']')
    return s

d = json.load(open(P))
eps = []
for f in sorted(glob.glob(str(ROOT / 'assets/data/dialogues/**/*.json'), recursive=True)):
    e = json.load(open(f))
    eps.append([re.sub(r'\{[a-z_]+\}', '○', t['ko']) for t in e.get('turns', [])])
for p in d['points']:
    r = re.compile(expand(p['re']))
    p['eps'] = sum(1 for ts in eps if any(r.search(t) for t in ts))
json.dump(d, open(P, 'w'), ensure_ascii=False, indent=1)
open(P, 'a').write('\n')
for p in sorted(d['points'], key=lambda p: p['eps']):
    print(f"{p['eps']:4} {p['title']}")
