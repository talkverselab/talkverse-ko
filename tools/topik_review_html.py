#!/usr/bin/env python3
"""TOPIK 말하기 실전연습 검토 페이지 → data/review/TOPIK_ko.html (사용자가 휴대폰으로 읽는다, 12-03).

assets/data/topik/practice_ko.json 을 읽어 단계·주제마다 시험관 질문(ko·en), 칸별 보기, 그리고
기본/업그레이드 답안을 「각 칸 첫 보기」 조합 + 대표 조합 1~2개로 채워 한국어(밑에 영어)로 보여 준다.
틀 채우기·조사·when 은 앱(lib/features/topik/topik_practice_screen.dart TopikPractice)과 같다.
확인이 필요한 곳은 CHECK 에 적고 페이지에 「확인 필요」 표시를 단다. 외부 자원 없음(한 파일).
쓰는 법: python3 tools/topik_review_html.py
"""
import html, json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'assets/data/topik/practice_ko.json')
OUT = os.path.join(ROOT, 'data/review/TOPIK_ko.html')
REF = re.compile(r'\{(\w+)(?::(\w+))?\}(?:\[([^\]]+)\])?')

# 「확인 필요」 — (주제 id, 칸 id 또는 None) → 메모. 사용자가 보고 정해 주면 지운다.
CHECK = {
    ('change_plan', None): '친구(민수 씨)에게 해요체 + 「씨」로 말해요. 실제 친구 사이면 반말이 더 자연스럽지만, 시험 답안이라 해요체로 둠 — 이대로 좋은지.',
    ('exchange', None): '끝인사 「바쁘신데 도와주셔서 감사합니다」만 합쇼체예요(굳은 인사말이라 해요체 답안에서도 자연스럽다고 보고 둠).',
    ('city_country', None): '업그레이드 「가장 큰 이유는 …기 때문이에요」 — 「이유는 … 때문」이 겹치는 표현이에요. 말하기에서는 아주 흔해서 뒀는데, 「…다는 점이에요」로 바꿀지.',
    ('tourists', None): '그래프의 3년 전·2년 전·작년 숫자(420·580·750만 명)는 선 그래프를 위해 새로 넣은 가상 숫자예요(답안에는 4년 전·올해만 나옴).',
    ('food', 'reason'): '김치찌개에 「건강에 좋아서」를 열어 뒀어요(발효 음식이라 흔히 하는 말). 빼는 게 나을지.',
    ('remote_work', 'solution'): '해결책을 고른 문제점에 맞춰 묶었어요(소통·외로움 → 화상 회의·사무실에서 만나기, 경계 흐려짐 → 근무 시간·일하는 공간). 묶음이 맞는지.',
}


def batchim(w):
    t = re.sub(r'[)\s]+$', '', w)
    if not t:
        return 0
    c = ord(t[-1])
    if 0xAC00 <= c <= 0xD7A3:
        return (c - 0xAC00) % 28
    return 1 if t[-1] in '013678' else 0


def josa(word, pair):
    p, b = pair.split('/'), batchim(word)
    return p[1] if (b == 0 or (pair == '으로/로' and b == 8)) else p[0]


def ok(v, got):
    return got in v if isinstance(v, list) else got == v


def opts(slot, ans):
    return [o for o in slot['options'] if all(ok(v, ans.get(k)) for k, v in (o.get('when') or {}).items())]


def fill(tpl, slots, ans, en=False):
    """→ [(조각, 고른 말인가)]"""
    out, at = [], 0
    for m in REF.finditer(tpl):
        if m.start() > at:
            out.append((tpl[at:m.start()], False))
        sid, form, jo = m.groups()
        o = next((x for x in slots[sid]['options'] if x['ko'] == ans.get(sid)), None)
        if o is None:
            w = ans.get(sid, '')
        elif en:
            w = ((o.get('fe') or {}).get(form) if form else None) or o['en']
        else:
            w = ((o.get('f') or {}).get(form) if form else None) or o['ko']
        out.append((w, True))
        if jo and not en:
            out.append((josa(w, jo), False))
        at = m.end()
    if at < len(tpl):
        out.append((tpl[at:], False))
    return out


def pick(t, how):
    """how: first = 칸마다 처음 보이는 보기 · last = 마지막 · mid = 두 번째(없으면 처음)."""
    ans = {}
    for s in t['slots']:
        os_ = opts(s, ans)
        o = os_[0] if how == 'first' else os_[-1] if how == 'last' else os_[min(1, len(os_) - 1)]
        ans[s['id']] = o['ko']
    return ans


def esc(s):
    return html.escape(s, quote=False)


def ko_html(segs):
    return ''.join(f'<b>{esc(w)}</b>' if slot else esc(w) for w, slot in segs)


def tag(note):
    return f'<div class="chk"><span>확인 필요</span> {esc(note)}</div>'


def chart_html(c):
    vals = c['values']
    top = max(vals) or 1
    rows = ''.join(
        f'<div class="bar"><span class="bl">{esc(l)}</span><span class="bt"><i style="width:{v / top * 100:.0f}%"></i></span>'
        f'<span class="bv">{v:g}{esc(c["unit"]) if c["unit"] == "%" else ""}</span></div>'
        for l, v in zip(c['labels'], vals))
    kind = '선 그래프' if c['type'] == 'line' else '막대그래프'
    unit = '' if c['unit'] == '%' else f' · 단위: {esc(c["unit"])}'
    return (f'<div class="chart"><div class="ct">{esc(c["title"])} <small>({kind}{unit})</small></div>'
            f'<div class="en">{esc(c.get("title_en", ""))}</div>{rows}<div class="note">{esc(c.get("note", ""))}</div></div>')


def answer_block(t, ans, label):
    slots = {s['id']: s for s in t['slots']}
    picked = ' · '.join(ans[s['id']] for s in t['slots'])
    out = [f'<div class="combo"><div class="ch">{esc(label)} <small>{esc(picked)}</small></div>']
    for lv, name in (('basic', '기본 답안'), ('upgraded', '업그레이드 답안')):
        out.append(f'<div class="lv">{name}</div><ol>')
        for line in t[lv]:
            ko = ko_html(fill(line['ko'], slots, ans))
            en = ''.join(w for w, _ in fill(line['en'], slots, ans, en=True))
            out.append(f'<li><div class="ko">{ko}</div><div class="en">{esc(en)}</div></li>')
        out.append('</ol>')
    out.append('</div>')
    return ''.join(out)


def topic_html(t):
    slots = {s['id']: s for s in t['slots']}
    h = [f'<section id="{t["id"]}"><h3>{esc(t["title"])} <small>{esc(t["title_en"])}</small></h3>']
    if (t['id'], None) in CHECK:
        h.append(tag(CHECK[(t['id'], None)]))
    h.append(f'<div class="q"><div class="ko">{esc(t["q"]["ko"])}</div><div class="en">{esc(t["q"]["en"])}</div></div>')
    for c in t.get('charts') or []:
        h.append(chart_html(c))
    if t['level'] == 3:
        h.append(f'<div class="pic">그림 {len(t.get("images") or [])}/4 — 그림은 12-08 뒤에 그려요. 지금 앱은 장면 설명을 보여 줘요.</div>')
    if t.get('info'):
        h.append('<div class="info">' + ''.join(f'<div class="ko">{esc(l["ko"])}</div><div class="en">{esc(l["en"])}</div>' for l in t['info']) + '</div>')
    h.append('<details><summary>칸별 보기</summary>')
    for s in t['slots']:
        h.append(f'<div class="slot"><div class="sa">{esc(s["ask"])} <small>{esc(s["ask_en"])}</small></div><ul>')
        for o in s['options']:
            w = o.get('when')
            cond = ''
            if w:
                cond = ' <span class="when">← ' + ', '.join(f'{slots[k]["ask"]} {" / ".join(v) if isinstance(v, list) else v}' for k, v in w.items()) + ' 일 때만</span>'
            h.append(f'<li>{esc(o["ko"])} <small>{esc(o["en"])}</small>{cond}</li>')
        h.append('</ul>')
        if (t['id'], s['id']) in CHECK:
            h.append(tag(CHECK[(t['id'], s['id'])]))
        h.append('</div>')
    h.append('</details>')
    seen = []
    for how, label in (('first', '조합 1 · 각 칸 첫 보기'), ('last', '조합 2 · 각 칸 마지막 보기'), ('mid', '조합 3 · 각 칸 두 번째 보기')):
        ans = pick(t, how)
        if ans in seen:
            continue
        seen.append(ans)
        h.append(answer_block(t, ans, label))
    h.append('</section>')
    return ''.join(h)


CSS = """
body{margin:0;font-family:-apple-system,'Apple SD Gothic Neo','Noto Sans KR',sans-serif;background:#F6F9FC;color:#0A2540;line-height:1.5;font-size:15px}
header{background:#3D8B7A;color:#fff;padding:14px 16px}header h1{margin:0;font-size:18px}header p{margin:4px 0 0;font-size:12.5px;opacity:.9}
nav{padding:10px 16px;font-size:13px}nav a{color:#3D8B7A;margin-right:10px;white-space:nowrap}
h2{font-size:16px;margin:22px 16px 6px;color:#3D8B7A}h2 small{color:#6B7C93;font-weight:400}
section{background:#fff;margin:10px 12px;padding:12px 14px;border:1px solid #E6EBF1;border-radius:12px}
h3{margin:0 0 8px;font-size:16px}h3 small,small{color:#6B7C93;font-weight:400;font-size:12px}
.q{background:#E6F3F0;border-radius:8px;padding:8px 10px;margin-bottom:8px}.q .ko{font-weight:700}
.en{color:#6B7C93;font-size:13px}.info{border-left:3px solid #E6EBF1;padding-left:8px;margin:8px 0}.info .ko{font-size:14px}
.chart{border:1px solid #E6EBF1;border-radius:8px;padding:8px 10px;margin:8px 0}.ct{font-weight:700;font-size:14px}
.bar{display:flex;align-items:center;gap:6px;margin:4px 0;font-size:13px}.bl{width:96px;flex:none}.bt{flex:1;background:#F6F9FC;border-radius:4px;height:14px}
.bt i{display:block;height:14px;background:#3D8B7A;border-radius:4px}.bv{width:44px;text-align:right;font-weight:700}.note{font-size:11.5px;color:#6B7C93;margin-top:4px}
.pic{font-size:12.5px;color:#6B7C93;background:#F6F9FC;border-radius:6px;padding:6px 8px;margin:6px 0}
details{margin:8px 0}summary{cursor:pointer;color:#3D8B7A;font-weight:700;font-size:14px}
.slot{margin:6px 0 10px}.sa{font-weight:700;font-size:14px}.slot ul{margin:4px 0;padding-left:20px}.slot li{font-size:14px}
.when{color:#B5651D;font-size:12px}
.combo{border-top:1px dashed #E6EBF1;margin-top:10px;padding-top:8px}.ch{font-weight:700;font-size:13.5px;color:#425466}
.lv{margin:8px 0 2px;font-weight:700;font-size:13px;color:#3D8B7A}ol{margin:0;padding-left:22px}ol li{margin:4px 0}
.ko b{color:#3D8B7A}.chk{background:#FFF4E5;border:1px solid #F5C27A;border-radius:6px;padding:6px 8px;margin:6px 0;font-size:13px}
.chk span{background:#E0861B;color:#fff;border-radius:4px;padding:1px 6px;font-weight:700;font-size:12px;margin-right:4px}
"""


def main():
    d = json.load(open(SRC, encoding='utf-8'))
    tasks = {x['level']: x for x in d['tasks']}
    ntag = sum(1 for _ in CHECK)
    parts = [f'<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
             f'<title>TOPIK 말하기 실전연습 — 검토</title><style>{CSS}</style></head><body>',
             '<header><h1>TOPIK 말하기 실전연습 — 답안 검토</h1>'
             f'<p>단계 {len(tasks)}개 · 주제 {len(d["topics"])}개 · 「확인 필요」 {ntag}곳. 초록 글자 = 학습자가 고른 말. 주제마다 칸별 보기와 대표 조합의 기본·업그레이드 답안.</p></header>',
             '<nav>' + ''.join(f'<a href="#lv{lv}">{lv}. {esc(tasks[lv]["ko"])}</a>' for lv in sorted(tasks)) + '</nav>']
    for lv in sorted(tasks):
        task = tasks[lv]
        parts.append(f'<h2 id="lv{lv}">{lv}단계 · {esc(task["ko"])} <small>{esc(task["tip"])}</small></h2>')
        for t in d['topics']:
            if t['level'] == lv:
                parts.append(topic_html(t))
    parts.append('</body></html>\n')
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write(''.join(parts))
    print(OUT, os.path.getsize(OUT), 'bytes')


if __name__ == '__main__':
    main()
