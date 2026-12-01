import json, html, sys
S = sys.argv[1]
d = json.load(open(S + '/ko_cliff.json', encoding='utf-8'))
C = {'L0A': 'c0', 'L0B': 'c1', 'L1': 'c2', 'L2': 'c3', 'L3': 'c5', 'L4': 'c6', 'L5': 'c7', 'L6': 'c8', 'L4 밖': 'c4', '그 밖': 'c4', '학습범위 밖': 'c4', '5,000위 밖': 'c4'}
n = lambda x: f'{x:,}'
cum = d['curve']; E = d['ends']; LIM = d['limit']; GX = min(LIM, 3000); LT = [x for x in range(500, GX + 1, 500)];  # 그래프 가로축은 3,000위까지만(사용자 12-01)
NE = len(d['episodes'] if isinstance(d['episodes'], list) else []) or d['episodes']

def chart(start, xmax, cuts, names, rebased, ticks):
    W, H, l, r, t, b = 720, 318, 44, 14, 40, 30
    base = cum[start - 1] if start else 0
    Y = lambda v: (v - base) / (100 - base) * 100 if rebased else v
    px = lambda k: l + (k - start) / (xmax - start) * (W - l - r)
    py = lambda v: t + (100 - v) / 100 * (H - t - b)
    o = [f'<svg viewBox="0 0 {W} {H}" role="img" aria-label="누적 커버율 그래프">']
    for g in (0, 20, 40, 60, 80, 100):
        o.append(f'<line class="g" x1="{l}" x2="{W-r}" y1="{py(g):.1f}" y2="{py(g):.1f}"/><text class="ax" x="{l-6}" y="{py(g)+4:.1f}" text-anchor="end">{g}%</text>')
    for tk in ticks:
        o.append(f'<text class="ax" x="{px(tk):.1f}" y="{H-8}" text-anchor="{"end" if tk == ticks[-1] else "start" if tk == ticks[0] else "middle"}">{n(tk)}위</text>')
    bounds = [start] + [c for c in cuts if c < xmax] + [xmax]
    step = max(1, (xmax - start) // 700)
    for i in range(len(bounds) - 1):
        a, z = bounds[i], bounds[i + 1]
        ks = sorted(set(list(range(max(a, 1), z + 1, step)) + [z]))
        pts = ' '.join(f'{px(k):.1f},{py(Y(cum[k-1])):.1f}' for k in ks)
        if a > start or start > 0: pts = f'{px(a):.1f},{py(Y(cum[a-1]) if a else 0):.1f} ' + pts
        elif a == 0: pts = f'{px(0):.1f},{py(0):.1f} ' + pts
        o.append(f'<polyline fill="none" stroke="var(--{C[names[i]]})" stroke-width="3" stroke-linejoin="round" points="{pts}"/>')
    for i, c in enumerate(c for c in cuts if c < xmax):
        x = px(c); y0 = t - 18 + (i % 2) * 13
        o.append(f'<line class="cut" x1="{x:.1f}" x2="{x:.1f}" y1="{y0 + 3}" y2="{H-b}"/><text class="ax" x="{max(x, l + 8):.1f}" y="{y0}" text-anchor="middle">{n(c)}</text>')
    o.append('</svg>')
    leg = ''.join(f'<span><span class="dot {C[x]}"></span>{x}</span>' for x in names[:len(bounds) - 1])
    return f'<div class="fig">{"".join(o)}<div class="leg">{leg}</div></div>'

def table(heads, rows):
    h = ''.join(f'<th{" class=grp" if x.startswith("|") else ""}>{x.lstrip("|")}</th>' for x in heads)
    b = ''
    for r in rows:
        b += f'<tr><th><span class="dot {C[r[0]]}"></span>{r[0]}</th>' + ''.join(f'<td{" class=grp" if str(x).startswith("|") else ""}>{str(x).lstrip("|")}</td>' for x in r[1:]) + '</tr>'
    return f'<div class="tw"><table><thead><tr>{h}</tr></thead><tbody>{b}</tbody></table></div>'

rg = lambda o: f"{n(o['from'])}~{n(o['to'])}위"
M = d['merged']
bars = '<div class="bars"><span class="lab">낱말 수</span><div class="bar">' + ''.join(f'<span class="{C[o["level"]]}" style="flex:{o["words"]}" title="{o["level"]} {n(o["words"])}개"></span>' for o in M) + '</div><span class="lab">덮는 몫</span><div class="bar">' + ''.join(f'<span class="{C[o["level"]]}" style="flex:{o["share"]}" title="{o["level"]} {o["share"]:.1f}%p"><b>{o["level"] if o["share"]>4 else ""}</b></span>' for o in M) + '</div></div>'
t_m = table(['구간', '빈도 순위', '낱말 수', f'{n(LIM)}어 안 누적', '전체 대사 누적', '낱말 100개당 %p', f'|지금 회화 {NE}편에서 아는 낱말(누적)', '통째로 읽히는 줄(누적)', '|회화에 나온 구간 낱말'],
            [[o['level'], rg(o), n(o['words']), f"{o['tcum']:.1f}%", f"{o['cum']:.1f}%", f"{o['per100']:.2f}", f"|{o['known']}%", f"{o['lines']}%", f"|{o['in_conv']}%"] for o in M])
g1, g2, g3 = d['g1'], d['g2'], d['g3']; c1, c2, c3 = d['cuts']['g1'], d['cuts']['g2'], d['cuts']['g3']
t1 = table(['구간', '빈도 순위', '낱말 수', f'{n(LIM)}어 안 누적', '전체 대사 누적', f'|지금 회화 {NE}편에서 아는 낱말(누적)', '통째로 읽히는 줄(누적)'],
           [[o['level'], rg(o), n(o['words']), f"{o['tcum']:.1f}%", f"{o['cum']:.1f}%", f"|{o['known']}%", f"{o['lines']}%"] for o in g1])
t2 = table(['구간', '빈도 순위', '낱말 수', '남은 낱말 기준 누적', '전체 대사 누적', '낱말 100개당 %p', f'|지금 회화 {NE}편에서 아는 낱말(누적)', '통째로 읽히는 줄(누적)'],
           [[o['level'], rg(o), n(o['words']), f"{o['rest_cum']}%", f"{o['cum']:.1f}%", f"{o['per100']:.2f}", f"|{o['known']}%", f"{o['lines']}%"] for o in g2])
t3 = table(['구간', '빈도 순위', '낱말 수', '남은 낱말 기준 누적', '전체 대사 누적', '낱말 100개당 %p', '등장 횟수(첫 → 끝)'],
           [[o['level'], rg(o), n(o['words']), f"{o['rest_cum']}%", f"{o['cum']:.1f}%", f"{o['per100']:.2f}", f"{n(o['c_first'])} → {n(o['c_last'])}"] for o in g3])
g4 = d['g4']; c4 = d['cuts']['g4']
t4 = table(['구간', '빈도 순위', '낱말 수', '남은 낱말 기준 누적', '전체 대사 누적', '낱말 100개당 %p', '등장 횟수(첫 → 끝)', f'|지금 회화 {NE}편에서 아는 낱말(누적)', '통째로 읽히는 줄(누적)'],
           [[o['level'], rg(o), n(o['words']), f"{(o['tcum'] - M[3]['tcum']) / (100 - M[3]['tcum']) * 100:.1f}%", f"{o['cum']:.1f}%", f"{o['per100']:.2f}", f"{n(o['c_first'])} → {n(o['c_last'])}", f"|{o['known']}%", f"{o['lines']}%"] for o in M[4:]])
RN = {'R0': '왕초보', 'R1': '초보', 'R2': '중급', 'R3': '고급'}
br = d['byreg']
t_r = '<div class="tw"><table><thead><tr><th>지금 단계</th><th>편 수</th>' + ''.join(f'<th>{x}까지</th>' for x in E) + '</tr></thead><tbody>' + ''.join(
    f'<tr><th>{RN[r]} ({r})</th><td>{v["n"]}</td>' + ''.join(f'<td>{k[0]}%</td>' for k in v['known']) + '</tr>' for r, v in br.items()) + '</tbody></table></div>'
LV = list(E) + ['5,000위 밖']
cnt = {r: {x: 0 for x in LV} for r in RN}
for p in d['place']:
    if p['level'] == 'L4 밖': p['level'] = '5,000위 밖'
    cnt[p['region']][p['level']] += 1
t_p = '<div class="tw"><table><thead><tr><th>지금 단계</th>' + ''.join(f'<th>{x}</th>' for x in LV) + '</tr></thead><tbody>' + ''.join(
    f'<tr><th>{RN[r]} ({r})</th>' + ''.join(f'<td>{cnt[r][x] or "·"}</td>' for x in LV) + '</tr>' for r in RN) + '<tr><th>합계</th>' + ''.join(f'<td>{sum(cnt[r][x] for r in RN)}</td>' for x in LV) + '</tr></tbody></table></div>'
pl = ''
for x in LV:
    es = sorted([p for p in d['place'] if p['level'] == x], key=lambda p: -p['pc'][2])
    if not es: continue
    pl += f'<details class="lv"><summary><span class="dot {C[x]}"></span><b>{x}</b><span class="sm">{len(es)}편</span></summary><ul class="tiles wide">' + ''.join(
        f'<li><span class="ep">{html.escape(p["title"])}</span><span class="rd">{RN[p["region"]]} · {p["island"]} · {p["pc"][2]}% / {p["pc"][3]}%</span></li>' for p in es) + '</ul></details>'
wl = ''.join(f'<details class="lv words" data-from="{o["from"]}" data-to="{o["to"]}"><summary><span class="dot {C[o["level"]]}"></span><b>{o["level"]}</b><span class="sm">{rg(o)} · {n(o["words"])}개</span></summary><ul class="tiles"></ul></details>' for o in M)
m = {o['level']: o for o in M}
WU = d['word_unit']; DR = d['dropped']
from collections import Counter, defaultdict
exc = defaultdict(lambda: defaultdict(list)); prev = 0
for o in M[:6]:
    for w in d['words'][o['from'] - 1:o['to']]:
        if w[4]: exc[w[4]][o['level']].append(w[0])
LS = [o['level'] for o in M[:6]]
nex = {l: sum(len(exc[r][l]) for r in exc) for l in LS}
t_x = '<div class="tw"><table><thead><tr><th>제외한 이유</th>' + ''.join(f'<th>{l}</th>' for l in LS) + '<th>합계</th><th class="grp" style="text-align:left">낱말</th></tr></thead><tbody>' + ''.join(
    f'<tr><th>{r}</th>' + ''.join(f'<td>{len(exc[r][l]) or "·"}</td>' for l in LS) + f'<td>{sum(len(exc[r][l]) for l in LS)}</td><td class="grp wl">' + ' · '.join(html.escape(x) for l in LS for x in exc[r][l]) + '</td></tr>' for r in sorted(exc, key=lambda r: -sum(len(v) for v in exc[r].values()))) + '<tr><th>합계</th>' + ''.join(f'<td>{nex[l]}</td>' for l in LS) + f'<td>{sum(nex.values())}</td><td class="grp"></td></tr></tbody></table></div>'
t_teach = '<div class="tw"><table><thead><tr><th>구간</th><th>빈도 순위</th><th>낱말 수</th><th>제외</th><th>가르칠 낱말</th></tr></thead><tbody>' + ''.join(
    f'<tr><th><span class="dot {C[o["level"]]}"></span>{o["level"]}</th><td>{rg(o)}</td><td>{n(o["words"])}</td><td>{nex[o["level"]]}</td><td>{n(o["words"] - nex[o["level"]])}</td></tr>' for o in M[:6]) + f'<tr><th>합계</th><td>1~{n(E["L4"])}위</td><td>{n(E["L4"])}</td><td>{sum(nex.values())}</td><td>{n(E["L4"] - sum(nex.values()))}</td></tr></tbody></table></div>'
rmv = defaultdict(list)
for w, r, c in d['removed']: rmv[r].append(w)
t_r2 = '<div class="tw"><table><thead><tr><th>빈도표에 넣지 않은 이유</th><th>낱말 수</th><th class="grp" style="text-align:left">낱말</th></tr></thead><tbody>' + ''.join(
    f'<tr><th>{r}</th><td>{len(v)}</td><td class="grp wl">' + ' · '.join(html.escape(x) for x in v) + '</td></tr>' for r, v in sorted(rmv.items(), key=lambda x: -len(x[1]))) + '</tbody></table></div>'
cmp_rows = [('한국어 · 형태소 · 5,000어', [63, 84, 417, 1350, 1754, 2352]),
            ('한국어 · 형태소 · 3,000어', [58, 77, 351, 1028, 1286, 1651]),
            ('한국어 · 형태소 · 표 전체(26,226종)', [70, 96, 552, 2240, 3153, 4804]),
            ('한국어 · 낱말 · 표 전체(' + n(WU['types']) + '종)', [r['to'] for r in WU['rows']]),
            ('일본어 · 형태소 · 표 전체(18,927종)', [48, 70, 599, 2625, 3606, 5217]),
            ('일본어 · 낱말 · 표 전체(18,801종)', [220, 316, 1663, 4762, 6031, 7952]),
            ('몽골어 · 형태소 · 표 전체(6,980종)', [31, 43, 289, 1122, 1507, 2126]),
            ('몽골어 · 낱말 · 표 전체(6,959종)', [75, 108, 588, 1704, 2156, 2846]),
            ('베트남어 · 음절 · 표 전체(5,534종)', [89, 115, 413, 983, 1195, 1528])]
t_c = '<div class="tw"><table><thead><tr><th>세는 단위와 표 길이</th>' + ''.join(f'<th>{x} 끝</th>' for x in E) + '<th class="grp">L2 낱말 수</th></tr></thead><tbody>' + ''.join(
    f'<tr><th>{a}</th>' + ''.join(f'<td>{n(v)}</td>' for v in b) + f'<td class="grp">{n(b[3]-b[2])}</td></tr>' for a, b in cmp_rows) + '</tbody></table></div>'
page = f'''<title>한국어 절벽구간</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+KR:wght@400;500;700;900&display=swap">
<style>
/* 배치: 위에 「낱말 수 대 커버율」 두 줄 막대로 절벽을 보여 주고, 구간 표, 그래프 세 개, 회화 배치, 구간별 낱말 타일 */
:root{{--bg:#f6f8f7;--card:#fff;--fg:#17211e;--mut:#5d6b66;--line:#dbe3df;
--c0:#d9363e;--c1:#e07a1c;--c2:#b58a00;--c3:#1f8a6b;--c4:#7d8a94;--c5:#2f6fb5;--c6:#7a55b8;--c7:#b5478f;--c8:#3d8fa3;
--kr:"Noto Sans KR",system-ui,sans-serif}}
@media (prefers-color-scheme:dark){{:root:not([data-theme="light"]){{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c1:#f09a4a;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;--c7:#e07fc0;--c8:#6cc3d6;color-scheme:dark}}}}
:root[data-theme="dark"]{{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c1:#f09a4a;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;--c7:#e07fc0;--c8:#6cc3d6;color-scheme:dark}}
body{{background:var(--bg);color:var(--fg);font-family:var(--kr);font-size:15px;line-height:1.65;padding-block:28px 56px;padding-left:max(16px,env(safe-area-inset-left,0px));padding-right:max(16px,env(safe-area-inset-right,0px))}}
main{{max-width:920px;margin:0 auto;display:flex;flex-direction:column;gap:28px}}
section{{display:flex;flex-direction:column;gap:12px;min-width:0}}
h1{{font-size:28px;font-weight:900;margin:0;text-wrap:balance}}
h2{{font-size:18px;font-weight:700;margin:0;text-wrap:balance}}
p{{margin:0;max-width:62ch}} .mut{{color:var(--mut)}}
.c0{{background:var(--c0)}}.c1{{background:var(--c1)}}.c2{{background:var(--c2)}}.c3{{background:var(--c3)}}.c4{{background:var(--c4)}}.c5{{background:var(--c5)}}.c6{{background:var(--c6)}}.c7{{background:var(--c7)}}.c8{{background:var(--c8)}}
.bars{{display:grid;grid-template-columns:auto 1fr;gap:10px 12px;align-items:center}}
.bars .lab{{font-size:13px;color:var(--mut);white-space:nowrap}}
.bar{{display:flex;height:34px;border-radius:6px;overflow:hidden;gap:2px;min-width:0}}
.bar span{{display:flex;align-items:center;justify-content:center;min-width:3px}}
.bar b{{color:#fff;font-size:12px;font-weight:700}}
.dot{{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:7px}}
.tw{{overflow-x:auto}}
table{{border-collapse:collapse;width:100%;min-width:640px;font-variant-numeric:tabular-nums}}
th,td{{padding:8px 10px;border-bottom:1px solid var(--line);text-align:right;white-space:nowrap}}
thead th{{font-size:12px;color:var(--mut);font-weight:500;vertical-align:bottom;white-space:normal}}
tbody th,th:first-child{{text-align:left}} tbody th{{font-weight:700}}
.grp{{border-left:1px solid var(--line)}}
.lv{{border-top:1px solid var(--line);padding:10px 0}}
summary{{cursor:pointer;display:flex;flex-wrap:wrap;align-items:center;gap:4px 10px;font-size:16px}}
summary:focus-visible{{outline:2px solid var(--c3);outline-offset:3px}}
.sm{{font-size:13px;color:var(--mut)}}
.tiles{{list-style:none;margin:12px 0 4px;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(104px,1fr));gap:8px}}
.tiles.wide{{grid-template-columns:repeat(auto-fill,minmax(170px,1fr))}}
.tiles li{{background:var(--card);border:1px solid var(--line);border-radius:6px;padding:7px 8px;display:flex;flex-direction:column;min-width:0}}
.rk{{font-size:10px;color:var(--mut);font-variant-numeric:tabular-nums}}
.w{{font-weight:700;font-size:17px;line-height:1.3;overflow-wrap:anywhere}} .ep{{font-size:14px;font-weight:500;overflow-wrap:anywhere}}
.wl{{white-space:normal;text-align:left;font-size:13px;min-width:260px}}
.tiles li.ex{{opacity:.55}} .why{{font-size:11px;color:var(--c0)}}
.rd{{font-size:12px;color:var(--mut);overflow-wrap:anywhere}} .en{{font-size:12px;overflow-wrap:anywhere}}
svg{{width:100%;height:auto;display:block}}.g{{stroke:var(--line);stroke-width:1}}.cut{{stroke:var(--fg);stroke-width:1;stroke-dasharray:3 3}}.ax{{fill:var(--mut);font-size:11px;font-family:var(--kr)}}
.leg{{display:flex;flex-wrap:wrap;gap:4px 14px;font-size:13px;margin:8px 0 0}}.fig{{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px}}
</style>
<main>
<header><h1>한국어 절벽구간</h1>
<p class="mut">한국어 대사에 나오는 말을 자주 쓰는 순서로 세우고, 앞에서 {n(LIM)}개까지만 잘라 그 합을 100%로 놓고 구간을 끊었습니다. 끊는 문턱은 베트남어에서 확정한 55 · 60 · 70 · 80% 그대로입니다. 낱말 단위는 형태소입니다. 조사와 어미도 한 낱말로 세고, 동사와 형용사는 기본형으로 묶습니다. 사람·땅 이름 {n(DR["names_types"])}종(등장의 {DR["names_share"]}%)과 5회차 미만에만 나온 말 {n(DR["rare_types"])}종({DR["rare_share"]}%)은 뺐습니다. {n(LIM)}위까지가 전체 대사의 {d["limit_cum"]:.1f}%를 덮습니다. 분석만 한 것이고 앱의 구간과 단원은 바꾸지 않았습니다.</p></header>
<section><h2>확정안 — L0A · L0B · L1 · L2 · L3 · L4</h2>
<p class="mut">끝 순위는 {" · ".join(n(v) for v in list(E.values())[:6])}위입니다. L4 끝({n(E["L4"])}위)까지가 학습 범위이고, 그 뒤 {n(E["L4"]+1)}위부터 {n(LIM)}위까지는 지우지 않고 「학습범위 밖」으로 둡니다. L0A · L0B는 {n(LIM)}어 합의 55 · 60% 직전, L1은 L0를 뺀 나머지의 55% 직전, L2 · L3은 L0 · L1을 뺀 나머지의 60 · 70% 직전, L4는 L0 · L1 · L2를 뺀 나머지의 55% 직전 자리입니다.</p>
{bars}{t_m}
<p class="mut">「{n(LIM)}어 안 누적」은 구간을 끊는 데 쓴 값이고, 「전체 대사 누적」은 그 순위까지 익혔을 때 실제 대사를 덮는 몫입니다. 오른쪽 세 칸은 지금 앱의 회화 {NE}편({n(d["turns"])}줄)을 같은 규칙으로 쪼개 잰 값입니다. L4 끝({n(E["L4"])}위)까지 익히면 회화 낱말의 {m["L4"]["known"]}%를 알고, 모르는 낱말 없이 읽히는 줄은 {m["L4"]["lines"]}%입니다.</p></section>
<section><h2>가르치지 않을 낱말 — 지우지 않고 이유를 붙임</h2>
<p class="mut">학습 범위 {n(E["L4"])}개 가운데 {sum(nex.values())}개는 가르치지 않을 말로 보고 이유를 붙였습니다. 순위와 구간은 그대로 두었고, 아래 구간별 낱말 목록에서도 흐리게 표시되어 남아 있습니다. 판정은 1차로 한 것이라 검토가 필요합니다.</p>
{t_teach}{t_x}
<p class="mut">아래는 빈도표를 만들 때 처음부터 넣지 않은 말 가운데 {n(E["L4"])}위 낱말보다 자주 나온 것입니다. 순위를 매기지 않았고 구간 계산에도 들어가지 않았습니다.</p>
{t_r2}</section>
<section><h2>세는 단위와 표 길이에 따라 달라지는 값</h2>
<p class="mut">확정안을 정하기 전에 견준 값입니다. 여기서는 L2 · L3 · L4를 「L0 · L1을 뺀 나머지의 60 · 70 · 80%」로 끊었습니다. 같은 방법이라도 무엇을 한 낱말로 세는지, 빈도표를 어디까지 쓰는지에 따라 끝 순위가 크게 달라집니다. 형태소 단위는 조사·어미가 앞쪽을 채워 구간이 짧고, 조사·어미를 세지 않는 낱말 단위는 더 깁니다. 표를 끝까지 쓰면 드문 낱말의 긴 꼬리가 분모에 들어가 L2부터 수천 위가 됩니다. 일본어와 몽골어 값은 각 세션이 낸 것입니다. 몽골어는 말뭉치가 작아(자막 34편) 표 전체가 7,000종쯤입니다.</p>
{t_c}</section>
<section><h2>L0 포함 — {n(LIM)}어 전체로 끊기</h2>
<p class="mut">아래 그래프 네 개는 가로축을 3,000위까지만 그렸습니다. 구간은 {n(LIM)}어 합을 100%로 놓고 끊은 값 그대로라, 3,000위에서 곡선이 100%에 닿지 않습니다.</p>
{chart(0, GX, c1, ['L0A','L0B','L1','L2','L3'], False, [1] + LT)}
<p class="mut">{n(LIM)}어 합의 55 · 60 · 70 · 80%에 닿기 직전 자리가 {" · ".join(n(x) for x in c1)}위입니다. 앞의 두 구간(1~{n(E["L0B"])}위)이 L0A · L0B입니다. 지금 앱의 구간 끝(75 · 104 · 215 · 521위)은 전체 대사를 100%로 놓고 이름을 빼지 않은 값이라 다릅니다.</p>
{t1}</section>
<section><h2>L0 제외 — {n(E["L0B"]+1)}위부터 남은 낱말로 다시 끊기</h2>
{chart(E["L0B"], GX, c2, ['L1','L2','L3','L4','L4 밖'], True, [E["L0B"]+1] + LT)}
<p class="mut">L0(1~{n(E["L0B"])}위)가 덮는 {m["L0B"]["tcum"]:.0f}%를 빼고, 남은 {100-m["L0B"]["tcum"]:.0f}%를 100%로 놓고 같은 기준으로 끊었습니다. 끊는 자리는 {" · ".join(n(x) for x in c2)}위입니다. 첫 자리 {n(c2[0])}위가 L1 끝입니다.</p>
{t2}</section>
<section><h2>L0 · L1 제외 — {n(E["L1"]+1)}위부터 남은 낱말로 다시 끊기</h2>
{chart(E["L1"], GX, c3, ['L2','L3','L4','L5','그 밖'], True, [E["L1"]+1] + [x for x in LT if x > E["L1"] + 300])}
<p class="mut">L0와 L1이 덮는 {m["L1"]["tcum"]:.0f}%를 빼고, 남은 {100-m["L1"]["tcum"]:.0f}%를 100%로 놓고 끊었습니다. 끊는 자리는 {" · ".join(n(x) for x in c3)}위입니다. 둘째 자리 {n(c3[1])}위가 확정안의 L2 끝, 셋째 자리 {n(c3[2])}위가 L3 끝입니다.</p>
{t3}</section>
<section><h2>L2 뒤 — {n(E["L2"]+1)}위부터 L3 · L4 · 학습범위 밖</h2>
{chart(E["L2"], GX, [E["L3"], E["L4"]], ['L3','L4','학습범위 밖'], True, [E["L2"]+1] + [x for x in LT if x > E["L2"] + 300])}
<p class="mut">L0 · L1 · L2(1~{n(E["L2"])}위)가 덮는 {m["L2"]["tcum"]:.0f}%를 빼고, 남은 {100-m["L2"]["tcum"]:.0f}%를 100%로 놓은 그래프입니다. {n(E["L3"])}위에서 L3이 끝나고, {n(E["L4"])}위에서 L4와 학습 범위가 끝납니다. 이 구간의 곡선은 거의 곧은 선이고, 낱말 100개당 오르는 몫은 L3 {m["L3"]["per100"]:.2f} · L4 {m["L4"]["per100"]:.2f} · 학습범위 밖 {m["학습범위 밖"]["per100"]:.2f}%p입니다.</p>
{t4}</section>
<section><h2>지금 회화가 구간 낱말로 읽히는 정도</h2>
<p class="mut">지금 단계별로, 그 구간 끝까지 익혔을 때 회화 낱말의 몇 %를 아는지입니다. 왕초보부터 고급까지 값이 거의 같습니다. 지금 단계는 문장 길이와 상황으로 나눈 것이고, 낱말 빈도로는 나뉘어 있지 않습니다.</p>
{t_r}</section>
<section><h2>회화 배치 — 지금 {NE}편을 구간에 놓기</h2>
<p class="mut">편마다 「그 구간까지 익히면 대사 낱말의 몇 %를 아는가」를 재어, 90%를 처음 넘는 구간에 놓았습니다. 「학습범위 밖」은 L4 뒤 낱말까지 익혀야 90%가 되는 편이고, {n(LIM)}위까지 익혀도 90%가 안 되는 편은 「{n(LIM)}위 밖」입니다. 아래 목록의 숫자는 L1까지 / L2까지 익혔을 때 아는 낱말 비율입니다. 실제로 옮긴 것은 없습니다.</p>
{t_p}{pl}</section>
<section><h2>구간별 낱말 (합친 안 기준)</h2>
<p class="mut">순위 · 낱말 · 로마자 · 품사 순서이고, 영어 뜻은 앱 단어장에 있는 낱말에만 붙습니다. 이름을 빼고 다시 센 순위라 앱 단어표의 순위와 조금 다릅니다. 가르치지 않을 말은 흐리게 두고 「제외 — 이유」를 붙였습니다. 구간을 누르면 펼쳐집니다.</p>
{wl}<p class="mut" id="werr" hidden>낱말 목록을 불러오지 못했습니다. 페이지를 새로 고쳐 주세요.</p></section>
</main>
<script>
const POS={{NNG:'명사',NNP:'고유명사',NNB:'의존명사',NP:'대명사',NR:'수사',VV:'동사',VA:'형용사',VX:'보조용언',VCP:'지정사',VCN:'지정사',MM:'관형사',MAG:'부사',MAJ:'접속부사',IC:'감탄사',XR:'어근',XSN:'접미사',XSV:'접미사',XSA:'접미사',XSM:'접미사',XPN:'접두사'}};
const pos=t=>POS[t]||(t[0]==='J'?'조사':t[0]==='E'?'어미':t);
let W=null;
const load=()=>W||(W=fetch('words.json').then(r=>{{if(!r.ok)throw 0;return r.json()}}));
document.querySelectorAll('details.words').forEach(el=>el.addEventListener('toggle',()=>{{
  const ul=el.querySelector('ul'); if(!el.open||ul.childElementCount)return;
  load().then(w=>{{const f=+el.dataset.from,t=+el.dataset.to,fr=document.createDocumentFragment();
    for(let i=f;i<=t;i++){{const x=w[i-1],li=document.createElement('li');
      if(x[4])li.className='ex';
      for(const [c,v] of [['rk',i.toLocaleString()],['w',x[0]],['rd',x[2]+' · '+pos(x[1])],['en',x[3]],['why',x[4]?'제외 — '+x[4]:'']]){{if(!v)continue;const s=document.createElement('span');s.className=c;s.textContent=v;li.appendChild(s)}}
      fr.appendChild(li)}}
    ul.appendChild(fr)}}).catch(()=>{{W=null;document.getElementById('werr').hidden=false}});
}}));
</script>
'''
open(S + '/page/ko-cliff.html', 'w', encoding='utf-8').write(page)
with open(S + '/page/words.json', 'w', encoding='utf-8') as fo:
    fo.write('[\n' + ',\n'.join(json.dumps(w, ensure_ascii=False) for w in d['words']) + '\n]\n')
print(len(page))
