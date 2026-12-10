#!/usr/bin/env python3
"""정해 둔 조각만 3090 MOSS 로 다시 만들고, 받아쓰기 점수가 지금 판보다 나을 때만 바꾼다(12-10 uk 「3090 MOSS ko (가)」).
  <venv>/bin/python tools/tts/moss3090_fix.py <작업폴더> <대상.json>     대상.json = {"keys": ["<편>/<조각>.wav", ...]}
PC 는 작업 스케줄러 'TTS ko 3090'(D:\\tts_test\\job_ko3090, 3090 전용) — 다른 언어가 쓰는 'TTS job 2060'·job 폴더는 건드리지 않는다.
2차까지 다시 만든다(qa 의 tries 가 이미 2 인 조각이라 TTS_TRIES=4). 고르기는 qa.py(더 나은 판만 본 파일로 복사).
올리기(pack --upload)는 하지 않는다 — 목소리 이어 듣기 확인 뒤 따로. <작업폴더>/STOP 이 있으면 회차 경계에서 멈춤."""
import glob, json, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
PC = 'Administrator@100.127.143.37'; TASK = 'TTS ko 3090'; PJ = 'D:/tts_test/job_ko3090'
work, tf = sys.argv[1], sys.argv[2]
keys = set(json.load(open(tf))['keys']); eps = sorted({k.split('/')[0] for k in keys})
log = lambda *a: print(time.strftime('%H:%M:%S'), *a, flush=True)
sh = lambda *a, check=True: subprocess.run(a, check=check, capture_output=True, text=True)
state = lambda: sh('ssh', PC, f"(Get-ScheduledTask -TaskName '{TASK}').State", check=False).stdout


def qa_jobs():
    jobs = []
    env = dict(os.environ, TTS_TRIES='4')
    for ep in eps:
        p = f'{work}/job/q3090_{ep}.json'
        r = subprocess.run([sys.executable, f'{HERE}/qa.py', f'{work}/wav', ep, '--jobs', p], capture_output=True, text=True, timeout=900, env=env)
        if os.path.exists(p):
            jobs += [j for j in json.load(open(p)) if j['out'][len('ko/retake/'):].rsplit('.t', 1)[0] + '.wav' in keys]
            os.remove(p)
        else:
            log(ep, r.stderr[-200:])
    return jobs


os.makedirs(f'{work}/job', exist_ok=True)
for rnd in range(3):
    jobs = qa_jobs()
    log('회차', rnd, '다시 만들 조각', len(jobs))
    if not jobs or rnd == 2:
        break
    if os.path.exists(f'{work}/STOP'):
        log('STOP — 멈춤'); sys.exit(0)
    json.dump(jobs, open(f'{work}/job/moss_jobs_3090.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    while 'Ready' not in state():
        time.sleep(30)
    sh('scp', '-q', f'{work}/job/moss_jobs_3090.json', f'{PC}:{PJ}/moss_jobs.json')
    sh('ssh', PC, f"Start-ScheduledTask -TaskName '{TASK}'")
    time.sleep(30)
    while 'Ready' not in state():
        time.sleep(30)
    for ep in {j['out'].split('/')[2] for j in jobs}:
        os.makedirs(f'{work}/wav/retake', exist_ok=True)
        sh('scp', '-q', '-r', f'{PC}:{PJ}/out/ko/retake/{ep}', f'{work}/wav/retake/', check=False)
Q = json.load(open(f'{work}/wav/qa.json', encoding='utf-8'))
log('끝 — 합격', sum(Q[k].get('ok', False) for k in keys), '/', len(keys))
