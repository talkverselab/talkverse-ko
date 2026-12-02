#!/usr/bin/env python3
"""「한국어 절벽구간과 진행률」 한 페이지 — 베트남어 페이지와 같은 틀(uk 공지 2026-12-02 「베트남어와 똑같은 형식으로」, 본보기 ~/talkverse/_shared/cliff_progress_sample_vi.html).
  python3 tools/review/page_ko.py <ko_cliff.json(cliff_levels_ko.py)> <prog.json(progress_ko.py)> <출력 폴더>   → index.html · words.json
차례: ① 레벨의 뜻과 회화 목표 ② 레벨별 낱말 목표 ③ 구간 표·구간별 특징·끊는 법 ④ 그래프 3개(가로 3,000위까지) ⑤ 낱말 목록 + 한국어에만 있는 것(넷째 그래프·제외 이유·빈도표 만든 방법)."""
import datetime, html, json, os, sys
from collections import defaultdict
d = json.load(open(sys.argv[1], encoding='utf-8')); P = json.load(open(sys.argv[2], encoding='utf-8')); OUT = sys.argv[3]
e = html.escape; n = lambda x: f'{x:,}'
E = d['ends']; M = d['merged']; LIM = d['limit']; tc = d['curve']; DR = d['dropped']; W = d['words']
BAND = [o['level'] for o in M]           # L0A L0B L1 L2 L3 L4 학습범위 밖
C = {'L0A': 'c0', 'L0B': 'c1', 'L0': 'c0', 'L1': 'c2', 'L2': 'c3', 'L3': 'c5', 'L4': 'c6', '학습범위 밖': 'c4', '그 뒤': 'c4'}
LV = ['L0', 'L1', 'L2', 'L3', 'L4']; END = E['L4']; m = {o['level']: o for o in M}
GOALT = {'L0': ('화자들이 가장 많이 쓰는 문장', '자주 쓰는 문장'), 'L1': ('챗으로 갈 수 있는 교두보', '짧은 채팅(8줄)'), 'L2': ('친구를 만들 수 있는 교두보', '연애 위주의 긴 채팅·대화(8~12줄)'),
         'L3': ('일상 회화 가능', '장면 회화(12~16줄)'), 'L4': ('원하는 분야의 이야기 가능', '다섯 주제로 나눔')}
RN = {'R0': '왕초보', 'R1': '초보', 'R2': '중급', 'R3': '고급'}; DK = {'travel': '여행', 'life': '생활', 'love': '연애', 'friends': '친구·문화', 'work': '일·공부'}
meter = lambda a, b, c: f'<div class="mt"><span class="{c}" style="width:{(a / b * 100 if b else 0):.0f}%"></span></div><span class="mv">{a:,}/{b:,} · {(a / b * 100 if b else 0):.0f}%</span>'

# ① 레벨의 뜻과 회화 목표
def drow(l):
    g = GOALT[l]; k = P['n'][l]; goal = P['goal'][l]
    if l == 'L0': return f'<tr><th><span class="dot {C[l]}"></span>L0</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>문장 {P["l0"]}개</td><td class="m">—</td><td class="tx">녹음 만드는 중 · 그 전에는 기기 음성</td></tr>'
    extra = ' · '.join(f'{DK[t]} {v}' for t, v in P['topic'].items()) if l == 'L4' else ''
    return (f'<tr><th><span class="dot {C[l]}"></span>{l}</th><td class="tx">{g[0]}</td><td class="tx">{g[1]}</td><td>{k}편<span class="sub">옛 {k} · 새 0</span></td>'
            f'<td class="m">{meter(0, goal, C[l]) if goal else "—"}</td><td class="tx">모든 편에 녹음{"<span class=sub>" + extra + "</span>" if extra else ""}</td></tr>')
dr = ''.join(drow(l) for l in LV)
# ② 레벨별 낱말 목표
def wrow(l):
    w = P['ws'][l]; goal = round(w['learn'] * 95 / 100); left = max(goal - w['upto'], 0); k = P['n'][l]; g = P['goal'][l]
    dn = f'문장 {P["l0"]}개' if l == 'L0' else f'{k}편'; pl = dn if l in ('L0', 'L4') else f'{k + g}편<span class="sub">옛 {k} + 새 {g}</span>'
    if l == 'L4':
        return f'<tr><th><span class="dot {C[l]}"></span>{l}</th><td>{dn}</td><td>{pl}</td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>—</td><td class="m"><span class="mv">{w["upto"]:,}개 · 목표 없음</span></td><td>—</td><td class="m">{meter(w["any"], w["learn"], C[l])}</td></tr>'
    return f'<tr><th><span class="dot {C[l]}"></span>{l}</th><td>{dn}</td><td>{pl}</td><td>{w["learn"]:,}</td><td>{w["ex"]}</td><td>{goal:,}</td><td class="m">{meter(w["upto"], goal, C[l])}</td><td>{left:,}</td><td class="m">{meter(w["any"], w["learn"], C[l])}</td></tr>'
wr = ''.join(wrow(l) for l in LV)
# ③ 구간 표
rg = lambda o: f"{n(o['from'])}~{n(o['to'])}위"
bars = ('<div class="bars" style="margin-top:6px"><span class="lab">낱말 수</span><div class="bar">' + ''.join(f'<span class="{C[o["level"]]}" style="flex:{o["words"]}" title="{o["level"]}"></span>' for o in M[:6])
        + '</div><span class="lab">덮는 몫</span><div class="bar">' + ''.join(f'<span class="{C[o["level"]]}" style="flex:{o["share"]:.1f}" title="{o["level"]}"><b>{o["level"] if o["share"] > 3 else ""}</b></span>' for o in M[:6])
        + f'<span class="rest" style="flex:{100 - m["L4"]["cum"]:.1f}"></span></div></div>')
trow = lambda o: (f'<tr><th><span class="dot {C[o["level"]]}"></span>{o["level"]}</th><td>{rg(o)}</td><td>{n(o["words"])}</td><td>{o["share"]:.1f}%p</td><td>{o["cum"]:.1f}%</td><td>{o["per100"]:.1f}</td><td class="grp">{o["known"]}%</td></tr>')
tt = ''.join(trow(o) for o in M)
FEAT = [('L0A', '말의 뼈대', f'조사와 어미, 「하다 · 있다 · 되다 · 가다」 같은 가장 기본 동사, 「나 · 너 · 저 · 뭐」. 63개 가운데 절반이 조사·어미입니다. 낱말 하나가 {n(m["L0A"]["c_first"])}~{n(m["L0A"]["c_last"])}번 나옵니다.', '이 · 가 · 을 · 는 · 에 · 어요 · 었 · 고 · 하다 · 있다 · 뭐 · 왜 · 안'),
        ('L0B', '뼈대 마무리', '높임 어미와 말을 잇는 어미, 「지금 · 여기 · 진짜 · 좋다」. 여기까지가 「자주 쓰는 문장」으로 배우는 범위입니다.', '세요 · 죠 · ᆫ데 · 어야 · 라고 · 다고 · 한테 · 잘 · 지금 · 여기 · 좋다'),
        ('L1', '기본 동사·형용사', f'날마다 하는 동작, 가족·호칭, 때와 곳을 묻는 말, 기분을 말하는 낱말. 말을 잇는 어미도 이어집니다. {n(m["L1"]["c_first"])}~{n(m["L1"]["c_last"])}번.', '먹다 · 모르다 · 만나다 · 찾다 · 엄마 · 친구 · 오늘 · 어디 · 누구 · 괜찮다 · 니까 · 지만'),
        ('L2', '생활 낱말', f'집·학교·회사·병원, 약속과 결혼, 사람 사이를 말하는 낱말. 드라마 대사라 경찰·검사·변호사 같은 낱말도 많습니다. {n(m["L2"]["c_first"])}~{n(m["L2"]["c_last"])}번.', '회사 · 학교 · 병원 · 약속 · 가족 · 선물 · 영화 · 커피 · 배우다 · 헤어지다 · 경찰'),
        ('L3', '장면 낱말', f'일터와 사회, 성격과 생각을 말하는 낱말, 장면마다 다른 물건 이름. {n(m["L3"]["c_first"])}~{n(m["L3"]["c_last"])}번이라 순위 차이가 작습니다.', '사무실 · 은행 · 편지 · 버스 · 실력 · 외롭다 · 아쉽다 · 부럽다 · 퇴근하다 · 기억나다'),
        ('L4', '분야 낱말', f'여행·음식·학교·일 같은 분야에 들어가야 쓰는 낱말. {n(m["L4"]["c_first"])}~{n(m["L4"]["c_last"])}번이라 순위가 우연에 가깝습니다.', '휴가 · 김치 · 공항 · 우산 · 역사 · 신문 · 열쇠 · 거울 · 냉장고 · 계란 · 야구')]
ft = ''.join(f'<tr><th><span class="dot {C[a]}"></span>{a}</th><td class="tx"><b>{b}</b></td><td class="tx">{c}</td><td class="tx">{x}</td></tr>' for a, b, c, x in FEAT)

# ④ 그래프(베트남어 페이지와 같은 모양: 구간별로 채운 넓이 + 끊는 자리 점선 + 곡선)
GX = 3000
def chart(label, start, segs, ticks):
    Wd, H, l, r, t, b = 720, 300, 44, 14, 16, 34
    base = tc[start - 1] if start else 0
    Y = lambda k: (tc[k - 1] - base) / (100 - base) * 100 if k else 0
    px = lambda k: l + (k - start) / (GX - start) * (Wd - l - r); py = lambda v: t + (100 - v) / 100 * (H - t - b)
    o = [f'<svg viewBox="0 0 {Wd} {H}" role="img" aria-label="{label}">']
    for g in (0, 20, 40, 60, 80, 100): o.append(f'<line x1="{l}" x2="{Wd-r}" y1="{py(g):.1f}" y2="{py(g):.1f}" class="g"/><text x="{l-6}" y="{py(g)+4:.1f}" class="ax" text-anchor="end">{g}%</text>')
    a = start; step = max(1, (GX - start) // 600); labs = []; lastx = -999; lasty = 0
    for name, end in segs:
        z = min(end, GX); ks = sorted(set(list(range(max(a, 1), z + 1, step)) + [z]))
        pts = [f'{px(a):.1f},{py(0):.1f}', f'{px(a):.1f},{py(Y(a) if a > start else 0):.1f}'] + [f'{px(k):.1f},{py(Y(k)):.1f}' for k in ks] + [f'{px(z):.1f},{py(0):.1f}']
        o.append(f'<polygon points="{" ".join(pts)}" fill="var(--{C[name]})" opacity=".8"/>')
        if end < GX:
            x = px(end); ly = py(Y(end)) - 6
            if x - lastx < 90 and abs(ly - lasty) < 14: ly = lasty - 14      # 가까운 선의 글자는 위로 올려 겹치지 않게
            lastx, lasty = x, ly
            labs.append(f'<line x1="{x:.1f}" x2="{x:.1f}" y1="{py(Y(end)):.1f}" y2="{py(0):.1f}" class="cut"/><text x="{x + 6:.1f}" y="{ly:.1f}" class="ax lb" text-anchor="{"start" if x < Wd - 150 else "end"}">{n(end)}위 · {Y(end):.0f}%</text>')
        a = z
    ks = sorted(set(list(range(max(start, 1), GX + 1, step)) + [GX]))
    o.append(f'<polyline points="{px(start):.1f},{py(0):.1f} ' + ' '.join(f'{px(k):.1f},{py(Y(k)):.1f}' for k in ks) + '" fill="none" stroke="var(--fg)" stroke-width="1.6"/>')
    o += labs   # 선과 글자는 넓이 위에 그린다
    for i, tk in enumerate(ticks): o.append(f'<text x="{px(tk):.1f}" y="{H-12}" class="ax" text-anchor="{"start" if i == 0 else "end" if tk == GX else "middle"}">{n(tk)}위</text>')
    leg = ''.join(f'<span><span class="dot {C[x]}"></span>{x}</span>' for x, _ in segs)
    return f'<div class="fig">{"".join(o)}</svg><div class="leg">{leg}</div></div>'
g1 = chart('L0 포함', 0, [('L0A', E['L0A']), ('L0B', E['L0B']), ('그 뒤', LIM)], [1, 500, 1000, 1500, 2000, 2500, 3000])
g2 = chart('L0 제외', E['L0B'], [('L1', E['L1']), ('그 뒤', LIM)], [E['L0B'] + 1, 500, 1000, 1500, 2000, 2500, 3000])
g3 = chart('L0·L1 제외', E['L1'], [('L2', E['L2']), ('L3', E['L3']), ('L4', E['L4']), ('학습범위 밖', LIM)], [E['L1'] + 1, 1000, 1500, 2000, 2500, 3000])
g4 = chart('L2 뒤', E['L2'], [('L3', E['L3']), ('L4', E['L4']), ('학습범위 밖', LIM)], [E['L2'] + 1, 2000, 2500, 3000])

# ⑤ 낱말 목록(낱말은 words.json 에서 펼칠 때 읽는다)
nex = {o['level']: sum(1 for w in W[o['from'] - 1:o['to']] if w[4]) for o in M[:6]}
def lrow(o):
    if o['level'] == '학습범위 밖': sm = f'{n(o["from"])}위~ · {n(o["words"])}개 · 지우지 않고 둠'
    else: sm = f'{rg(o)} · 학습 {n(o["words"] - nex[o["level"]])}개' + (f' · 제외 {nex[o["level"]]}개' if nex[o['level']] else '')
    return f'<details class="lv words" data-from="{o["from"]}" data-to="{o["to"]}"><summary><span class="dot {C[o["level"]]}"></span><b>{o["level"]}</b><span class="sm">{sm}</span></summary><ul class="tiles"></ul></details>'
wl = ''.join(lrow(o) for o in M)
exc = defaultdict(lambda: defaultdict(list))
for o in M[:6]:
    for w in W[o['from'] - 1:o['to']]:
        if w[4]: exc[w[4]][o['level']].append(w[0])
LS = BAND[:6]
t_x = ('<div class="tw"><table><thead><tr><th>제외한 이유</th>' + ''.join(f'<th>{x}</th>' for x in LS) + '<th>합계</th><th class="grp" style="text-align:left">낱말</th></tr></thead><tbody>' + ''.join(
    f'<tr><th>{r}</th>' + ''.join(f'<td>{len(exc[r][x]) or "·"}</td>' for x in LS) + f'<td>{sum(len(exc[r][x]) for x in LS)}</td><td class="grp wl">' + ' · '.join(e(x) for l_ in LS for x in exc[r][l_]) + '</td></tr>'
    for r in sorted(exc, key=lambda r: -sum(len(v) for v in exc[r].values()))) + '</tbody></table></div>')
rmv = defaultdict(list)
for w, r, c in d['removed']: rmv[r].append(w)
t_r = ('<div class="tw"><table><thead><tr><th>빈도표에 넣지 않은 이유</th><th>낱말 수</th><th class="grp" style="text-align:left">낱말</th></tr></thead><tbody>' + ''.join(
    f'<tr><th>{r}</th><td>{len(v)}</td><td class="grp wl">' + ' · '.join(e(x) for x in v) + '</td></tr>' for r, v in sorted(rmv.items(), key=lambda x: -len(x[1]))) + '</tbody></table></div>')
# 새 회화 리뷰 진행(uk 공지 2026-12-02 저녁) — 리뷰 페이지가 생기면 REVIEW 에 (레벨, 이름, 주소)를 넣는다
REVIEW = []   # 예: [('L1', 'L1 새 회화 리뷰 1', 'https://claude.ai/artifact/…')]
DONE = {'L1': (0, 0), 'L2': (0, 0), 'L3': (0, 0)}   # 레벨 → (사용자 리뷰를 마친 편, 앱에 넣은 편)
def rvrow(l):
    w = 0; g = P['goal'][l]; r, a = DONE[l]
    links = ' · '.join(f'<a href="{u}">{e(t)}</a>' for ll, t, u in REVIEW if ll == l) or f'리뷰 페이지 없음 — 초안 {w}편'
    return f'<tr><th><span class="dot {C[l]}"></span>{l}</th><td class="m">{meter(w, g, C[l])}</td><td>{r}편</td><td>{a}편</td><td class="tx">{links}</td></tr>'
rv = (f'<tr><th><span class="dot {C["L0"]}"></span>L0</th><td class="m"><span class="mv">문장 {P["l0"]}개</span></td><td>—</td><td>{P["l0"]}문장</td><td class="tx">리뷰 없이 바로 게시(사용자 12-02) — 리뷰 페이지 없음</td></tr>'
      + ''.join(rvrow(l) for l in ('L1', 'L2', 'L3')))
now = datetime.datetime.now().strftime('%Y년 %-m월 %-d일 %H:%M'); kept = sum(P['n'][l] for l in ('L1', 'L2', 'L3')); totex = sum(nex.values())
page = f'''<title>한국어 절벽구간과 진행률</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Noto+Sans+KR:wght@400;500;700;900&display=swap">
<style>
/* 배치(베트남어 페이지와 같은 틀): 진행률 표 둘 → 절벽구간(막대·구간 표·구간별 특징) → 그래프 → 구간별 낱말 타일 */
:root{{--bg:#f6f8f7;--card:#fff;--fg:#17211e;--mut:#5d6b66;--line:#dbe3df;
--c0:#d9363e;--c1:#e07a1c;--c2:#b58a00;--c3:#1f8a6b;--c4:#7d8a94;--c5:#2f6fb5;--c6:#7a55b8;--rest:#cfd6d3;
--kr:"Noto Sans KR",system-ui,sans-serif}}
@media (prefers-color-scheme:dark){{:root:not([data-theme="light"]){{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c1:#f09a4a;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;--rest:#3a4541;color-scheme:dark}}}}
:root[data-theme="dark"]{{--bg:#121816;--card:#1b2320;--fg:#e9efec;--mut:#9aa9a3;--line:#2c3733;--c0:#f0646b;--c1:#f09a4a;--c2:#d9b23a;--c3:#4fc3a0;--c4:#93a1ab;--c5:#6aa5e6;--c6:#ab8be6;--rest:#3a4541;color-scheme:dark}}
body{{background:var(--bg);color:var(--fg);font-family:var(--kr);font-size:15px;line-height:1.65;padding-block:28px 56px;padding-left:max(16px,env(safe-area-inset-left,0px));padding-right:max(16px,env(safe-area-inset-right,0px))}}
main{{max-width:920px;margin:0 auto;display:flex;flex-direction:column;gap:28px}}
section{{min-width:0}}
h1{{font-size:28px;font-weight:900;margin:0;text-wrap:balance}}
h2{{font-size:18px;font-weight:700;margin:0 0 10px}}
p{{margin:0;max-width:62ch}} .mut{{color:var(--mut)}}
.c0{{background:var(--c0)}}.c1{{background:var(--c1)}}.c2{{background:var(--c2)}}.c3{{background:var(--c3)}}.c4{{background:var(--c4)}}.c5{{background:var(--c5)}}.c6{{background:var(--c6)}}.rest{{background:var(--rest)}}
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
.tiles li{{background:var(--card);border:1px solid var(--line);border-radius:6px;padding:7px 8px;display:flex;flex-direction:column;min-width:0}}
.tiles li.ex{{opacity:.55}} .why{{font-size:11px;color:var(--c0)}}
.rk{{font-size:10px;color:var(--mut);font-variant-numeric:tabular-nums}}
.w{{font-weight:700;font-size:17px;line-height:1.3;overflow-wrap:anywhere}}
.rd{{font-size:12px;color:var(--mut);overflow-wrap:anywhere}} .en{{font-size:12px;overflow-wrap:anywhere}}
svg{{width:100%;height:auto;display:block}}.g{{stroke:var(--line);stroke-width:1}}.cut{{stroke:var(--fg);stroke-width:1;stroke-dasharray:3 3}}.ax{{fill:var(--mut);font-size:11px;font-family:var(--kr)}}.lb{{fill:var(--fg);font-weight:700;paint-order:stroke;stroke:var(--card);stroke-width:3px;stroke-linejoin:round}}.leg{{display:flex;flex-wrap:wrap;gap:4px 14px;font-size:13px;margin:8px 0 0}}.fig{{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px}}
.mt{{display:inline-block;width:70px;height:8px;border-radius:4px;background:var(--line);overflow:hidden;vertical-align:middle;margin-right:6px}}.mt span{{display:block;height:100%;max-width:100%}}.mv{{font-size:12px;color:var(--mut)}}td.m{{white-space:nowrap;text-align:left}}
.sub{{display:block;font-size:11px;color:var(--mut);font-weight:400}}td.tx{{text-align:left;white-space:normal;min-width:120px}}.wl{{white-space:normal;text-align:left;font-size:13px;min-width:260px}}
</style>
<main>
<header><h1>한국어 절벽구간과 진행률</h1>
<p class="mut">{now} 기준입니다. 확정한 절벽구간 다섯 단계(L0 1~{n(E["L0B"])}위 · L1 ~{n(E["L1"])} · L2 ~{n(E["L2"])} · L3 ~{n(E["L3"])} · L4 ~{n(E["L4"])}위, 형태소 단위)로 회화와 낱말이 어디까지 됐는지 정리했고, 아래쪽에 구간을 끊은 방법과 그래프, 낱말 목록을 붙였습니다. 회화는 {P["eps"]}편입니다.</p></header>
<section><h2>레벨의 뜻과 회화 목표</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th style="text-align:left">뜻</th><th style="text-align:left">형식</th><th>지금 있는 것</th><th style="text-align:left">새로 쓰는 회화 / 목표</th><th style="text-align:left">음성</th></tr></thead><tbody>{dr}</tbody></table></div>
<p class="mut" style="margin-top:10px">옛 회화 {P["eps"]}편은 장면(여행·생활·연애 등)을 먼저 정하고 쓴 것이라 대부분 L4에 두고 주제별로 나눴습니다. 그중 쓸 만한 {kept}편만 L1~L3에 남겼습니다. 낱말의 90% 이상을 알고 그 레벨 밖 낱말이 4종류 이하이면서, 그 레벨 구간의 낱말을 L2는 3종류 이상, L3는 4종류 이상 쓰는 편입니다. L1~L3의 나머지는 절벽구간 낱말에 맞춰 새로 씁니다. 「새로 쓰는 회화 / 목표」는 절벽구간 낱말에 맞춰 새로 쓴 편 수와 목표 편 수이고, 아직 새로 쓴 편은 없습니다. 목표 편 수(L1 40 · L2 30 · L3 40)는 기준일 뿐이라 조금 적거나 많아도 됩니다. L0 문장 {P["l0"]}개는 12월 2일에 써서 바로 앱에 넣었습니다.</p></section>
<section><h2>레벨별 낱말 목표</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th>회화 편 수(지금)</th><th>회화 편 수(예정)</th><th>학습 낱말</th><th>제외</th><th>목표(95%)</th><th style="text-align:left">그 레벨까지 배우면서 만나는 낱말 / 목표</th><th>더 넣을 낱말</th><th style="text-align:left">전체 회화 어디에든 나오는 낱말</th></tr></thead><tbody>{wr}</tbody></table></div>
<p class="mut" style="margin-top:10px">「그 레벨까지 배우면서 만나는 낱말」은 이런 뜻입니다. 예를 들어 L1 줄은, L0 문장과 L1 회화를 모두 공부한 사람이 L1 낱말 {P["ws"]["L1"]["learn"]}개 가운데 실제로 한 번이라도 본 낱말 수입니다. 목표는 학습 낱말의 95%입니다. 「더 넣을 낱말」이 목표까지 남은 수이고, 새 회화로 채웁니다. L4는 주제별로 골라 배우는 단계라 낱말 목표를 두지 않습니다. 오른쪽 칸은 레벨과 상관없이 앱의 어느 회화에든 나오는 낱말 수입니다. 낱말은 형태소 단위라 조사와 어미도 한 낱말로 셉니다.</p></section>
<section><h2>새 회화 리뷰 진행</h2>
<div class="tw"><table><thead><tr><th>레벨</th><th style="text-align:left">쓴 편 / 목표</th><th>사용자 리뷰를 마친 편</th><th>앱에 넣은 편</th><th style="text-align:left">리뷰 페이지</th></tr></thead><tbody>{rv}</tbody></table></div>
<p class="mut" style="margin-top:10px">새 회화는 Grok이 다시 열리면 씁니다. 10편이 될 때마다 리뷰 페이지를 올리고, 편마다 판정과 메모를 남길 수 있게 합니다. 장면 그림은 리뷰를 마친 편만 그립니다.</p></section>
<h1 style="margin-top:14px">절벽구간</h1>
<section><h2>구간 — L0 · L1 · L2 · L3 · L4</h2>
{bars}
<div class="tw" style="margin-top:14px"><table><thead><tr><th>구간</th><th>빈도 순위</th><th>낱말 수</th><th>덮는 몫</th><th>전체 누적</th><th>낱말 100개당 %p</th><th class="grp">지금 회화 {P["eps"]}편에서 아는 낱말(누적)</th></tr></thead><tbody>{tt}</tbody></table></div><h2 style="margin-top:22px">구간별 특징</h2><div class="tw"><table><thead><tr><th>구간</th><th style="text-align:left">성격</th><th style="text-align:left">어떤 낱말인가</th><th style="text-align:left">보기</th></tr></thead><tbody>{ft}</tbody></table></div>
<p class="mut" style="margin-top:10px">L0는 L0A와 L0B 둘로 나뉩니다. 학습 범위는 1~{n(END)}위이고, 그 뒤 {n(LIM)}위까지는 학습범위 밖입니다. 「덮는 몫」과 「전체 누적」은 전체 대사에서 차지하는 몫입니다.</p>
<p class="mut" style="margin-top:6px">끊는 법: 빈도 상위 {n(LIM)}개의 합을 100%로 놓습니다. L0A · L0B는 그 55 · 60%. L1은 L0를 뺀 나머지의 55%. L2 · L3는 L0 · L1을 뺀 나머지의 60 · 70%. L4는 L0 · L1 · L2를 뺀 나머지의 55%까지입니다. 끝 순위는 문턱을 넘기 직전 순위입니다.</p></section>
<section><h2>그래프 1 — L0 포함, 전체 낱말로</h2>{g1}
<p class="mut" style="margin-top:8px">세로는 상위 {n(LIM)}개의 합에서 차지하는 누적 몫이고, 가로는 3,000위까지만 그렸습니다. 낱말 {E["L0B"]}개가 60%를 덮습니다.</p></section>
<section><h2>그래프 2 — L0 제외, {n(E["L0B"]+1)}위부터 남은 낱말로</h2>{g2}
<p class="mut" style="margin-top:8px">L0가 덮는 {m["L0B"]["tcum"]:.0f}%를 빼고 남은 {100-m["L0B"]["tcum"]:.0f}%를 100%로 놓았습니다. 그 55%에 닿는 {n(E["L1"])}위가 L1의 끝입니다.</p></section>
<section><h2>그래프 3 — L0 · L1 제외, {n(E["L1"]+1)}위부터 남은 낱말로</h2>{g3}
<p class="mut" style="margin-top:8px">L0 · L1이 덮는 {m["L1"]["tcum"]:.0f}%를 빼고 남은 {100-m["L1"]["tcum"]:.0f}%를 100%로 놓았습니다. 60%와 70%에서 끊어 L2 · L3가 되고, {n(E["L4"])}위에서 L4가 끝납니다.</p></section>
<section><h2>낱말 목록 — {n(END)}위가 기준</h2>
<p class="mut">학습 범위 안에서 가르치지 않을 낱말 {totex}개는 지우지 않고 「제외 — 이유」를 적었고, {n(END+1)}위부터는 「학습범위 밖」으로 두었습니다. 순위 · 낱말 · 로마자 · 품사 순서이고, 영어 뜻은 앱 단어장에 있는 낱말에만 붙습니다. 제외 표시는 1차로 고른 것이라 사람 이름과 잘못 붙은 조각이 아직 남아 있을 수 있습니다.</p>
<div style="margin-top:14px">{wl}</div><p class="mut" id="werr" hidden>낱말 목록을 불러오지 못했습니다. 페이지를 새로 고쳐 주세요.</p></section>
<h1 style="margin-top:14px">한국어에만 있는 것</h1>
<section><h2>그래프 4 — L2 뒤, {n(E["L2"]+1)}위부터 남은 낱말로</h2>{g4}
<p class="mut" style="margin-top:8px">L0 · L1 · L2가 덮는 {m["L2"]["tcum"]:.0f}%를 빼고 남은 {100-m["L2"]["tcum"]:.0f}%를 100%로 놓았습니다. {n(E["L3"])}위에서 L3이, {n(E["L4"])}위에서 L4와 학습 범위가 끝납니다. 이 구간의 곡선은 거의 곧은 선입니다.</p></section>
<section><h2>가르치지 않을 낱말 — 이유별</h2>{t_x}
<p class="mut" style="margin:14px 0 10px">아래는 빈도표를 만들 때 처음부터 넣지 않은 말 가운데 {n(END)}위 낱말보다 자주 나온 것입니다. 순위를 매기지 않았고 구간 계산에도 들어가지 않았습니다.</p>{t_r}</section>
<section><h2>빈도표를 만든 방법</h2>
<p class="mut">낱말 단위는 형태소입니다. 조사와 어미도 한 낱말로 세고, 동사와 형용사는 기본형으로 묶습니다. 대사 {DR["tokens_all"]/1e4:,.0f}만 토큰에서 사람·땅 이름 {n(DR["names_types"])}종(등장의 {DR["names_share"]}%)과 5회차 미만에만 나온 말 {n(DR["rare_types"])}종({DR["rare_share"]}%)을 뺐습니다. 남은 {n(d["types"])}종 가운데 빈도 상위 {n(LIM)}개를 썼고, {n(LIM)}위까지가 전체 대사의 {d["limit_cum"]:.1f}%를 덮습니다.</p></section>
</main>
<script>
const POS={{NNG:'명사',NNP:'고유명사',NNB:'의존명사',NP:'대명사',NR:'수사',VV:'동사',VA:'형용사',VX:'보조용언',VCP:'지정사',VCN:'지정사',MM:'관형사',MAG:'부사',MAJ:'접속부사',IC:'감탄사',XR:'어근',XSN:'접미사',XSV:'접미사',XSA:'접미사',XSM:'접미사',XPN:'접두사'}};
const pos=t=>POS[t]||(t[0]==='J'?'조사':t[0]==='E'?'어미':t);
let W=null;
const load=()=>W||(W=fetch('words.json').then(r=>{{if(!r.ok)throw 0;return r.json()}}));
document.querySelectorAll('details.words').forEach(el=>el.addEventListener('toggle',()=>{{
  const ul=el.querySelector('ul'); if(!el.open||ul.childElementCount)return;
  load().then(w=>{{const f=+el.dataset.from,t=+el.dataset.to,fr=document.createDocumentFragment();
    for(let i=f;i<=t;i++){{const x=w[i-1],li=document.createElement('li'); if(x[4])li.className='ex';
      for(const [c,v] of [['rk',i.toLocaleString()],['w',x[0]],['rd',x[2]+' · '+pos(x[1])],['en',x[3]],['why',x[4]?'제외 — '+x[4]:'']]){{if(!v)continue;const s=document.createElement('span');s.className=c;s.textContent=v;li.appendChild(s)}}
      fr.appendChild(li)}}
    ul.appendChild(fr)}}).catch(()=>{{W=null;document.getElementById('werr').hidden=false}});
}}));
</script>
'''
os.makedirs(OUT, exist_ok=True)
open(os.path.join(OUT, 'index.html'), 'w', encoding='utf-8').write(page)
with open(os.path.join(OUT, 'words.json'), 'w', encoding='utf-8') as fo:
    fo.write('[\n' + ',\n'.join(json.dumps(w, ensure_ascii=False) for w in W) + '\n]\n')
print(len(page))
