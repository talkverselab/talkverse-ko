#!/usr/bin/env python3
"""절벽구간 분석(2026-12-01 방식, ~/talkverse/NOTICES.md) — 분석만, 앱의 구간·키는 바꾸지 않는다.

  <kiwi 있는 python> tools/corpus/cliff_levels_ko.py <전체 빈도 CSV(word,pos,freq)> <출력.json>

빈도표 = 앱 단어표(data/corpus/lang_ko_top2500.csv, 순위·비율 그대로) + 2,501위부터는 전체 빈도 CSV 의 나머지 낱말.
끊는 법: ① 전체 55·60% 직전 = L0A·L0B 끝 ② L0 뺀 나머지의 55% 직전 = L1 끝 ③ L0·L1 뺀 나머지의 60·70·80% 직전 = L2·L3·L4 끝.
회화: 편의 턴 `ko` 를 말뭉치와 같은 규칙(kiwi 형태소, 용언 기본형, 기호·숫자·외국어 제외, {name} 제거)으로 쪼개 순위와 맞춘다. 줄 = 한 턴.
"""
import csv, glob, json, os, re, sys
from kiwipiepy import Kiwi

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from rd_ko import to_rd

VERB = ('VV', 'VA', 'VX', 'VCP', 'VCN', 'XSV', 'XSA')
DROP = ('SF', 'SP', 'SS', 'SSO', 'SSC', 'SE', 'SO', 'SW', 'SN', 'SL', 'SH', 'SB', 'W_URL', 'W_EMAIL', 'W_HASHTAG', 'W_MENTION', 'W_SERIAL', 'W_EMOJI', 'UN')
NAMES = ['L0A', 'L0B', 'L1', 'L2', 'L3', 'L4']

app = list(csv.DictReader(open(os.path.join(ROOT, 'data/corpus/lang_ko_top2500.csv'), encoding='utf-8-sig')))
full = list(csv.DictReader(open(sys.argv[1], encoding='utf-8')))
tot = sum(int(r['freq']) for r in full)
have = {r['word'] for r in app}
words = [(r['word'], r['pos'], float(r['frequency'])) for r in app] + [(r['word'], r['pos'], int(r['freq']) / tot) for r in full if r['word'] not in have]
s = sum(w[2] for w in words)
f = [w[2] / s for w in words]  # 합 = 1 로 맞춤(앱 표와 다시 센 표의 토큰 수 차이 0.01% 미만)
cum = []; a = 0
for x in f: a += x; cum.append(a * 100)


def ends(start, targets):
    base, acc, out, ti = sum(f[start:]), 0, [], 0
    for i in range(start, len(f)):
        acc += f[i]
        while ti < len(targets) and acc / base * 100 >= targets[ti]:
            out.append(i); ti += 1
    return out


g1 = ends(0, [55, 60, 70, 80]); l0 = g1[1]
g2 = ends(l0, [55, 60, 70, 80]); l1 = g2[0]
g3 = ends(l1, [55, 60, 70, 80])
E = [g1[0], g1[1], l1, g3[1], g3[2], g3[3]]
rank = {w[0]: i + 1 for i, w in enumerate(words)}

kiwi = Kiwi()
eps = []
for p in sorted(glob.glob(os.path.join(ROOT, 'assets/data/dialogues/R[0-4]/*/*.json'))):
    e = json.load(open(p, encoding='utf-8')); lines = []
    for t in e.get('turns', []):
        txt = re.sub(r'\{name\}(아|야|이)?', ' ', t.get('ko', ''))
        rs = []
        for k in kiwi.tokenize(txt):
            tag = k.tag.split('-')[0]
            if tag in DROP or not re.search(r'[가-힣ㄱ-ㅎㅏ-ㅣ]', k.form): continue
            rs.append(rank.get(k.form + '다' if tag in VERB else k.form, 10 ** 9))
        if rs: lines.append(rs)
    eps.append({'id': e['id'], 'region': e.get('region', 'R1'), 'island': e.get('island', ''), 'title': e.get('title', ''), 'lines': lines})


def cover(end, sel=None):
    L = [l for e in eps if sel is None or sel(e) for l in e['lines']]
    tk = [r for l in L for r in l]
    return round(sum(r <= end for r in tk) / len(tk) * 100, 1), round(sum(all(r <= end for r in l) for l in L) / len(L) * 100, 1)


def rows(names, es, start, base_start=None):
    out, prev = [], start
    for n, e in zip(names, es):
        sh = sum(f[prev:e]) * 100; kn, ln = cover(e)
        o = {'level': n, 'from': prev + 1, 'to': e, 'words': e - prev, 'share': round(sh, 2), 'cum': round(cum[e - 1], 2),
             'per100': round(sh / (e - prev) * 100, 2), 'known': kn, 'lines': ln, 'c_first': round(f[prev] * tot), 'c_last': round(f[e - 1] * tot)}
        if base_start is not None: o['rest_cum'] = round(sum(f[base_start:e]) / sum(f[base_start:]) * 100, 1)
        out.append(o); prev = e
    return out


used = {r for e in eps for l in e['lines'] for r in l}
OUT = 10000  # 「L4 밖」 표시는 10,000위까지
merged = rows(NAMES + ['L4 밖'], E + [OUT], 0)
prev = 0
for o in merged:
    o['in_conv'] = round(sum(1 for r in range(o['from'], o['to'] + 1) if r in used) / o['words'] * 100, 1)
place = []
for e in eps:
    tk = [r for l in e['lines'] for r in l]; pc = [sum(r <= x for r in tk) / len(tk) * 100 for x in E]
    lv = next((NAMES[i] for i, v in enumerate(pc) if v >= 90), 'L4 밖')
    place.append({'id': e['id'], 'region': e['region'], 'island': e['island'], 'title': e['title'], 'level': lv, 'pc': [round(v, 1) for v in pc]})
byreg = {}
for r in ('R0', 'R1', 'R2', 'R3'):
    byreg[r] = {'n': sum(e['region'] == r for e in eps), 'known': [cover(x, lambda e, r=r: e['region'] == r) for x in E]}
vocab = {x['word']: x.get('gloss_en') or '' for x in json.load(open(os.path.join(ROOT, 'assets/seed/vocab.json'), encoding='utf-8'))}
res = {'ends': dict(zip(NAMES, E)), 'types': len(words), 'tokens': tot, 'episodes': len(eps), 'turns': sum(len(e['lines']) for e in eps),
       'merged': merged,
       'g1': rows(['L0A', 'L0B', 'L1', 'L2', 'L3'], g1 + [OUT], 0),
       'g2': rows(['L1', 'L2', 'L3', 'L4', 'L4 밖'], g2 + [OUT], l0, l0),
       'g3': rows(['L2', 'L3', 'L4', 'L5', '그 밖'], g3 + [OUT], l1, l1),
       'cuts': {'g1': g1, 'g2': g2, 'g3': g3}, 'byreg': byreg, 'place': place,
       'curve': [round(c, 3) for c in cum[:OUT]],
       'words': [[w[0], w[1], to_rd(w[0]), vocab.get(w[0], '')] for w in words[:E[-1]]]}
json.dump(res, open(sys.argv[2], 'w', encoding='utf-8'), ensure_ascii=False)
print(res['ends'], len(words), round(s, 5))
for o in merged: print(o)
print(byreg)
from collections import Counter
print(Counter((p['region'], p['level']) for p in place))
