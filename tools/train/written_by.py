#!/usr/bin/env python3
"""글쓴이 표시(uk 공지 da7bf34e, 사용자 12-03 「클로드로만 쓴건 표시하라고」) — 자료에 written_by 칸을 달고 편 목록을 만든다.
  python3 tools/train/written_by.py
c = Claude 밑글 그대로 · cg = Claude 밑글 + 바꿔쓰기 모델 · x = 다른 모델이 쓴(다시 쓴) 회화 · h = 사람 · ? = 모름(추측 금지).
근거:
- 앱 회화 250편: data/review/dialogue_review.json 의 grok_rewrite 기록(+ data/review/<id>_grok_rewrite.md)이 있으면 x(Claude 초안을 Grok 이 「유지 금지」로 다시 씀), 없으면 ?.
- 새 회화 110편: data/newdlg/para/<id>.json 이 있으면 cg, 없으면 c(12-03 젬마 중지 뒤 Claude 밑글 본문).
- L0 문장: _meta 「Claude 초안을 스스로 한 번 훑은 판」 → c.
- 언어감각 과정: 들어온 뒤 한 번도 다시 쓰지 않음(커밋 357fb30 「Claude 초안·Grok 재작성 예정」) → c.
- TOPIK 말하기 연습: 이 세션 Claude 가 씀(c10227d) → c.
학습자 화면·공개 페이지에는 쓰지 않는다. 편 목록 = ~/talkverse/train/written_by/ko.tsv(공개 저장소라 커밋하지 않음)."""
import glob, json, os
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path.home() / 'talkverse/train/written_by/ko.tsv'


def save(p, d):
    """원래 파일 모양(들여쓰기·한 줄)을 그대로 따라 쓴다 — 바뀐 칸만 diff 에 보이게."""
    import re
    raw = Path(p).read_text(encoding='utf-8')
    m = re.match(r'[\[{]\n( +)', raw)
    txt = json.dumps(d, ensure_ascii=False, indent=len(m[1])) if m else json.dumps(d, ensure_ascii=False, separators=(',', ':') if '":' in raw[:200] and '": ' not in raw[:200] else None)
    Path(p).write_text(txt + ('\n' if raw.endswith('\n') else ''), encoding='utf-8')


def main():
    rows, n = [], Counter()
    rv = json.loads((ROOT / 'data/review/dialogue_review.json').read_text(encoding='utf-8'))
    for p in sorted(glob.glob(str(ROOT / 'assets/data/dialogues/**/*.json'), recursive=True)):
        raw = Path(p).read_text(encoding='utf-8'); e = json.loads(raw)
        wb = 'x' if rv.get(e['id'], {}).get('grok_rewrite') and (ROOT / f"data/review/{e['id']}_grok_rewrite.md").exists() else '?'
        if e.get('written_by') != wb:
            e['written_by'] = wb; save(p, e)
        rows.append((e['id'], e['region'], len(e['turns']), wb, 'y')); n[('회화', wb)] += 1
    para = {Path(x).stem for x in glob.glob(str(ROOT / 'data/newdlg/para/*.json'))}
    for p in sorted(glob.glob(str(ROOT / 'data/newdlg/L*/*.json'))):
        e = json.load(open(p, encoding='utf-8')); wb = 'cg' if e['id'] in para else 'c'
        e['written_by'] = wb; save(p, e)
        r = ROOT / 'data/newdlg/reviewed' / Path(p).name
        if r.exists():
            d = json.load(open(r, encoding='utf-8')); d['written_by'] = wb; save(r, d)
        rows.append((e['id'], e['level'], len(e['turns']), wb, 'n')); n[('새 회화', wb)] += 1
    p = ROOT / 'assets/data/sentences/ko_l0_sentences.json'; d = json.load(open(p, encoding='utf-8'))
    for s in d['sets']:
        s['written_by'] = 'c'; rows.append((s['id'], 'L0', len(s['sentences']), 'c', 'y')); n[('L0 문장', 'c')] += 1
    save(p, d)
    p = ROOT / 'assets/data/grammar/sense_course.json'; d = json.load(open(p, encoding='utf-8'))
    for lv in d['levels']:
        for ls in lv['lessons']:
            ls['written_by'] = 'c'; rows.append((ls['id'], 'sense', len(ls.get('sentences', [])), 'c', 'y')); n[('언어감각', 'c')] += 1
    save(p, d)
    p = ROOT / 'assets/data/topik/practice_ko.json'; d = json.load(open(p, encoding='utf-8'))
    for t in d['topics']:
        t['written_by'] = 'c'; rows.append((t['id'], f"TOPIK {t.get('level', '')}".strip(), len(t.get('basic', []) or []) + len(t.get('upgraded', []) or []), 'c', 'y')); n[('TOPIK', 'c')] += 1
    save(p, d)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text('id\t구간\t줄 수\twritten_by\t앱\n' + ''.join('\t'.join(map(str, r)) + '\n' for r in rows), encoding='utf-8')
    for k, v in sorted(n.items()): print(k, v)
    print(OUT, len(rows), '줄')


if __name__ == '__main__':
    main()
