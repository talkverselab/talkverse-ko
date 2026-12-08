#!/usr/bin/env python3
"""뜻풀이 번역의 한 칸 밀림 찾기: 번호 k 의 번역 길이가 원문 k 보다 원문 k±1 에 더 잘 맞는 줄이
연달아(6줄 이상) 나오면 밀림 후보로 적는다.  python3 tools/i18n/shift_check.py <코드>..."""
import json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]


def check(code):
    src, tr = {}, {}
    for p in sorted((ROOT / 'data/i18n/content_chunks').glob('*.json')):
        src.update({int(k): v['en'] for k, v in json.loads(p.read_text()).items()})
        f = ROOT / f'data/i18n/content_tr/{code}/{p.name}'
        if f.exists(): tr.update({int(k): v for k, v in json.loads(f.read_text()).items()})
    ks = sorted(k for k in src if k in tr)
    ratio = sum(len(tr[k]) for k in ks) / max(1, sum(len(src[k]) for k in ks))
    def err(k, j): return abs(len(tr[k]) - ratio * len(src[j])) / (ratio * len(src[j]) + 8)
    W, runs, last = 12, [], -99
    for i in range(1, len(ks) - W - 1):
        w = ks[i:i + W]
        if w[-1] - w[0] != W - 1: continue
        own = sum(err(k, k) for k in w)
        sh = min(sum(err(k, k + d) for k in w) for d in (-1, 1))
        if sh < own * 0.6 and own > W * 0.25:
            if w[0] <= last + 1 and runs: runs[-1] = (runs[-1][0], w[-1])
            else: runs.append((w[0], w[-1]))
            last = w[-1]
    print(code, f'{len(ks)}줄', '밀림 후보', runs or '없음')


for c in sys.argv[1:]: check(c)
