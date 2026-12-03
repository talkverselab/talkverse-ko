#!/usr/bin/env python3
"""진행률 페이지 「지금 현황」 구역과 「새 회화 리뷰 진행」 표를 지금 수치로 바꿔 끼운다(uk 공지 6655a24e).
  python3 tools/review/status_ko.py <word-manifest.json> data/review/artifact/index.html
낱말 그림 = 서버 단어 그림 목록(auth.talkverse.uk/art/ko/manifest) 을 받아 넘긴다. 빌드·사용자 결정은 아래 BUILD·ASK 를 고친다.
공개 페이지 규칙: 도구·자료 제공처 이름 대신 「바꿔쓰기 모델」「검수 모델」."""
import glob, json, re, sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = '안드로이드 58 · iOS 2612032008 (12-03)'
BUILD_TOP = '58 끝 — 안드로이드 https://apps.talkverse.uk/w4ymk/943 · iOS TestFlight 2612032008'
ASK = [
    'TOPIK 말하기 답안의 「확인 필요」 6개 검토',
    'TOPIK I 실제 어휘 목록을 쓸지(지금은 앱 자체 빈도표)',
    '프로+TOPIK 이용권 스토어 등록·서버 반영 확인',
    '새 회화 110편 — 음성(나중에 한 번에)·그림은 아직',
    '화면 문구 다시 옮기기 — 14개 언어 끝, 남은 7개(일본어·몽골어·포르투갈어·독일어·프랑스어·이탈리아어·네덜란드어)는 12-08 뒤',
    '서버 원고 올리기(무료 표시·고쳐 쓴 5편·TOPIK·화면 언어 묶음)',
    'L4 구간 끝값 — 다시 산정 중',
]
E = [('L0', 84), ('L1', 417), ('L2', 1350), ('L3', 1754), ('L4', 2503)]
DOT = {'L0': 'c0', 'L1': 'c2', 'L2': 'c3', 'L3': 'c5', 'L4': 'c6'}


def n(x): return f'{x:,}'
def pct(a, b): return f'{a / b * 100:.0f}%' if b else '—'


def bar(lv, a, b):
    p = a / b * 100 if b else 0
    return f'<td class="m"><div class="mt"><span class="{DOT[lv]}" style="width:{p:.0f}%"></span></div><span class="mv">{n(a)}/{n(b)} · {pct(a, b)}</span></td>'


def main(man, page):
    art = {x['word'] for x in json.load(open(man))['items']}
    words = json.load(open(ROOT / 'data/review/artifact/words.json'))
    eps = [json.load(open(f)) for f in glob.glob(str(ROOT / 'assets/data/dialogues/**/*.json'), recursive=True)]
    # ① 구간별 낱말·커버률 ⑥ 그림
    page_s = Path(page).read_text(encoding='utf-8')
    g = page_s[page_s.find('<h2>레벨별 낱말 목표'):]
    g = re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', g[:g.find('</section>')]))
    # 행마다 마지막 「a/b · c%」 = 전체 회화(+L0 문장)에 나오는 낱말(형태소 분석 기준)
    allcov = {}
    labs = [lv0 for lv0, _ in E]
    for x, lv0 in enumerate(labs):
        st0 = g.find(f' {lv0} ', g.find('그 레벨까지') if lv0 != 'L0' else 0)
        en0 = g.find(f' {labs[x + 1]} ', st0 + 1) if x + 1 < len(labs) else g.find('「그 레벨까지', st0)
        ms = re.findall(r'(\d[\d,]*)/(\d[\d,]*) · \d+%', g[st0:en0])
        if ms:
            allcov[lv0] = int(ms[-1][0].replace(',', ''))
    r1, r6, lo = [], [], 0
    for lv, hi in E:
        st = [r for r in words[lo:hi] if not r[4]]
        cov = allcov.get(lv, 0)
        pic = sum(1 for r in st if r[0] in art)
        r1.append(f'<tr><th><span class="dot {DOT[lv]}"></span>{lv}</th><td>{n(lo + 1)}~{n(hi)}위</td><td>{n(len(st))}</td>{bar(lv, cov, len(st))}</tr>')
        r6.append(f'<tr><th><span class="dot {DOT[lv]}"></span>{lv}</th>{bar(lv, pic, len(st))}<td>{n(len(st) - pic)}</td></tr>')
        lo = hi
    # ② 회화
    lv = Counter()
    free = Counter()
    for e in eps:
        k = {'R0': 'L1', 'R1': 'L1', 'R2': 'L2', 'R3': 'L3', 'R4': 'L4'}.get(e.get('region', ''), '?')
        lv[k] += 1
        free[k] += 1 if e.get('free') else 0
    nd = {d: len(glob.glob(str(ROOT / f'data/newdlg/{d}/*.json'))) for d in ('L1', 'L2', 'L3')}
    para = {d: len(glob.glob(str(ROOT / f'data/newdlg/para/n_{d.lower()}_*.json'))) for d in nd}
    rev = {d: len(glob.glob(str(ROOT / f'data/newdlg/reviewed/n_{d.lower()}_*.json'))) for d in nd}
    inapp = {d: len(glob.glob(str(ROOT / f'assets/data/dialogues/R{d[1]}/*/n_{d.lower()}_*.json'))) for d in nd}
    src = Counter()
    for f in glob.glob(str(ROOT / 'data/newdlg/reviewed/*.json')):
        for t in json.load(open(f)).get('lines', []):
            src[t.get('from', '')] += 1
    keep, fixed, base, bfix = src['젬마 그대로'], src['젬마를 Claude 가 고침'], src['밑글'], src['밑글을 Claude 가 고침']
    r2 = ''.join(f'<tr><th><span class="dot {DOT[k]}"></span>{k}</th><td>{lv[k]}편</td><td>{free[k]}편</td><td>{nd.get(k, 0)}편</td><td>{para.get(k, 0)}편</td><td>{rev.get(k, 0)}편</td><td>{inapp.get(k, 0)}편</td></tr>' for k in ('L1', 'L2', 'L3', 'L4'))
    # ③ 화면 목록
    cat = json.load(open(ROOT / 'tool/usage_catalog.json'))
    tiers = Counter(p.get('tier') for p in (cat['pages'] if isinstance(cat, dict) else cat))
    # ④ 화면 언어
    src_ui = len(json.load(open(ROOT / 'data/i18n/ui_src.json'))['s'])
    langs = sorted(Path(p).stem for p in glob.glob(str(ROOT / 'assets/data/i18n/*.json')))
    # ⑤ 음성
    a = json.load(open(ROOT / 'data/tts/audio_ko.json'))
    rec = sum(len({x['turn'] for x in v}) for k, v in a.items() if not k.startswith('l0'))
    tot = sum(len(e['turns']) for e in eps)
    l0rec = sum(len({x['turn'] for x in v}) for k, v in a.items() if k.startswith('l0'))
    sec = f'''<section id="status"><style>#status h3{{font-size:15px;margin:18px 0 8px}}#status ul{{margin:6px 0 0 18px;padding:0}}</style><h2>지금 현황 — 12-03</h2>
<p><b>회화: 다 씀 {sum(inapp.values())}편</b> (새 회화 L1 40 · L2 30 · L3 40 — 앱에 든 회화는 모두 {len(eps)}편)<br><b>빌드: {BUILD_TOP}</b></p>
<h3>① 구간별 낱말과 커버률 (L0 문장 + 회화 {len(eps)}편, 형태소 기준)</h3>
<div class="tw"><table><thead><tr><th>구간</th><th>빈도 순위</th><th>학습 낱말</th><th style="text-align:left">회화·L0 문장에 나온 낱말</th></tr></thead><tbody>{''.join(r1)}</tbody></table></div>
<h3>② 회화 편 수</h3>
<div class="tw"><table><thead><tr><th>레벨</th><th>앱에 든 편</th><th>그중 무료</th><th>새로 쓴 밑글</th><th>바꿔쓰기 모델을 거친 편</th><th>밑글 확정</th><th>앱에 넣은 새 편</th></tr></thead><tbody>{r2}</tbody></table></div>
<p class="mut">새 회화 밑글 110편(L1 40 · L2 30 · L3 40) 밑글 확정 {sum(rev.values())}/{sum(nd.values())}편. 앞 {sum(para.values())}편은 바꿔쓰기 모델을 거쳤고, 나머지는 사용자 지시(12-03)로 Claude 밑글을 그대로 본문으로 삼아 한 번 더 읽고 어색한 줄만 고쳤습니다. {keep + fixed + base + bfix}줄 = 바꿔쓰기 모델 그대로 {keep} · 그것을 고침 {fixed} · 밑글 그대로 {base} · 밑글을 고침 {bfix}. 확정한 {sum(inapp.values())}편은 앱에 넣었습니다(12-03, 음성은 녹음 전이라 기기 음성으로 나오고 그림은 아직 없습니다). L0 문장 200개는 앱에 들어가 있습니다.</p>
<h3>③ 무료 범위와 화면 목록</h3>
<p>무료 = L0 문장 전부 · L1 회화 절반({free["L1"]}/{lv["L1"]}편) · L2 {free["L2"]}편 · L3 {free["L3"]}편 · TOPIK 말하기 첫 주제. 화면 목록 {n(sum(tiers.values()))}개 = 무료 {tiers["free"]} · 이용권 {tiers["pro"]} · 시험(프로+TOPIK) {tiers["exam"]}.</p>
<h3>④ 화면 언어</h3>
<p>화면 문구 {src_ui}개 × {len(langs)}개 언어 번역 끝(한국어 포함 {len(langs) + 1}개 언어에서 고름). 뜻풀이(회화 뜻·낱말 뜻·문법 설명)는 영어로 들어가 있고, 다른 언어는 아직입니다.</p>
<h3>⑤ 음성</h3>
<p>회화 {n(tot)}줄 가운데 녹음 {n(rec)}줄 · 기기 음성 {n(tot - rec)}줄(받아쓰기 기준 미달). L0 문장 {l0rec}개 녹음(남·여). 낱말 카드·새 단어·TOPIK 답안·키보드 연습은 기기 음성. 녹음 대기 0줄.</p>
<h3>⑥ 낱말 그림</h3>
<div class="tw"><table><thead><tr><th>구간</th><th style="text-align:left">그림 있는 학습 낱말</th><th>없는 낱말</th></tr></thead><tbody>{''.join(r6)}</tbody></table></div>
<p class="mut">L0 는 조사·어미가 많아 그림 대신 문장으로 익힙니다.</p>
<h3>⑦ 마지막 빌드와 사용자가 정할 것</h3>
<p>마지막 빌드: {BUILD}</p><ul>{''.join(f"<li>{x}</li>" for x in ASK)}</ul></section>
'''
    s = Path(page).read_text(encoding='utf-8')
    s = re.sub(r'<section id="status">.*?</section>\n', '', s, flags=re.S)
    i = s.find('<section><h2>레벨의 뜻과 회화 목표')
    s = s[:i] + sec + s[i:]
    # 새 회화 리뷰 진행 표
    i0 = s.find('<section><h2>새 회화 리뷰 진행'); j0 = s.find('</section>', i0)
    rv = s[i0:j0]
    for k, goal in (('L1', 40), ('L2', 30), ('L3', 40)):
        rv = re.sub(rf'(<th><span class="dot {DOT[k]}"></span>{k}</th><td class="m">).*?(</tr>)',
                   lambda m: f'{m.group(1)}<div class="mt"><span class="{DOT[k]}" style="width:{nd[k] / goal * 100:.0f}%"></span></div><span class="mv">{nd[k]}/{goal} · {pct(nd[k], goal)}</span></td><td>0편</td><td>0편</td><td class="tx">리뷰 페이지 없음 — 밑글 {nd[k]}편, 밑글 확정 {rev[k]}편</td>{m.group(2)}', rv, count=1, flags=re.S)
    s = s[:i0] + rv + s[j0:]
    s = s.replace('새 회화는 Grok이 다시 열리면 씁니다. ', '새 회화는 밑글 110편을 확정했습니다(사용자 검토 대기). ')
    Path(page).write_text(s, encoding='utf-8')
    print('ok', dict(lv), dict(free), nd, rev, dict(tiers), len(langs), rec, tot, l0rec)


if __name__ == '__main__':
    main(*sys.argv[1:3])
