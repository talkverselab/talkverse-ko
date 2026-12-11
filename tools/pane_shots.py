#!/usr/bin/env python3
"""두 화면 확인 스크린샷: integration_test/two_pane_test.dart 를 flutter drive 로 돌리며
'SHOT:<이름>' 줄이 나올 때마다 xcrun simctl io screenshot 으로 찍는다(한자유니버스 tools/store_shots.py 와 같음).
사용: python3 tools/pane_shots.py <UDID> <출력폴더> [대상 테스트]"""
import os, subprocess, sys

udid, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
env = dict(os.environ, PATH='/opt/homebrew/bin:' + os.environ.get('PATH', ''))
cmd = ['flutter', 'drive', '--driver=test_driver/integration_test.dart',
       '--target=' + (sys.argv[3] if len(sys.argv) > 3 else 'integration_test/two_pane_test.dart'), '-d', udid] + os.environ.get('DRIVE_ARGS', '').split()
import re, threading
done = set()
lock = threading.Lock()


def handle(line):
    m = re.search(r'SHOT:(\w+)', line)
    if not m:
        return
    name = m.group(1)
    with lock:
        if name in done:
            return
        done.add(name)
    path = os.path.join(out, name + '.png')
    r = subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', '--type=png', path], check=False)
    if r.returncode != 0 or not os.path.exists(path):  # 화면이 둘인 기기(iPhone Duo)는 화면을 골라 줘야 한다
        subprocess.run(['xcrun', 'simctl', 'io', udid, 'screenshot', '--display=1', '--type=png', path], check=False)
    print(f'>>> saved {path}', flush=True)


# 새 Flutter·iOS 에서는 앱 print 가 flutter drive 출력으로 안 넘어온다 → 시뮬레이터 로그도 함께 읽는다
logp = subprocess.Popen(['xcrun', 'simctl', 'spawn', udid, 'log', 'stream', '--style', 'compact',
                         '--predicate', 'eventMessage CONTAINS "SHOT:" OR eventMessage CONTAINS "OVERFLOW:" OR eventMessage CONTAINS "ERROR:" OR eventMessage CONTAINS "SWEEP_START"'],
                        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)


def follow_log():
    for line in logp.stdout:
        sys.stdout.write('[simlog] ' + line); sys.stdout.flush()
        handle(line)


threading.Thread(target=follow_log, daemon=True).start()
p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, text=True, bufsize=1,
                     cwd=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for line in p.stdout:
    sys.stdout.write(line); sys.stdout.flush()
    handle(line)
rc = p.wait()
logp.terminate()
sys.exit(rc)
