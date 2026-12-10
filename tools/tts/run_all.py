#!/usr/bin/env python3
"""전편 회화 음성 생성 진행기(M6 에서 길게 돈다). 묶음마다: 작업 파일 → PC 생성 → 받아 오기 → 받아쓰기 검사·재생성(두 번까지) → mp4·R2·D1.
  <venv>/bin/python tools/tts/run_all.py <작업폴더> [묶음 크기=12]     끝난 편은 <작업폴더>/done.txt 에 적히고 다시 돌리면 건너뛴다.
PC 쪽은 작업 스케줄러 'TTS job 2060'(run_job.sh)이 돈다 — 참고 음성 2060, 문장 3090. 중간에 멈춰도 있는 파일은 건너뛰고 이어서 한다."""
import glob, json, os, subprocess, sys, time
import ttslib as L
PC = 'Administrator@100.127.143.37'
TASK = os.environ.get('TTS_TASK', 'TTS job 2060'); PJ = os.environ.get('TTS_PCDIR', 'D:/tts_test/job')   # 3090 전용으로 돌릴 때: TTS_TASK='TTS ko 3090' TTS_PCDIR=D:/tts_test/job_ko3090 (작업 파일 이름은 moss_jobs.json)
HERE = os.path.dirname(os.path.abspath(__file__))
work = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 12
os.makedirs(f'{work}/job', exist_ok=True); os.makedirs(f'{work}/wav', exist_ok=True)
log = lambda *a: print(time.strftime('%H:%M:%S'), *a, flush=True)


def sh(*a, check=True, **k):
    return subprocess.run(a, check=check, capture_output=True, text=True, **k)


ENGINE = os.environ.get('TTS_ENGINE', 'moss')   # vox = 문장도 2060 VoxCPM2(참고 음성 복제) — 12-09 uk 「회화 음성 2060 차례」, 3090 안 씀
JOBS = 'vox_jobs.json' if ENGINE == 'vox' else 'moss_jobs.json'
UNTIL = os.environ.get('RUN_UNTIL')  # 'HH:MM' — 이 시각 뒤에는 새 PC 작업을 넣지 않고 끝낸다(다른 언어와 3090 을 나눠 쓸 때, 2026-11-22)


def past_deadline():
    if os.path.exists(f'{work}/STOP'):   # 앞 순서가 3090 을 달라면 `touch <작업폴더>/STOP` → 묶음 경계에서 멈춤(지우고 다시 실행하면 이어받기)
        return True
    if not UNTIL:
        return False
    h, m = map(int, UNTIL.split(':')); now = time.localtime(); left = (h * 60 + m) - (now.tm_hour * 60 + now.tm_min)
    return now.tm_hour < 12 and left <= 0


def pc_run():
    """작업 스케줄러를 돌리고 JOB_END 까지 기다린다."""
    if past_deadline():
        log('마감', UNTIL, '— 새 PC 작업 안 넣고 멈춤(같은 명령으로 이어받기)'); sys.exit(0)
    while 'Ready' not in sh('ssh', PC, "(Get-ScheduledTask -TaskName '" + TASK + "').State", check=False).stdout:
        time.sleep(30)                     # 앞선 작업(참고 음성 등)이 끝날 때까지
    other = 'moss_jobs.json' if ENGINE == 'vox' else 'vox_jobs.json'
    if TASK == 'TTS job 2060':
        sh('ssh', PC, f"Remove-Item D:\\tts_test\\job\\{other} -ErrorAction SilentlyContinue", check=False)   # 남은 다른 엔진 작업 파일이 같이 돌지 않게
    sh('scp', '-q', f'{work}/job/{JOBS}', f'{PC}:{PJ}/{JOBS}')
    sh('ssh', PC, f"Start-ScheduledTask -TaskName '{TASK}'")
    time.sleep(20)
    while True:
        r = sh('ssh', PC, "(Get-ScheduledTask -TaskName '" + TASK + "').State", check=False).stdout
        if 'Ready' in r:
            return
        time.sleep(30)


def fetch(path):
    os.makedirs(os.path.dirname(f'{work}/wav/{path}'), exist_ok=True)
    sh('scp', '-q', '-r', f'{PC}:{PJ}/out/ko/{path}', os.path.dirname(f'{work}/wav/{path}') + '/', check=False)


# 회화 파일에 emotion/segs 가 있는데 계획이 없는 편은 자동 계획(plan_from_dialogue.py)
sh(sys.executable, f'{HERE}/plan_from_dialogue.py', '--missing')
done = set(open(f'{work}/done.txt').read().split()) if os.path.exists(f'{work}/done.txt') else set()
only = os.environ.get('TTS_ONLY', '')   # 편 이름 앞부분으로 거르기(예: TTS_ONLY=l0_)
ids = [e for e in L.planned() if e not in done and e.startswith(only)]
log('남은 편', len(ids))
for i in range(0, len(ids), N):
    eps = ids[i:i + N]
    sh(sys.executable, f'{HERE}/make_jobs.py', f'{work}/job', *eps)
    if ENGINE == 'vox':   # 같은 작업 목록(out·text·reference)을 VoxCPM2 가 읽는다 — language 칸은 무시됨
        os.replace(f'{work}/job/moss_jobs.json', f'{work}/job/vox_jobs.json')
    pc_run()
    for ep in eps:
        fetch(ep)
    for rnd in range(int(os.environ.get('TTS_TRIES', '2')) + 1):   # 재생성 2차까지(uk 12-03) + 마지막 한 번은 받아 온 판 고르기만, 그 뒤 미달은 가장 나은 판
        # whisper 가 한 파일에서 멈추는 일이 있어(일본어 7시간) 편별 하위 프로세스 + 600초 제한. 넘기면 그 편 재생성본은 버리고 넘어간다.
        tot = 0
        for ep in eps:
            try:
                r = subprocess.run([sys.executable, f'{HERE}/qa.py', f'{work}/wav', ep, '--jobs', f'{work}/job/qa_{ep}.json'], capture_output=True, text=True, timeout=600)
                log(r.stdout.strip() or r.stderr.strip()[-200:])
            except subprocess.TimeoutExpired:
                log('TIMEOUT', ep)
                for f in glob.glob(f'{work}/wav/retake/{ep}/*.wav'):
                    os.remove(f)
        jobs = []
        for ep in eps:
            p = f'{work}/job/qa_{ep}.json'
            if os.path.exists(p):
                jobs += json.load(open(p)); os.remove(p)
        tot = len(jobs)
        if tot == 0:
            break
        json.dump(jobs, open(f'{work}/job/{JOBS}', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
        pc_run()
        for ep in eps:
            fetch(f'retake/{ep}')
    for ep in eps:
        r = sh(sys.executable, f'{HERE}/pack.py', f'{work}/wav', ep, '--upload', check=False)
        if r.returncode:
            log('실패', ep, (r.stderr or r.stdout)[-300:]); continue
        log(r.stdout.strip()); open(f'{work}/done.txt', 'a').write(ep + '\n')
log('끝')
