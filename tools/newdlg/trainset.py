#!/usr/bin/env python3
"""바꿔쓰기 학습셋(uk 공지 172447bd·7c5e357c) — 검토 끝난 새 회화(data/newdlg/reviewed) + 젬마 출력(para) → JSONL.
  python3 tools/newdlg/trainset.py
쓰는 곳: data/train/paraphrase/ko.jsonl(공개 저장소라 .gitignore — 커밋하지 않음) + M6 공용 ~/talkverse/train/paraphrase/ko.jsonl.
한 줄 = 회화 한 턴. source g=젬마 그대로 · gc=젬마를 Claude 가 고침 · d=밑글 그대로. 버린 변형은 why 와 함께."""
import glob, json, os, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / 'data/newdlg'
OUT = ROOT / 'data/train/paraphrase'
SHARE = Path.home() / 'talkverse/train/paraphrase'
SRC = {'젬마 그대로': 'g', '젬마를 Claude 가 고침': 'gc', '밑글': 'd'}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rows, n = [], {'g': 0, 'gc': 0, 'd': 0, 'drop': 0}
    for f in sorted(glob.glob(str(D / 'reviewed/*.json'))):
        r = json.load(open(f))
        pp = D / 'para' / Path(f).name
        para = {x['num']: x.get('alt') for x in json.load(open(pp))['lines']} if pp.exists() else {}
        date = json.load(open(pp)).get('at', '')[:10] if pp.exists() else ''
        for t in r['lines']:
            s = SRC.get(t.get('from', ''), 'd')
            n[s] += 1
            n['drop'] += len(t.get('dropped', []))
            row = {'lang': 'ko', 'dialogue': r['id'], 'turn': t['num'], 'level': r.get('level'), 'speaker': t.get('speaker'),
                   'base': t.get('draft', t['ko']), 'en': t.get('en', ''), 'variants': para.get(t['num']),
                   'final': t['ko'], 'source': s,
                   'dropped': [{'text': d['alt'], 'why': d.get('why', '')} for d in t.get('dropped', [])],
                   'model': r.get('para_model', 'gemma4:31b-it-qat'), 'date': date}
            if s == 'gc':
                row['edited_from'] = t.get('picked') or (para.get(t['num']) or [None])[0]
            rows.append(row)
    p = OUT / 'ko.jsonl'
    p.write_text(''.join(json.dumps(x, ensure_ascii=False) + '\n' for x in rows), encoding='utf-8')
    prompt = OUT / 'PROMPT_ko.md'
    if not prompt.exists():
        import importlib.util
        spec = importlib.util.spec_from_file_location('gp', ROOT / 'tools/newdlg/gemma_para.py')
        src = (ROOT / 'tools/newdlg/gemma_para.py').read_text(encoding='utf-8')
        prompt.write_text('# 젬마 바꿔쓰기 지시문 — 한국어 (2026-12-03)\n\n모델 gemma4:31b-it-qat, temperature 0.7, 한 편씩.\n\n```python\n'
                          + src[src.find('LV = '):src.find('def ask')] + '```\n\n사용자 메시지: 레벨·장면·말투·핵심 표현·대사(번호 화자: 본문).\n', encoding='utf-8')
    SHARE.mkdir(parents=True, exist_ok=True)
    shutil.copy(p, SHARE / 'ko.jsonl')
    shutil.copy(prompt, SHARE / 'PROMPT_ko.md')
    print(f"바꿔쓰기 학습셋 — {len(rows)}줄(g {n['g']} · gc {n['gc']} · d {n['d']} · 버린 변형 {n['drop']}) → {p.relative_to(ROOT)} + {SHARE}")


if __name__ == '__main__':
    main()
