#!/usr/bin/env python3
"""새 회화 → GB10 젬마 31B 바꿔 말하기(uk 공지 12-03). 한 번에 한 편, 제한 30분, 실패하면 5분 뒤 다시(3번까지).
python3 tools/newdlg/gemma_para.py [--watch]   — data/newdlg/L*/<id>.json 가운데 data/newdlg/para/<id>.json 이 없는 것을 차례로.
--watch: 큐가 비면 1분 쉬고 다시 봄, data/newdlg/STOP 이 생기면 끝."""
import glob, json, os, re, sys, time, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, 'data/newdlg'); OUT = os.path.join(D, 'para'); os.makedirs(OUT, exist_ok=True)
URL = 'http://100.84.94.23:11434/api/chat'
LV = {'L1': '초급(아주 쉬운 낱말, 짧은 문장)', 'L2': '초중급(일상 낱말, 1~2문장)', 'L3': '중급(일상 회화 낱말)'}
SYS = ('너는 한국어 원어민 편집자다. 한국어 학습 앱의 회화 대사를 줄마다 **같은 뜻·같은 말투(반말/존댓말 그대로)·같은 난이도**로 바꿔 말한 문장 2개씩 만든다. '
       '한글로만 쓴다(한자·영문·일본어 금지, 단 {name} 은 그대로 둔다). 원문보다 어려운 낱말을 쓰지 않는다. 두 변형은 서로 다르게, 실제 한국 사람이 하는 자연스러운 구어로. '
       '출력은 JSON 하나만: {"lines":[{"num":번호,"src":"원문","alt":["변형1","변형2"]}]}')
def ask(e):
    lines = '\n'.join(f"{t['num']} {t['speaker']}: {t['ko']}" for t in e['turns'])
    keys = '·'.join(k['expr'] for k in e.get('key', []))
    user = (f"레벨: {LV.get(e['level'], e['level'])}. 장면: {e['scene']}. 말투: {e['register']}.\n"
            f"핵심 표현(이 낱말이 들어 있는 줄에서는 변형에도 그대로 살릴 것): {keys}\n대사:\n{lines}")
    body = {'model': 'gemma4:31b-it-qat', 'stream': False, 'think': False, 'format': 'json',
            'options': {'temperature': 0.7, 'num_ctx': 4096}, 'messages': [{'role': 'system', 'content': SYS}, {'role': 'user', 'content': user}]}
    req = urllib.request.Request(URL, json.dumps(body).encode(), {'Content-Type': 'application/json'})
    r = json.load(urllib.request.urlopen(req, timeout=1800))
    return json.loads(r['message']['content'])
def todo():
    return [p for p in sorted(glob.glob(os.path.join(D, 'L*/*.json'))) if not os.path.exists(os.path.join(OUT, os.path.basename(p))) and not os.path.exists(os.path.join(OUT, os.path.basename(p)[:-5] + '.fail'))]
def one(p):
    e = json.load(open(p, encoding='utf-8')); t0 = time.time()
    for k in range(3):
        try:
            res = ask(e); assert len(res['lines']) == len(e['turns']), f"줄 수 {len(res['lines'])}≠{len(e['turns'])}"
            json.dump({'id': e['id'], 'model': 'gemma4:31b-it-qat', 'at': time.strftime('%Y-%m-%d %H:%M'), 'lines': res['lines']},
                      open(os.path.join(OUT, os.path.basename(p)), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
            print(time.strftime('%H:%M'), e['id'], f'{time.time() - t0:.0f}s', flush=True); return
        except Exception as x:
            print(time.strftime('%H:%M'), e['id'], '실패', k + 1, repr(x)[:200], flush=True); time.sleep(300)
    open(os.path.join(OUT, os.path.basename(p)[:-5] + '.fail'), 'w').write('3번 실패')


# --threads N: 한 편짜리 요청을 N 개 동시에(uk 12-03 「세 편씩」, GB10 은 동시 4개까지 — 3 을 넘기지 않는다)
import threading
N = int(sys.argv[sys.argv.index('--threads') + 1]) if '--threads' in sys.argv else 1
LOCK = threading.Lock(); taken = set()


def worker():
    while not os.path.exists(os.path.join(D, 'STOP')):
        with LOCK:
            q = [p for p in todo() if p not in taken]
            if q:
                taken.add(q[0])
        if not q:
            if '--watch' in sys.argv: time.sleep(60); continue
            return
        one(q[0])


ts = [threading.Thread(target=worker) for _ in range(min(N, 3))]
for t in ts: t.start()
for t in ts: t.join()
