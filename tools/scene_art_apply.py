#!/usr/bin/env python3
"""장면 컷을 서버에 올린 편의 원고에 그림 연결(art)을 넣는다.
두 턴마다 컷 하나: turns[0]=cut1, turns[2]=cut2 … (옛 250편과 같은 규칙). data/review/art/<편>/cutN.jpg 가 있는 컷만.
사용: python3 tools/scene_art_apply.py [--review opus-1211] 편id …
  --review 를 주면 편 항목에 "art_review" 를 적고 ~/talkverse/READY/ko_scene_unreviewed.tsv 에 한 줄 남긴다
  (Fable 리뷰 없이 올린 편 — 규칙 ~/talkverse/READY/scene_unreviewed.md).
  --tsv-only: 원고는 그대로 두고 tsv 줄만(푸시한 때 기록 — 원고 art 는 매니페스트에 뜬 뒤에).
  --manifest: 서버 장면 매니페스트에 컷이 다 뜬 편만 원고에 넣는다."""
import glob, json, math, os, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TSV = os.path.expanduser('~/talkverse/READY/ko_scene_unreviewed.tsv')

args = sys.argv[1:]
tsv_only = '--tsv-only' in args
use_manifest = '--manifest' in args
args = [a for a in args if a not in ('--tsv-only', '--manifest')]
review = None
if args[:1] == ['--review']:
    review, args = args[1], args[2:]
if not args:
    sys.exit(__doc__)
onserver = None
if use_manifest:
    import urllib.request
    req = urllib.request.Request('https://auth.talkverse.uk/art/ko/scene/manifest', headers={'User-Agent': 'Dart/3.9 (dart:io)'})
    onserver = {(it['episode'], it['cut']) for it in json.load(urllib.request.urlopen(req, timeout=60))['items']}

for eid in args:
    paths = glob.glob(os.path.join(ROOT, 'assets/data/dialogues/*/*', eid + '.json'))
    if len(paths) != 1:
        print(eid, '원고 없음'); continue
    p = paths[0]
    d = json.load(open(p, encoding='utf-8'))
    already_tagged = os.path.exists(TSV) and any(l.split('\t')[0] == eid for l in open(TSV, encoding='utf-8'))
    n = math.ceil(len(d['turns']) / 2)
    cuts = []
    for k in range(n):
        if os.path.exists(os.path.join(ROOT, 'data/review/art', eid, f'cut{k + 1}.jpg')):
            d['turns'][2 * k]['art'] = f'scene/ko/{eid}/cut{k + 1}'
            cuts.append(k + 1)
    if len(cuts) != n:
        print(eid, f'컷 {len(cuts)}/{n} — 건너뜀'); continue
    if onserver is not None and any((eid, k) not in onserver for k in cuts):
        print(eid, '서버 매니페스트에 아직 없음 — 건너뜀'); continue
    d.pop('hidden', None)   # 그림이 다 붙으면 숨김을 푼다(심사 동안 그림 없는 편은 hidden — 12-11)
    if tsv_only:
        pass
    elif review:
        d['art_review'] = review
    if not tsv_only:
        with open(p, 'w', encoding='utf-8') as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=1) + '\n')
    if review and not already_tagged:
        new = not os.path.exists(TSV)
        with open(TSV, 'a', encoding='utf-8') as f:
            if new:
                f.write('episode\tcuts\tpushed_at\treviewed_by\tnote\n')
            f.write(f"{eid}\t{n}\t{time.strftime('%Y-%m-%d %H:%M')}\t{review.split('-')[0]}\tFable 리뷰 없음\n")
    print(eid, ('tsv 만' if tsv_only else f'art {n}컷') + (f' · {review}' if review else ''))
