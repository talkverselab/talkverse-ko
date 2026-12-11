#!/usr/bin/python3
"""새 회화 편 장면 컷을 Grok 에 이어서 발주(혼자 돈다) — 편마다 컷 4장씩 한 줄 요청, 25요청마다 새 방.
  GROK_CDP_PORT=9224 GROK_REMOTE= /usr/bin/python3 tools/scene_batch.py [편id 접두어]
그림 data/review/art/<편id>/cutN.jpg, 편 시트 ~/talkverse/READY/ko_scene_sheets/<편id>.jpg, 로그 data/review/art/scene_batch.log
멈추기: touch data/review/art/STOP (요청 경계). 연속 2번 못 받으면(한도 등) 멈춘다."""
import glob, json, os, re, subprocess, sys, time
here = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(here); sys.path.insert(0, here)
from grok_base import g  # noqa: E402
ART = f'{ROOT}/data/review/art'; CAST = json.load(open(f'{ROOT}/data/review/art/cast_new.json', encoding='utf-8')); SHEETS = os.path.expanduser('~/talkverse/READY/ko_scene_sheets'); os.makedirs(SHEETS, exist_ok=True)
pre = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else 'n_'
def log(*a):
    s = time.strftime('%m-%d %H:%M:%S ') + ' '.join(map(str, a)); print(s, flush=True); open(f'{ART}/scene_batch.log', 'a').write(s + '\n')
def new_room():
    c = g.CDP(g.tab('grok.com')); c.call('Page.navigate', url='https://grok.com/'); time.sleep(7)
    c = g.CDP(g.tab('grok.com'))
    m = c.ev("[...document.querySelectorAll('button')].map(b=>b.innerText.trim()).filter(x=>['빠른','전문가','자동','헤비'].includes(x)).join(',')")
    if m != '빠른': log('MODEL', m); sys.exit(1)
    log('새 방')   # 규칙 메시지 없이 바로 요청(12-11: 규칙+첨부 3장 방에서는 Grok 이 그림 대신 도구 호출 글을 내놓음)
def sheet(eid, n):
    ins = []; 
    for k in range(1, n + 1): ins += ['-i', f'{ART}/{eid}/cut{k}.jpg']
    cols = 3 if n > 4 else 2; rows = -(-n // cols)
    f = ''.join(f'[{i}]scale=584:328:force_original_aspect_ratio=decrease,pad=584:328:(ow-iw)/2:(oh-ih)/2[v{i}];' for i in range(n)) + ''.join(f'[v{i}]' for i in range(n)) + f'xstack=inputs={n}:layout=' + '|'.join(f'{(i % cols) * 584}_{(i // cols) * 328}' for i in range(n)) + ':fill=white'
    if n == 1: f = '[0]scale=584:328'
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', *ins, '-filter_complex', f, f'{SHEETS}/{eid}.jpg'])
def line(e, t):
    ko = re.sub(r'\(.*?\)', '', t['ko']).strip(); who = e['speakers'].get(t['speaker'], t['speaker'])
    return f'{who}「{ko}」'
eps = sorted(f for f in glob.glob(f'{ROOT}/assets/data/dialogues/R[0-4]/*/*.json') if os.path.basename(f).startswith(pre))
eps.sort(key=lambda f: os.path.basename(f), reverse='--rev' in sys.argv)  # --rev = 뒤에서부터(크롬 두 개로 나눠 돌릴 때)
NOTES = json.load(open(f'{ART}/redo_notes.json', encoding='utf-8')) if os.path.exists(f'{ART}/redo_notes.json') else {}
GROUP = int(os.environ.get('SCENE_GROUP', '8'))   # 한 요청에 컷 몇 장 — 기본은 편 하나의 남은 컷 전부(사용자 12-11 「다이얼로그 단위로」)
reqs = 0; fails = 0; room = False
for f in eps:
    e = json.load(open(f, encoding='utf-8')); eid = e['id']; out = f'{ART}/{eid}'; os.makedirs(out, exist_ok=True)
    lock = f'{out}/.claim'
    if os.path.exists(lock) and open(lock).read().strip() != os.environ.get('GROK_CDP_PORT', ''): continue   # 다른 크롬이 맡은 편
    open(lock, 'w').write(os.environ.get('GROK_CDP_PORT', ''))
    turns = e['turns']; cuts = [turns[i:i + 2] for i in range(0, len(turns), 2)]; n = len(cuts)
    for tries in range(3):
        miss = [k for k in range(1, n + 1) if not os.path.exists(f'{out}/cut{k}.jpg')]
        if not miss: break
        for i in range(0, len(miss), GROUP):
            if os.path.exists(f'{ART}/STOP'): log('STOP'); sys.exit(0)
            if room != eid: new_room(); room = eid; reqs = 0
            grp = miss[i:i + GROUP]
            cast = ' / '.join(CAST.get(eid, {}).get(k) or f'{k} {v}' for k, v in e['speakers'].items())
            body = [f"Generate exactly {len(grp)} separate images now, one per cut, in order. No text reply.",
                    "Style for every image: soft 3D clay/felt doll figures, round faces, pastel colors, warm bright lighting, soft shadows, wide horizontal 16:9, picture fills the whole frame (no white bands or borders).",
                    "Keep every person and every important object inside the CENTER 3:2 area; the left and right edges (about 8% each) will be cropped.",
                    "No speech bubbles, no letters, no captions, no numbers, no logos, no signs with writing anywhere; phone and monitor screens blank. No alcohol, no bottles. Empty space above the heads. Everyday realistic scene, 12+.",
                    f"Scene (Korean): {e['scene']}",
                    f"Fixed cast - draw them exactly like this in EVERY image: {cast}",
                    "Continuity rules for EVERY image: same face, same age, same hair length, hair color and hair texture (straight hair stays straight, never curly or wavy unless written above); same clothes and the same clothes colors; nobody gains a beard, mustache, hat, glasses or accessories that are not in the cast list; pets and objects keep the same colors."]
            if NOTES.get(eid):
                body.insert(1, 'Must show: ' + NOTES[eid])   # 편별 주의는 맨 앞에(리뷰 4)
            if e.get('kind') == 'chat':
                body.append("Chat episode: the two people are texting from two DIFFERENT rooms. EVERY image MUST be a vertical split-screen with a clear divider: left half = one person alone in their own room, right half = the other person alone in a different room, each looking at their own phone. Never put them on the same sofa or in the same room. Each person's room is EXACTLY the same in every image (same sofa or bed, same blanket and cushions with the same colors, same wall color, same lamp and furniture) and each person keeps the same phone color.")
            cmd = ['/usr/bin/python3', f'{here}/grok_images.py', f'{out}/req.md', f'{out}/tmp', str(len(grp)), '--tab', 'grok.com', '--wait', '180']
            ref = next((k for k in range(1, n + 1) if os.path.exists(f'{out}/cut{k}.jpg')), None)   # 컷1 을 다시 그릴 때는 남은 컷 중 첫 컷을 참고로
            if ref:
                cmd += ['--attach', f'{out}/cut{ref}.jpg']
                body.append(f"The attached image is cut {ref} of this same episode. The people in every new image must be EXACTLY these people: identical faces, identical hair (length, color, straight/curly), identical clothes and colors, same age, same place.")
            for k in grp:
                body.append(f'Cut {k} (show the moment with expressions and gestures only): ' + ' -> '.join(line(e, t) for t in cuts[k - 1]))
            open(f'{out}/req.md', 'w', encoding='utf-8').write('\n'.join(body) + '\n')
            r = subprocess.run(cmd, capture_output=True, text=True)
            res = (r.stdout.strip().splitlines() or ['?'])[-1]; reqs += 1
            got = int(res.split()[1]) if res.split()[0] in ('OK', 'PARTIAL') else 0
            for j, k in enumerate(grp[:got], 1):
                if got == len(grp): os.replace(f'{out}/tmp{j}.jpg', f'{out}/cut{k}.jpg')   # 다 안 온 묶음은 어느 컷인지 몰라 버리고 다시
            for t in glob.glob(f'{out}/tmp*.jpg'): os.remove(t)
            log(eid, '컷', grp, res)
            fails = 0 if got == len(grp) else fails + 1
            if got != len(grp): room = None   # Grok 이 그림 대신 도구 호출 글을 내놓은 방은 버리고 새 방에서 다시(12-11)
            if fails >= 3: log('연속 실패 3 — 멈춤(한도?)'); sys.exit(2)
    if all(os.path.exists(f'{out}/cut{k}.jpg') for k in range(1, n + 1)):
        if not os.path.exists(f'{SHEETS}/{eid}.jpg'): sheet(eid, n); log(eid, '시트', n)
    else: log(eid, '미완')
log('끝')
