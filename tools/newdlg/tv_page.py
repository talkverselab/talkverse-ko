import json, html, os
R = '/Users/talkverse/talkverse/ko/'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'index.html')
e = html.escape

DECIDE = [
    ('언어감각 시제 1·2 영상 발음', '시제 1(89초)에서 12~20초 「켜」·「리을」, 38~43초 "the double 시옷", 64~68초 「쌍시옷」 세 번을 들어 주세요.', '괜찮으면 「확정」, 이상하면 몇 초쯤인지'),
    ('「하다」 짝 대화 (아래 맨 끝, 초안)', '지금 15줄입니다. 시제 대화 규칙은 14줄 이하입니다.', '14줄로 줄여 확정할지'),
    ('명사+하다 묶음', '「하다」 짝 대화를 어느 언어감각 주제와 합칠지 정해야 합니다.', '추천: 외래어'),
    ('6편 「성이 다르네요?」 (초안)', '문장을 더 쉽게 바꾸자는 안이 있습니다.', '쉽게 바꿀지, 그대로 둘지'),
    ('7편 「오빠라고 불러요」 (초안)', '10·11줄 말하는 사람이 둘 다 「나」입니다.', '그대로 둘지, 한 줄로 합치거나 나눌지'),
]

def ep(path, tag=None):
    d = json.load(open(R + path))
    conf = d.get('confirmed')
    badge = f'<span class="ok">확정 {e(conf)}</span>' if conf else '<span class="dr">초안</span>'
    sp = d.get('speakers', {})
    rows = ''.join(
        f'<tr><td class="n">{t["num"]}</td><td class="s">{e(sp.get(t["speaker"], t["speaker"]).replace("{name}", "나"))}</td>'
        f'<td><div class="ko">{e(t["ko"])}</div><div class="en">{e(t.get("en", ""))}</div>'
        + (f'<div class="nt">{e(t["note"])}</div>' if t.get('note') else '') + '</td></tr>'
        for t in d['turns'])
    nid = tag or d['id']
    return (f'<section id="{e(nid)}"><h2>{e(d["title"])}</h2><p class="meta">{badge} · {e(d.get("level", ""))} · {len(d["turns"])}줄</p>'
            f'<p class="sc">{e(d.get("scene", ""))}</p><table>{rows}</table></section>')

eps = [ep(f'data/newdlg/TV/tv_{i:02d}.json') for i in range(1, 11)] + [ep('data/sense_video/hada_dlg2.json', 'hada')]
nav = ''.join(f'<a href="#tv_{i:02d}">{i}</a>' for i in range(1, 11)) + '<a href="#hada">하다</a>'
dec = ''.join(f'<li><b>{e(a)}</b><span>{e(b)}</span><em>{e(c)}</em></li>' for a, b, c in DECIDE)

page = f'''<!DOCTYPE html><html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>토크버스 필수 회화</title>
<meta name="claude:search" content="한국어 학습앱의 필수 회화 대본 모음. 맨 위에 결정할 일 목록이 있고, 아래에 편마다 한국어 대사와 영어 뜻, 설명이 표로 나온다. 대본 검토 페이지.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link href="https://fonts.googleapis.com/css2?family=Gowun+Dodum&family=Noto+Sans+KR:wght@400;700;900&display=swap" rel="stylesheet">
<style>
:root{{color-scheme:light dark;--bg:light-dark(#fff,#111418);--ink:light-dark(#15181d,#eceef1);--mut:light-dark(#5a6270,#9aa3b0);--line:light-dark(#e3e6ea,#2a2f36);--acc:#ff4a1c;--band:light-dark(#15181d,#1c2128)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box;min-width:0}}
body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.6 "Noto Sans KR",sans-serif;overflow-x:clip}}
header{{background:var(--band);color:#fff;padding:36px 16px 28px}}
.w{{max-width:900px;margin:0 auto;padding:0 16px}}
h1{{font:900 clamp(32px,6vw,48px)/1.05 "Noto Sans KR",sans-serif;margin:0 0 6px}}
header p{{margin:0;color:#c9ced6}}
.dec{{list-style:none;margin:22px 0 0;padding:0;display:grid;gap:10px}}
.dec li{{background:#fff;color:#15181d;border-left:6px solid var(--acc);padding:12px 14px;display:grid;gap:2px}}
.dec b{{font-size:17px}}.dec span{{color:#3d4450}}.dec em{{font-style:normal;color:var(--acc);font-weight:700}}
nav{{position:sticky;top:0;background:var(--bg);border-bottom:1px solid var(--line);display:flex;gap:4px;overflow-x:auto;padding:8px 16px;z-index:2}}
nav a{{flex:none;min-width:44px;height:40px;display:grid;place-items:center;border:1px solid var(--line);border-radius:8px;color:var(--ink);text-decoration:none;font-weight:700}}
section{{padding:28px 0 8px;border-bottom:1px solid var(--line)}}
h2{{font:700 24px/1.25 "Noto Sans KR",sans-serif;margin:0 0 4px}}
.meta{{margin:0 0 8px;color:var(--mut);font-size:14px}}.sc{{color:var(--mut);margin:0 0 12px}}
.ok{{color:#0a8a4a;font-weight:700}}.dr{{color:var(--acc);font-weight:700}}
table{{width:100%;border-collapse:collapse}}td{{vertical-align:top;padding:8px 6px;border-top:1px solid var(--line)}}
td.n{{width:2em;color:var(--mut);font-size:13px}}td.s{{width:4.5em;font-weight:700;white-space:nowrap}}
.ko{{font-family:"Gowun Dodum","Noto Sans KR",sans-serif;font-size:18px}}.en{{color:var(--mut);font-size:14px}}.nt{{font-size:13px;color:var(--mut);border-left:3px solid var(--line);padding-left:8px;margin-top:4px}}
html{{scroll-padding-top:64px}}
</style></head><body>
<header><div class="w"><h1>토크버스 필수 회화</h1><p>1~10편 · 「하다」 짝 대화 초안 · 결정해 주실 것 {len(DECIDE)}가지</p>
<ul class="dec">{dec}</ul></div></header>
<nav>{nav}</nav>
<main class="w">{''.join(eps)}</main>
</body></html>'''
open(OUT, 'w').write(page)
print(OUT, len(page))
