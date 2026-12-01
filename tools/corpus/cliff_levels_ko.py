#!/usr/bin/env python3
"""절벽구간 분석(2026-12-01 방식, ~/talkverse/NOTICES.md) — 분석만, 앱의 구간·키는 바꾸지 않는다.

  <kiwi 있는 python> tools/corpus/cliff_levels_ko.py <morph_counts.csv> <출력.json> [word_counts.csv]

빈도표 = count_units_ko.py 의 형태소 단위 표에서 사람·땅 이름(고유명사)과 5회차 미만에만 나온 말을 뺀 것(uk 12-01 「원형으로 묶고 이름·오타는 뺀다」).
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
NAMES = ['L0A', 'L0B', 'L1', 'L2', 'L3', 'L4', '학습범위 밖']

MINW = 5  # 이 회차 수보다 적게 나온 말은 뺀다(한 작품에 몰린 이름·오타)
full = list(csv.DictReader(open(sys.argv[1], encoding='utf-8')))
tot_all = sum(int(r['freq']) for r in full)
keep = [r for r in full if r['pos'] != 'NNP' and int(r['works']) >= MINW]
tot = sum(int(r['freq']) for r in keep)
DROPPED = {'names_types': sum(r['pos'] == 'NNP' for r in full), 'names_share': round(sum(int(r['freq']) for r in full if r['pos'] == 'NNP') / tot_all * 100, 2),
           'rare_types': sum(r['pos'] != 'NNP' and int(r['works']) < MINW for r in full),
           'rare_share': round(sum(int(r['freq']) for r in full if r['pos'] != 'NNP' and int(r['works']) < MINW) / tot_all * 100, 2), 'tokens_all': tot_all, 'types_all': len(full)}
words = [(r['word'], r['pos'], int(r['freq']) / tot) for r in keep]
f = [w[2] for w in words]
LIMIT = int(sys.argv[sys.argv.index('--limit') + 1]) if '--limit' in sys.argv else 3000  # 낱말 3,000개에서 끊는다(사용자 12-01) — 이 3,000개의 합을 100% 로 놓고 구간을 자른다
fl = f[:LIMIT]; fs = sum(fl)
cum = []; a = 0
for x in f: a += x; cum.append(a * 100)  # 전체 대사 기준 누적
tcum = []; a = 0
for x in fl: a += x; tcum.append(a / fs * 100)  # 3,000어 안 누적


def ends(start, targets):
    base, acc, out, ti = sum(fl[start:]), 0, [], 0
    for i in range(start, len(fl)):
        acc += fl[i]
        while ti < len(targets) and acc / base * 100 >= targets[ti]:
            out.append(i); ti += 1
    return out


g1 = ends(0, [55, 60, 70, 80]); l0 = g1[1]
g2 = ends(l0, [55, 60, 70, 80]); l1 = g2[0]
g3 = ends(l1, [55, 60, 70, 80])
g4 = ends(g3[1], [55, 60, 70, 80])  # L0·L1·L2 를 뺀 나머지로 다시 끊기
# 확정(사용자 12-01 「2503에서 끊어」): L2 = L0·L1 뺀 나머지의 60% 직전, L3 = L0·L1·L2 뺀 나머지의 55% 직전, 그 뒤는 지우지 않고 「학습범위 밖」
# 12-01 뒤에: 「지금 L3 안에 L3 L4를 넣어」 — 1,351~2,503 을 L0·L1 뺀 나머지의 70% 자리(g3[2])에서 L3·L4 로 나눈다
E = [g1[0], g1[1], l1, g3[1], g3[2], g4[0], LIMIT]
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
        o = {'level': n, 'from': prev + 1, 'to': e, 'words': e - prev, 'share': round(sh, 2), 'cum': round(cum[e - 1], 2), 'tcum': round(tcum[e - 1], 2),
             'per100': round(sh / (e - prev) * 100, 2), 'known': kn, 'lines': ln, 'c_first': round(f[prev] * tot), 'c_last': round(f[e - 1] * tot)}
        if base_start is not None: o['rest_cum'] = round(sum(fl[base_start:e]) / sum(fl[base_start:]) * 100, 1)
        out.append(o); prev = e
    return out


used = {r for e in eps for l in e['lines'] for r in l}
OUT = LIMIT  # 「L4 밖」 = L4 끝 다음부터 3,000위까지
merged = rows(NAMES, E, 0)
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
EX = json.load(open(os.path.join(ROOT, 'data/corpus/cliff_exclude_ko.json'), encoding='utf-8'))
why = {k: r for r, ws in EX.items() if not r.startswith('_') for k in ws}
def reason(w): return why.get(f'{w[0]}/{w[1]}') or why.get(w[0]) or ''
rem_why = {k: r for r, ws in EX['_removed'].items() for k in ws}
th = keep[E[5] - 1]['freq']
removed = [[r['word'], rem_why.get(r['word'], '사람 이름' if r['pos'] == 'NNP' else '5회차 미만에만 나옴'), int(r['freq'])] for r in full
           if (r['pos'] == 'NNP' or int(r['works']) < MINW) and int(r['freq']) >= int(th)]
vocab = {x['word']: x.get('gloss_en') or '' for x in json.load(open(os.path.join(ROOT, 'assets/seed/vocab.json'), encoding='utf-8'))}
WU = None
if len(sys.argv) > 3 and sys.argv[3].endswith('.csv'):  # 낱말 단위 표(조사·어미를 세지 않음) — 견줄 값
    wf = list(csv.DictReader(open(sys.argv[3], encoding='utf-8'))); wt = sum(int(r['freq']) for r in wf)
    wk = [int(r['freq']) for r in wf if r['pos'] != 'NNP' and int(r['works']) >= MINW]; ws = sum(wk)
    def e2(start, targets):
        base, acc, out, ti = sum(wk[start:]), 0, [], 0
        for i in range(start, len(wk)):
            acc += wk[i]
            while ti < len(targets) and acc / base * 100 >= targets[ti]: out.append(i); ti += 1
        return out
    a_, b_ = e2(0, [55, 60]); (c_,) = e2(b_, [55]); d_ = e2(c_, [60, 70, 80]); we = [a_, b_, c_] + d_; prev = 0; WU = {'types': len(wk), 'tokens': ws, 'dropped': round(100 - ws / wt * 100, 1), 'rows': []}
    for n_, e_ in zip(['L0A', 'L0B', 'L1', 'L2', 'L3', 'L4'], we):
        WU['rows'].append({'level': n_, 'from': prev + 1, 'to': e_, 'words': e_ - prev, 'share': round(sum(wk[prev:e_]) / ws * 100, 2), 'cum': round(sum(wk[:e_]) / ws * 100, 2)}); prev = e_
res = {'ends': dict(zip(NAMES, E)), 'types': len(words), 'tokens': tot, 'dropped': DROPPED, 'word_unit': WU, 'episodes': len(eps), 'turns': sum(len(e['lines']) for e in eps),
       'merged': merged,
       'g1': rows(['L0A', 'L0B', 'L1', 'L2', 'L3'], g1 + [OUT], 0),
       'g2': rows(['L1', 'L2', 'L3', 'L4', 'L4 밖'], g2 + [OUT], l0, l0),
       'g3': rows(['L2', 'L3', 'L4', 'L5', '그 밖'], g3 + [OUT], l1, l1),
       'g4': rows(['L3', 'L4', 'L5', 'L6', '그 밖'], g4 + [OUT], g3[1], g3[1]),
       'cuts': {'g1': g1, 'g2': g2, 'g3': g3, 'g4': g4}, 'byreg': byreg, 'place': place,
       'curve': [round(c, 3) for c in tcum], 'limit': LIMIT, 'limit_cum': round(cum[LIMIT - 1], 2),
       'words': [[w[0], w[1], to_rd(w[0]), vocab.get(w[0], ''), reason(w)] for w in words[:LIMIT]], 'removed': removed}
json.dump(res, open(sys.argv[2], 'w', encoding='utf-8'), ensure_ascii=False)
print(res['ends'], len(words), DROPPED)
from collections import Counter as _C
prev = 0
for nme, e in zip(NAMES[:6], E[:6]):
    c = _C(reason(w) for w in words[prev:e] if reason(w)); print(nme, e - prev, '제외', sum(c.values()), dict(c)); prev = e
miss = [k for k in why if not any(k in (w[0], f'{w[0]}/{w[1]}') for w in words[:E[5]])]; print('표에 없는 제외 낱말', miss)
for o in merged: print(o)
print(byreg)
from collections import Counter
print(Counter((p['region'], p['level']) for p in place))
