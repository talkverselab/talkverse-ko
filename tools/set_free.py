#!/usr/bin/env python3
"""회화 편 무료 표시(`free`)를 편 파일에 찍는다 — vi 와 같은 무료 범위(사용자 12-03 「vi와 같게」, vi 12d7987).

  L0 = 자주 쓰는 문장(회화 아님, 전부 무료 — 이 도구와 무관)
  L1 = R0+R1 편: 주제(island)마다 편 순서(앱 orderKey)대로 앞 절반(올림)을 무료
  L2(R2)·L3(R3)·L4(R4) = 다섯 편씩 — 주제를 돌아가며 각 주제의 첫 편부터 골라 다섯
앱은 편 파일의 free 만 본다(lib/data/entitlement.dart). 파일이 바뀌므로 tools/script_publish.py --publish 로 올리면 깔린 앱도 바뀐다.
편을 새로 넣으면 이 도구를 다시 돌린다(이미 정해진 무료 편은 되도록 그대로 남는다 — 순서상 앞쪽이 무료).

  python3 tools/set_free.py          # 바뀔 것만 본다
  python3 tools/set_free.py --write  # 편 파일에 쓴다
"""
import glob, json, math, re, sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ISL = ['survival', 'love', 'friends', 'life', 'travel', 'culture', 'work', 'study']  # 앱 DramaService.islands 순서
ORD = {'s': 0, 'a': 1, 'b': 2, 'c': 3}


def okey(i):
    m = re.search(r'_([abcs])(\d+)$', i)
    return f'{ORD[m.group(1)]}{int(m.group(2)):02d}' if m else i


def main():
    eps = {}
    for f in glob.glob(str(ROOT / 'assets/data/dialogues/R[0-4]/*/*.json')):
        j = json.loads(Path(f).read_text(encoding='utf-8'))
        eps[f] = j
    free = set()
    # L1 = R0 + R1, 주제별 앞 절반
    by = defaultdict(list)
    for f, j in eps.items():
        if j['region'] in ('R0', 'R1'):
            by[j.get('island', '')].append((j['region'], okey(j['id']), f))
    for isl, xs in by.items():
        xs.sort()
        free |= {f for _, _, f in xs[:math.ceil(len(xs) / 2)]}
    # L2~L4 = 다섯 편씩, 주제를 돌아가며
    for r in ('R2', 'R3', 'R4'):
        q = defaultdict(list)
        for f, j in eps.items():
            if j['region'] == r:
                q[j.get('island', '')].append((okey(j['id']), f))
        for v in q.values():
            v.sort()
        pick, k = [], 0
        while len(pick) < 5 and any(len(v) > k for v in q.values()):
            for isl in ISL + sorted(set(q) - set(ISL)):
                if len(q.get(isl, [])) > k and len(pick) < 5:
                    pick.append(q[isl][k][1])
            k += 1
        free |= set(pick)
    chg = 0
    for f, j in sorted(eps.items()):
        want = f in free
        if bool(j.get('free')) != want:
            chg += 1
            if want:
                j['free'] = True
            else:
                j.pop('free', None)
            if '--write' in sys.argv:
                Path(f).write_text(json.dumps(j, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    cnt = defaultdict(lambda: [0, 0])
    for f, j in eps.items():
        lv = 'L1' if j['region'] in ('R0', 'R1') else 'L' + j['region'][1]
        cnt[lv][0] += f in free
        cnt[lv][1] += 1
    print(' · '.join(f'{k} 무료 {a}/{b}' for k, (a, b) in sorted(cnt.items())), f'— 바뀜 {chg}', '(씀)' if '--write' in sys.argv else '(보기만)')


main()
