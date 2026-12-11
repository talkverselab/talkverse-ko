#!/usr/bin/python3
"""새 회화 편 장면 컷을 Grok 에 이어서 발주(혼자 돈다) — 편마다 컷 4장씩 한 줄 요청, 25요청마다 새 방.
  GROK_CDP_PORT=9224 GROK_REMOTE= /usr/bin/python3 tools/scene_batch.py [편id 접두어]
그림 data/review/art/<편id>/cutN.jpg, 편 시트 ~/talkverse/READY/ko_scene_sheets/<편id>.jpg, 로그 data/review/art/scene_batch.log
멈추기: touch data/review/art/STOP (요청 경계). 연속 2번 못 받으면(한도 등) 멈춘다."""
import glob, json, os, re, subprocess, sys, time
here = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(here); sys.path.insert(0, here)
from grok_base import g  # noqa: E402
ART = f'{ROOT}/data/review/art'; SHEETS = os.path.expanduser('~/talkverse/READY/ko_scene_sheets'); os.makedirs(SHEETS, exist_ok=True)
pre = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else 'n_'
def log(*a):
    s = time.strftime('%m-%d %H:%M:%S ') + ' '.join(map(str, a)); print(s, flush=True); open(f'{ART}/scene_batch.log', 'a').write(s + '\n')
def new_room():
    c = g.CDP(g.tab('grok.com')); c.call('Page.navigate', url='https://grok.com/'); time.sleep(7)
    c = g.CDP(g.tab('grok.com'))
    m = c.ev("[...document.querySelectorAll('button')].map(b=>b.innerText.trim()).filter(x=>['빠른','전문가','자동','헤비'].includes(x)).join(',')")
    if m != '빠른': log('MODEL', m); sys.exit(1)
    att = ','.join([f'{ART}/r0_culture_a1/cut1.jpg', f'{ART}/r1_friends_a1/cut2.jpg', f'{ROOT}/data/review/uxui/sian_04.jpg'])
    subprocess.run(['/usr/bin/python3', f'{here}/grok_send.py', f'{ART}/new_rules.md', f'{ART}/new_rules_ans.md', '--tab', 'grok.com', '--wait', '90', '--attach', att], capture_output=True, text=True)
    time.sleep(4); log('새 방', g.tab('grok.com')['url'][:60])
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
reqs = 0; fails = 0; room = False
for f in eps:
    e = json.load(open(f, encoding='utf-8')); eid = e['id']; out = f'{ART}/{eid}'; os.makedirs(out, exist_ok=True)
    turns = e['turns']; cuts = [turns[i:i + 2] for i in range(0, len(turns), 2)]; n = len(cuts)
    for tries in range(3):
        miss = [k for k in range(1, n + 1) if not os.path.exists(f'{out}/cut{k}.jpg')]
        if not miss: break
        for i in range(0, len(miss), 4):
            if os.path.exists(f'{ART}/STOP'): log('STOP'); sys.exit(0)
            if not room or reqs >= 25: new_room(); room = True; reqs = 0
            grp = miss[i:i + 4]
            parts = [f"{eid}{' (채팅)' if e.get('kind') == 'chat' else ''}", f"장면: {e['scene']}", '인물: ' + ', '.join(f'{k} {v}' for k, v in e['speakers'].items())]
            for k in grp:
                parts.append(f'컷{k}: ' + ' → '.join(line(e, t) for t in cuts[k - 1]))
            open(f'{out}/req.md', 'w', encoding='utf-8').write(' | '.join(parts) + f'\n(그림 {len(grp)}장, 컷 번호 순서대로)\n')
            r = subprocess.run(['/usr/bin/python3', f'{here}/grok_images.py', f'{out}/req.md', f'{out}/tmp', str(len(grp)), '--tab', 'grok.com', '--wait', '420'], capture_output=True, text=True)
            res = (r.stdout.strip().splitlines() or ['?'])[-1]; reqs += 1
            got = int(res.split()[1]) if res.split()[0] in ('OK', 'PARTIAL') else 0
            for j, k in enumerate(grp[:got], 1):
                if got == len(grp): os.replace(f'{out}/tmp{j}.jpg', f'{out}/cut{k}.jpg')   # 다 안 온 묶음은 어느 컷인지 몰라 버리고 다시
            for t in glob.glob(f'{out}/tmp*.jpg'): os.remove(t)
            log(eid, '컷', grp, res)
            fails = 0 if got == len(grp) else fails + 1
            if fails >= 3: log('연속 실패 3 — 멈춤(한도?)'); sys.exit(2)
    if all(os.path.exists(f'{out}/cut{k}.jpg') for k in range(1, n + 1)):
        if not os.path.exists(f'{SHEETS}/{eid}.jpg'): sheet(eid, n); log(eid, '시트', n)
    else: log(eid, '미완')
log('끝')
