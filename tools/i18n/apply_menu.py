#!/usr/bin/env python3
"""uk 화면 문구 번역표(~/talkverse/_shared/menu, 12-04) → data/i18n/tr/<code>.json. 쓰는 법 = 그 폴더 README.md.
  python3 tools/i18n/apply_menu.py      그 뒤 pack_ui.py
shared 먼저, app/ko 가 우선. 원문(ko)이 우리 ui_src 에 있는 것만. 값 "" = 일부러 비움 → 지금 번역 그대로 둔다(숨김·영어 대체는 지금 동작).
우리 검사(pack_ui.ok: 자리표·한글 남김)에 걸리는 표 값은 쓰지 않고 목록으로 보여 줌 — 표는 고치지 않고 uk 에 알린다."""
import json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
T = Path.home() / 'talkverse/_shared/menu'
sys.path.insert(0, str(ROOT / 'tools/i18n')); from pack_ui import ok


def main():
    src = [r['ko'] for r in json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s']]
    total, bad = {}, []
    for p in sorted((ROOT / 'data/i18n/tr').glob('*.json')):
        c = p.stem
        tab = {}
        for f in (T / 'shared' / f'{c}.json', T / 'app/ko' / f'{c}.json'):
            if f.exists():
                tab.update(json.loads(f.read_text(encoding='utf-8')))
        s = json.loads(p.read_text(encoding='utf-8'))['s']
        n = hit = empty = 0
        for k in src:
            if k not in tab:
                continue
            v = tab[k]
            if v == '':
                empty += 1; continue
            if not ok(k, v):
                bad.append((c, k, v)); continue
            hit += 1
            if s.get(k) != v:
                s[k] = v; n += 1
        p.write_text(json.dumps({'s': {k: s[k] for k in sorted(s)}}, ensure_ascii=False, indent=0) + '\n', encoding='utf-8')
        print(f'{c}: 표에 있음 {hit}/{len(src)} · 바뀜 {n} · 빈 값 {empty}')
    print('검사에 걸려 안 쓴 표 값', len(bad))
    for c, k, v in bad[:60]:
        print(' ', c, '|', k[:50].replace('\n', ' '), '|', v[:60].replace('\n', ' '))


if __name__ == '__main__':
    main()
