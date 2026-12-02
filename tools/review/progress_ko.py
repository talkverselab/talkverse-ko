#!/usr/bin/env python3
"""진행률 페이지 — 레벨별 회화 편 수 · 레벨별 낱말(그 레벨까지 배우면서 만나는 낱말) · 회화별 절벽구간 낱말 커버율(uk 공지 12-02, 본보기 vi tools/review/progress_vi.py).

  <kiwi python> tools/review/progress_ko.py ~/corpus_ko/kr/morph_counts.csv <출력 폴더>   → progress.html · data/review/cliff_classify_ko.csv

절벽구간 = 사용자 확정 12-01(형태소 단위, 이름·5회차 미만 뺌, 상위 5,000어): L0 1~84 · L1 ~417 · L2 ~1,350 · L3 ~1,754 · L4 ~2,503, 그 뒤 학습범위 밖.
옛 회화 분류(vi 의 「남길 기준」): 그 레벨까지 낱말 90% 이상 + 그 레벨 밖 낱말 4종 이하 + 그 구간 낱말을 L2 3종·L3 4종 이상이면 그 레벨(가장 낮은 레벨), 아니면 L4.
"""
import csv, datetime, glob, html, json, os, re, sys, collections
from kiwipiepy import Kiwi

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
e = html.escape
ENDS = [('L0', 84), ('L1', 417), ('L2', 1350), ('L3', 1754), ('L4', 2503)]; LV = [x[0] for x in ENDS]
VERB = ('VV', 'VA', 'VX', 'VCP', 'VCN', 'XSV', 'XSA')
DROP = ('SF', 'SP', 'SS', 'SSO', 'SSC', 'SE', 'SO', 'SW', 'SN', 'SL', 'SH', 'SB', 'W_URL', 'W_EMAIL', 'W_HASHTAG', 'W_MENTION', 'W_SERIAL', 'W_EMOJI', 'UN')
col = {'L0': 'c0', 'L1': 'c2', 'L2': 'c3', 'L3': 'c5', 'L4': 'c6', '밖': 'c4'}
DK = {'travel': '여행', 'life': '생활', 'love': '연애', 'friends': '친구·문화', 'work': '일·공부'}
MERGE = {'survival': 'travel', 'culture': 'friends', 'study': 'work'}
RN = {'R0': '왕초보', 'R1': '초보', 'R2': '중급', 'R3': '고급'}
MINKIND = {'L2': 3, 'L3': 4}

keep = [r for r in csv.DictReader(open(sys.argv[1], encoding='utf-8')) if r['pos'] != 'NNP' and int(r['works']) >= 5][:5000]
rank = {r['word']: i + 1 for i, r in enumerate(keep)}
EX = json.load(open(os.path.join(ROOT, 'data/corpus/cliff_exclude_ko.json'), encoding='utf-8'))
why = {k for r, ws in EX.items() if not r.startswith('_') for k in ws}
excluded = lambda r: r['word'] in why or f"{r['word']}/{r['pos']}" in why
def lv_of(rk):
    for n, end in ENDS:
        if rk <= end: return n
    return '밖'

kiwi = Kiwi()
def toks(t):
    o = []
    for k in kiwi.tokenize(re.sub(r'\{name\}(아|야|이)?', ' ', t)):
        tag = k.tag.split('-')[0]
        if tag in DROP or not re.search(r'[가-힣ㄱ-ㅎㅏ-ㅣ]', k.form): continue
        o.append(k.form + '다' if tag in VERB else k.form)
    return o

eps = []
for p in sorted(glob.glob(os.path.join(ROOT, 'assets/data/dialogues/R[0-4]/*/*.json'))):
    d = json.load(open(p, encoding='utf-8')); tk = [w for t in d['turns'] for w in toks(t.get('ko', ''))]
    lv = [lv_of(rank.get(w, 10 ** 9)) for w in tk]; n = len(tk)
    cum = []; acc = 0
    for l in LV: acc += sum(x == l for x in lv); cum.append(acc / n * 100)
    level = 'L4'
    for i, l in enumerate(LV[1:4], 1):
        out_kinds = {w for w, x in zip(tk, lv) if (LV + ['밖']).index(x) > i}
        band_kinds = {w for w, x in zip(tk, lv) if x == l}
        if cum[i] >= 90 and len(out_kinds) <= 4 and len(band_kinds) >= MINKIND.get(l, 0): level = l; break
    eps.append({'id': d['id'], 'title': d.get('title', ''), 'region': d.get('region', 'R1'), 'dom': MERGE.get(d.get('island', ''), d.get('island', '')), 'kind': d.get('kind', ''),
                'turns': len(d['turns']), 'n': n, 'cum': cum, 'level': level, 'words': set(tk)})
with open(os.path.join(ROOT, 'data/review/cliff_classify_ko.csv'), 'w', encoding='utf-8-sig', newline='') as fo:
    w = csv.writer(fo); w.writerow(['id', 'title', 'region', 'topic', 'kind', 'turns', 'tokens', 'level', 'L0%', 'L1%', 'L2%', 'L3%', 'L4%'])
    for x in eps: w.writerow([x['id'], x['title'], x['region'], x['dom'], x['kind'], x['turns'], x['n'], x['level']] + [f'{v:.1f}' for v in x['cum']])

D = {l: [x for x in eps if x['level'] == l] for l in LV}
seen = {l: set().union(*[x['words'] for x in D[l]]) if D[l] else set() for l in LV}
L0S = [x for st in json.load(open(os.path.join(ROOT, 'assets/data/sentences/ko_l0_sentences.json'), encoding='utf-8'))['sets'] for x in st['sentences']]
for x in L0S: seen['L0'] |= set(toks(x['ko']))   # L0 는 회화가 아니라 「자주 쓰는 문장」으로 만난다
allseen = set().union(*seen.values()); cum = set(); WS = {}; prev = 0
for l, end in ENDS:
    ws = keep[prev:end]; prev = end; learn = [r['word'] for r in ws if not excluded(r)]; cum |= seen[l]
    WS[l] = dict(total=len(ws), learn=len(learn), ex=len(ws) - len(learn), upto=sum(w in cum for w in learn), any=sum(w in allseen for w in learn))
GOAL = {'L0': ('화자들이 가장 많이 쓰는 문장', '자주 쓰는 문장', None), 'L1': ('챗으로 갈 수 있는 교두보', '짧은 채팅(8줄)', 40), 'L2': ('친구를 만들 수 있는 교두보', '연애 위주의 긴 채팅·대화(8~12줄)', 30),
        'L3': ('일상 회화 가능', '장면 회화(12~16줄)', 40), 'L4': ('원하는 분야의 이야기 가능', '다섯 주제로 나눔', None)}
PCT = 95
meter = lambda a, b, c: f'<div class="mt"><span class="{c}" style="width:{min(a / b * 100 if b else 0, 100):.0f}%"></span></div><span class="mv">{a:,}/{b:,} · {(a / b * 100 if b else 0):.0f}%</span>'
def drow(l):
    g = GOAL[l]; n = len(D[l])
    if l == 'L0': return f'<tr><th><span class="dot {col[l]}"></span>L0</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>문장 {len(L0S)}개<span class="sub">앱에 게시 · 음성은 기기 TTS</span></td><td class="m">—</td></tr>'
    goal = meter(0, g[2], col[l]) if g[2] else '—'
    by = ' · '.join(f'{RN[r]} {sum(x["region"] == r for x in D[l])}' for r in RN if any(x['region'] == r for x in D[l]))
    return f'<tr><th><span class="dot {col[l]}"></span>{l}</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>{n}편<span class="sub">옛 {n} · 새 0{" · " + by if by else ""}</span></td><td class="m">{goal}</td></tr>'
dr = ''.join(drow(l) for l in LV)
def wrow(l):
    w = WS[l]; goal = round(w['learn'] * PCT / 100); left = max(goal - w['upto'], 0); dn = f'문장 {len(L0S)}개' if l == 'L0' else f'{len(D[l])}편'; pl = '—' if l in ('L0', 'L4') else f'{len(D[l]) + GOAL[l][2]}편<span class="sub">옛 {len(D[l])} + 새 {GOAL[l][2]}</span>'
    if l == 'L4':
        return (f'<tr><th><span class="dot {col[l]}"></span>{l}</th><td>{dn}</td><td>{pl}</td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>—</td><td class="m"><span class="mv">{w["upto"]:,}개 · 목표 없음</span></td><td>—</td><td class="m">{meter(w["any"], w["learn"], col[l])}</td></tr>')
    return (f'<tr><th><span class="dot {col[l]}"></span>{l}</th><td>{dn}</td><td>{pl}</td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>{goal:,}</td><td class="m">{meter(w["upto"], goal, col[l])}</td><td>{left:,}</td><td class="m">{meter(w["any"], w["learn"], col[l])}</td></tr>')
wr = ''.join(wrow(l) for l in LV)
def eprow(x):
    a = x['cum']; sh = [a[0], a[1] - a[0], a[2] - a[1], a[3] - a[2], a[4] - a[3], 100 - a[4]]
    bar = ''.join(f'<span class="{col[k]}" style="width:{v:.1f}%" title="{k} {v:.0f}%"></span>' for k, v in zip(LV + ['밖'], sh) if v > 0)
    return f'<tr><th>{e(x["title"])}<span class="sub">{RN.get(x["region"], x["region"])} · {x["turns"]}줄 · 낱말 {x["n"]}개</span></th><td class="bw"><div class="sb">{bar}</div></td>' + ''.join(f'<td>{v:.0f}</td>' for v in sh) + '</tr>'
TH = '<thead><tr><th>편</th><th style="text-align:left">낱말이 속한 구간</th><th>L0</th><th>L1</th><th>L2</th><th>L3</th><th>L4</th><th>밖</th></tr></thead>'
secs = ''
for l in LV[1:]:
    x = D[l]
    if not x: secs += f'<details class="lv"><summary><span class="dot {col[l]}"></span><b>{l} 회화</b><span class="sm">0편</span></summary></details>'; continue
    if l != 'L4':
        rows = ''.join(eprow(r) for r in sorted(x, key=lambda z: -z['cum'][1]))
        secs += f'<details class="lv"{" open" if l == "L2" else ""}><summary><span class="dot {col[l]}"></span><b>{l} 회화</b><span class="sm">{len(x)}편</span></summary><div class="tw"><table class="ep">{TH}<tbody>{rows}</tbody></table></div></details>'; continue
    inner = ''
    for k, name in DK.items():
        y = [r for r in x if r['dom'] == k]
        if not y: continue
        rows = ''.join(eprow(r) for r in sorted(y, key=lambda z: -z['cum'][1]))
        inner += f'<details class="lv" style="margin-left:14px"><summary><b>{name}</b><span class="sm">{len(y)}편</span></summary><div class="tw"><table class="ep">{TH}<tbody>{rows}</tbody></table></div></details>'
    dsum = ' · '.join(f'{name} {sum(r["dom"] == k for r in x)}' for k, name in DK.items())
    secs += f'<details class="lv" open><summary><span class="dot {col[l]}"></span><b>{l} 회화</b><span class="sm">{len(x)}편 · {dsum}</span></summary>{inner}</details>'
legend = '<div class="leg">' + ''.join(f'<span><span class="dot {col[k]}"></span>{k if k != "밖" else "학습범위 밖"}</span>' for k in LV + ['밖']) + '</div>'
now = datetime.datetime.now().strftime('%Y년 %-m월 %-d일 %H:%M'); tot = len(eps)
near = {l: sum(1 for x in D['L4'] if x['cum'][i] >= 90) for i, l in enumerate(LV[1:4], 1)}
page = f'''<title>한국어 진행률</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+KR:wght@400;500;700;900&display=swap">
<style>
/* 배치: 레벨의 뜻과 회화 목표 표 → 레벨별 낱말 목표 표(막대) → 회화별 구간 낱말 띠(레벨별로 접음) */
:root{{--bg:#f6f8f7;--card:#fff;--fg:#17211e;--mut:#5d6b66;--line:#dbe3df;--c0:#d9363e;--c2:#b58a00;--c3:#1f8a6b;--c4:#7d8a94;--c5:#2f6fb5;--c6:#7a55b8;--kr:"Noto Sans KR",system-ui,sans-serif}}
@media (prefers-color-scheme:dark){{:root:not([data-theme="light"]){{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;color-scheme:dark}}}}
:root[data-theme="dark"]{{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;color-scheme:dark}}
body{{background:var(--bg);color:var(--fg);font-family:var(--kr);font-size:15px;line-height:1.65;padding-block:28px 56px;padding-left:max(16px,env(safe-area-inset-left,0px));padding-right:max(16px,env(safe-area-inset-right,0px))}}
main{{max-width:920px;margin:0 auto;display:flex;flex-direction:column;gap:28px}}
section{{display:flex;flex-direction:column;gap:12px;min-width:0}}
h1{{font-size:28px;font-weight:900;margin:0;text-wrap:balance}} h2{{font-size:18px;font-weight:700;margin:0}}
p{{margin:0;max-width:62ch}} .mut{{color:var(--mut)}}
.c0{{background:var(--c0)}}.c2{{background:var(--c2)}}.c3{{background:var(--c3)}}.c4{{background:var(--c4)}}.c5{{background:var(--c5)}}.c6{{background:var(--c6)}}
.dot{{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:7px}}
.tw{{overflow-x:auto}}
table{{border-collapse:collapse;width:100%;min-width:640px;font-variant-numeric:tabular-nums}}
th,td{{padding:8px 10px;border-bottom:1px solid var(--line);text-align:right;white-space:nowrap}}
thead th{{font-size:12px;color:var(--mut);font-weight:500;vertical-align:bottom;white-space:normal}}
tbody th,th:first-child{{text-align:left}} tbody th{{font-weight:700}}
.lv{{border-top:1px solid var(--line);padding:10px 0}}
summary{{cursor:pointer;display:flex;flex-wrap:wrap;align-items:center;gap:4px 10px;font-size:16px}}
summary:focus-visible{{outline:2px solid var(--c3);outline-offset:3px}}
.sm{{font-size:13px;color:var(--mut)}} .leg{{display:flex;flex-wrap:wrap;gap:4px 14px;font-size:13px}}
.mt{{display:inline-block;width:70px;height:8px;border-radius:4px;background:var(--line);overflow:hidden;vertical-align:middle;margin-right:6px}}.mt span{{display:block;height:100%}}.mv{{font-size:12px;color:var(--mut)}}td.m{{white-space:nowrap;text-align:left}}
.sb{{display:flex;height:12px;border-radius:3px;overflow:hidden;min-width:160px}}.sb span{{display:block;height:100%}}td.bw{{width:38%;min-width:170px}}table.ep th{{font-weight:500;white-space:normal;min-width:150px}}.sub{{display:block;font-size:11px;color:var(--mut);font-weight:400}}table.ep td{{font-size:12px;color:var(--mut)}}td.tx{{text-align:left;white-space:normal;min-width:120px}}
</style>
<main>
<header><h1>한국어 진행률</h1>
<p class="mut">{now} 기준입니다. 확정한 절벽구간 다섯 단계(L0 1~84위 · L1 ~417 · L2 ~1,350 · L3 ~1,754 · L4 ~2,503위, 형태소 단위)로 회화와 낱말이 어디까지 됐는지 정리했습니다. 회화는 지금 앱에 있는 {tot}편이고, 새로 쓴 편은 아직 없습니다.</p></header>
<section><h2>레벨의 뜻과 회화 목표</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th style="text-align:left">뜻</th><th style="text-align:left">형식</th><th>지금 있는 것</th><th style="text-align:left">새로 쓰는 회화 / 목표</th></tr></thead><tbody>{dr}</tbody></table></div>
<p class="mut">옛 회화 {tot}편을 절벽구간으로 다시 나눴습니다. L1~L3에는 쓸 만한 편만 남겼습니다. 그 레벨까지 낱말의 90% 이상을 알고, 그 레벨 밖 낱말이 4종류 이하이며, 그 구간 낱말을 L2는 3종류 이상, L3는 4종류 이상 쓰는 편입니다. 나머지 {len(D["L4"])}편은 L4에 두고 주제 다섯으로 나눴습니다. L4로 간 편 가운데 낱말 90% 기준만 보면 L1에 {near["L1"]}편, L2에 {near["L2"]}편, L3에 {near["L3"]}편이 들지만, 레벨 밖 낱말이 5종류 이상이라 빠졌습니다. 목표 편 수(L1 40 · L2 30 · L3 40)는 기준일 뿐입니다. L0 「자주 쓰는 문장」 {len(L0S)}개는 12월 2일에 써서 검수 없이 바로 앱에 넣었습니다(사용자 지시).</p></section>
<section><h2>레벨별 낱말 목표</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th>회화 편 수(지금)</th><th>회화 편 수(예정)</th><th>학습 낱말</th><th>제외</th><th>목표(95%)</th><th style="text-align:left">그 레벨까지 배우면서 만나는 낱말 / 목표</th><th>더 넣을 낱말</th><th style="text-align:left">전체 회화 어디에든 나오는 낱말</th></tr></thead><tbody>{wr}</tbody></table></div>
<p class="mut">「그 레벨까지 배우면서 만나는 낱말」은 이런 뜻입니다. 예를 들어 L2 줄은, L0 문장과 L1 · L2 회화를 모두 공부한 사람이 L2 학습 낱말 {WS["L2"]["learn"]:,}개 가운데 한 번이라도 본 낱말 수입니다. 목표는 학습 낱말의 95%이고, 「더 넣을 낱말」이 목표까지 남은 수입니다. 오른쪽 칸은 레벨과 상관없이 앱의 어느 회화에든 나오는 낱말 수입니다. L4는 주제별로 골라 배우는 단계라 낱말 목표를 두지 않습니다. 낱말은 형태소 단위라 조사와 어미도 한 낱말로 셉니다.</p></section>
<section><h2>회화별 절벽구간 낱말 커버율</h2>
<p class="mut">편마다 대사 낱말이 어느 구간에 속하는지 나눈 것입니다. 숫자는 %입니다. 「밖」은 2,503위 밖 낱말과 이름입니다.</p>{legend}
<div>{secs}</div></section>
</main>'''
open(os.path.join(sys.argv[2], 'progress.html'), 'w', encoding='utf-8').write(page)
json.dump({'eps': tot, 'l0': len(L0S), 'n': {l: len(D[l]) for l in LV}, 'region': {l: {r: sum(x['region'] == r for x in D[l]) for r in RN} for l in LV},
           'topic': {k: sum(x['dom'] == k for x in D['L4']) for k in DK}, 'ws': WS, 'near': near, 'goal': {l: GOAL[l][2] for l in LV}},
          open(os.path.join(sys.argv[2], 'prog.json'), 'w', encoding='utf-8'), ensure_ascii=False)
print({l: len(D[l]) for l in LV}); print({l: (WS[l]['learn'], WS[l]['ex'], WS[l]['upto'], WS[l]['any']) for l in LV}); print(near)
print({l: collections.Counter(x['region'] for x in D[l]) for l in LV[1:]})
