#!/usr/bin/python3
"""단어 그림 묶음 발주(한 방에 이어서) — data/review/word_art/req<N>.md 를 보내고 새로 생긴 그림을 b<N>_<k>.jpg 로 받는다.
  GROK_CDP_PORT=<포트> GROK_REMOTE= /usr/bin/python3 tools/word_art_batch.py <방 주소 조각> <N> <장수> [--nosend] [--attach a.jpg,b.jpg]
--nosend = 이미 보낸 요청의 그림만 받기. 마지막 줄 OK n | PARTIAL n | TIMEOUT"""
import base64, os, subprocess, sys, time
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here); from grok_base import g  # noqa: E402
a = sys.argv[1:]; frag, n, want = a[0], int(a[1]), int(a[2])
D = os.path.join(os.path.dirname(here), 'data/review/word_art')
GEN = "[...document.querySelectorAll('img')].filter(i=>i.src.includes('/generated/')&&i.complete&&i.naturalWidth>0).map(i=>i.src)"
seen_f = f'{D}/seen.txt'; seen = set(open(seen_f).read().split()) if os.path.exists(seen_f) else set()
if '--nosend' not in a:
    seen |= set(g.CDP(g.tab(frag)).ev(GEN) or [])
    cmd = ['/usr/bin/python3', f'{here}/grok_send.py', f'{D}/req{n}.md', f'{D}/ans{n}.md', '--tab', frag, '--wait', '45']
    if '--attach' in a: cmd += ['--attach', a[a.index('--attach') + 1]]
    subprocess.run(cmd, capture_output=True, text=True)
t0 = time.time(); new = []
while time.time() - t0 < 480:
    c = g.CDP(g.tab(frag))
    busy = c.ev("!![...document.querySelectorAll('button')].find(e=>(e.getAttribute('aria-label')||'')==='응답 중지')")
    new = list(dict.fromkeys(u for u in (c.ev(GEN) or []) if u not in seen))
    if (len(new) >= want and not busy) or (new and not busy and time.time() - t0 > 150):
        break
    time.sleep(8)
c = g.CDP(g.tab(frag))
for k, u in enumerate(new[:want], 1):
    r = c.call('Runtime.evaluate', expression=f"fetch('{u}',{{credentials:'include'}}).then(r=>r.blob()).then(b=>new Promise(res=>{{const f=new FileReader();f.onload=()=>res(f.result);f.readAsDataURL(b)}}))", awaitPromise=True, returnByValue=True)
    open(f'{D}/b{n}_{k}.jpg', 'wb').write(base64.b64decode(r['result']['value'].split(',', 1)[1]))
open(seen_f, 'w').write('\n'.join(seen | set(new)) + '\n')
print('OK' if len(new) >= want else ('PARTIAL' if new else 'TIMEOUT'), len(new))
