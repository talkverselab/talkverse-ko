#!/usr/bin/env python3
"""엔진이 섞인 편에서 바꾼 조각의 목소리가 튀는지 잰다(12-10 uk — MOSS 로 바꾼 조각 vs 같은 편·같은 목소리의 VoxCPM 조각).
  <venv>/bin/python tools/tts/voice_match.py <wav폴더> <백업폴더> <조각키>...
조각마다: 음높이(F0 중앙값, 반음) 차이와 음색(MFCC 2~20 평균) 거리를 같은 목소리 다른 조각들의 평균과 견준다.
기준선 = 같은 자리의 원래(백업) 판이 같은 견줌에서 낸 값. 출력 JSON 한 줄씩: key, voice, n(견준 조각 수), st(반음 차), dist, base_st, base_dist, flag.
flag = 반음 차 2 이상 또는 음색 거리가 같은 목소리 조각끼리 거리의 평균+2표준편차 초과(사람이 들어 볼 후보)."""
import json, sys
import numpy as np, librosa
sys.path.insert(0, __import__('os').path.dirname(__file__))
import ttslib as L


def feat(f):
    y, sr = librosa.load(f, sr=16000)
    y, _ = librosa.effects.trim(y, top_db=35)
    f0, vo, _ = librosa.pyin(y, fmin=70, fmax=450, sr=sr)
    f0 = f0[vo] if vo is not None else np.array([])
    st = float(12 * np.log2(np.median(f0) / 100)) if len(f0) > 5 else None
    m = librosa.feature.mfcc(y=y, sr=sr, n_mfcc=20)[1:].mean(axis=1)
    return st, m


def main():
    wav, bak, keys = sys.argv[1], sys.argv[2], sys.argv[3:]
    for k in keys:
        ep, name = k.split('/')
        segs = {f: v for f, v, _, _ in L.seg_files(ep)}
        v = segs[name]
        peers = [f for f, vv in segs.items() if vv == v and f != name and f'{ep}/{f}' not in keys]
        P = [feat(f'{wav}/{ep}/{f}') for f in peers]
        if len(P) < 2:
            print(json.dumps({'key': k, 'voice': v, 'n': len(P), 'flag': None}, ensure_ascii=False)); continue
        ms = np.array([p[1] for p in P]); c = ms.mean(axis=0)
        sts = [p[0] for p in P if p[0] is not None]; cst = float(np.median(sts)) if sts else None
        pd = np.linalg.norm(ms - c, axis=1); lim = float(pd.mean() + 2 * pd.std())
        def cmp(f):
            s, m = feat(f)
            return (None if s is None or cst is None else round(s - cst, 2)), round(float(np.linalg.norm(m - c)), 2)
        st, d = cmp(f'{wav}/{k}'); bst, bd = cmp(f'{bak}/{k}')
        flag = (st is not None and abs(st) >= 2) or d > lim
        print(json.dumps({'key': k, 'voice': v, 'n': len(P), 'st': st, 'dist': d, 'lim': round(lim, 2), 'base_st': bst, 'base_dist': bd, 'flag': bool(flag)}, ensure_ascii=False), flush=True)


if __name__ == '__main__':
    main()
