#!/usr/bin/env python3
"""번역 원본(content_src) → 번호 붙은 묶음 data/i18n/content_chunks/NN.json = {"번호": {"en", "ko"}}.
이번에 옮기는 갈래 = 회화(대사 뜻·메모·목적)와 낱말 뜻풀이(uk 12-04). 문법 설명·TOPIK 은 아직.
번역 원고 = data/i18n/content_tr/<코드>/NN.json {"번호": "번역"}."""
import json, shutil
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
AREAS = ['words', 'freq', 'vocab', 'hanja', 'sentences', 'dialogues']
N = 700


def main():
    rows = [r for a in AREAS for r in json.loads((ROOT / f'data/i18n/content_src/{a}.json').read_text(encoding='utf-8'))]
    out = ROOT / 'data/i18n/content_chunks'
    shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True)
    for i in range(0, len(rows), N):
        d = {str(j + 1): rows[j] for j in range(i, min(i + N, len(rows)))}
        (out / f'{i // N + 1:02d}.json').write_text(json.dumps(d, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
    print(len(rows), '문장 ·', (len(rows) + N - 1) // N, '묶음 ·', f"{sum(len(r['en']) for r in rows):,}글자")


if __name__ == '__main__':
    main()
