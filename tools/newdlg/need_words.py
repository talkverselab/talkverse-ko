#!/usr/bin/env python3
"""새 회화(12-03)용: 레벨별로 아직 못 만난 학습 낱말 목록. <kiwi python> tools/newdlg/need_words.py ~/corpus_ko/kr/morph_counts.csv [새회화 폴더…]
진행률(progress_ko.py)과 같은 낱말 나누기·같은 분류 결과(data/review/cliff_classify_ko.csv)를 쓴다. 새 회화 폴더(레벨 하위 폴더 data/newdlg, 또는 검토본 data/newdlg/reviewed)의 JSON 도 「만난 낱말」에 더해 남은 낱말을 다시 센다."""
import csv, glob, json, os, sys, importlib.util
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
spec = importlib.util.spec_from_file_location('p', os.path.join(ROOT, 'tools/review/progress_ko.py'))
src = open(spec.origin, encoding='utf-8').read().split('GOAL = {')[0]   # 낱말 나누기·분류까지만 실행
sys.argv = [sys.argv[0], sys.argv[1], '/dev/null'] + sys.argv[2:]
g = {'__file__': spec.origin}; exec(compile(src, spec.origin, 'exec'), g)
extra = sys.argv[3:]
cum = set(); prev = 0; out = {}
for l, end in g['ENDS'][:4]:
    seen = set(g['seen'][l])
    for d in extra:
        for p in glob.glob(os.path.join(d, l, '*.json')) + glob.glob(os.path.join(d, '*.json')):
            e = json.load(open(p, encoding='utf-8'))
            rows = e.get('turns') or e.get('lines')
            if not rows or e.get('level', l) != l: continue
            seen |= {w for t in rows for w in g['toks'](t['ko'])}
    cum |= seen
    ws = g['keep'][prev:end]; prev = end
    learn = [r for r in ws if not g['excluded'](r)]
    need = [f"{r['word']}/{r['pos']}" for r in learn if r['word'] not in cum]
    goal = round(len(learn) * 0.95); have = len(learn) - len(need)
    out[l] = {'learn': len(learn), 'have': have, 'goal': goal, 'need': need}
    print(l, f'학습 {len(learn)} 만남 {have} 목표 {goal} 남음 {max(goal - have, 0)}', file=sys.stderr)
json.dump(out, open(os.path.join(ROOT, 'data/newdlg/need_words.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
