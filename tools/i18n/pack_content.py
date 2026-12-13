#!/usr/bin/env python3
"""뜻풀이 번역 원고 → 앱 묶음 assets/data/i18n_content/<코드>.json = {"s": {영어 원문: 번역}}.
  python3 tools/i18n/pack_content.py [--check <코드>]
원고 = data/i18n/content_tr/<코드>/NN.json {"번호": 번역} (번호 = data/i18n/content_chunks/NN.json).
검사: 빈 값·자리표({…}, 색칠 표시는 |번호)가 원문과 다른 것·원문에 없는 한글이 든 것은 뺀다(앱은 영어로 보인다).
--check 는 한 언어만 보고 빠진·걸린 번호를 적어 준다(번역 담당 자체 검사)."""
import json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
HAN = re.compile('[가-힣ㄱ-ㅎㅏ-ㅣ]+')
PH = re.compile(r'\{[^{}]*\}')
MEMO = re.compile(r'^([-~가-힣][-~가-힣 ?!.…,/()]*?)\s*=\s')
ROM = re.compile(r'(?<![A-Za-z])-(eul|reul|eseo|neun|eun|ga|i)\b')


def ph_key(x):
    return '|' + x.rsplit('|', 1)[1] if '|' in x else x


def why(r, tr):
    if not isinstance(tr, str) or not tr.strip(): return 'empty'
    if r['en'] == r.get('ko'): return 'hangul' if HAN.search(tr) else ''  # 편 제목(15번 묶음): 한국어 제목을 옮긴 것 — 한글이 남으면 안 된다
    org = r['en'] + ' ' + r.get('ko', '')
    if any(h not in org for h in HAN.findall(PH.sub('', tr))): return 'hangul'
    if sorted(map(ph_key, PH.findall(r['en']))) != sorted(map(ph_key, PH.findall(tr))): return 'placeholder'
    if ROM.search(tr) and not ROM.search(r['en']): return 'romanized'
    m = MEMO.match(r['en'])  # 메모 「한국어 = 설명」 — 한국어 쪽이 그대로 남아야 한다(번호 밀림도 여기서 걸린다)
    if m and not tr.replace(' ', '').startswith(m.group(1).replace(' ', '')): return 'memo'
    return ''


def main():
    chunks = {p.stem: json.loads(p.read_text(encoding='utf-8')) for p in sorted((ROOT / 'data/i18n/content_chunks').glob('*.json'))}
    total = sum(map(len, chunks.values()))
    only = sys.argv[sys.argv.index('--check') + 1] if '--check' in sys.argv else None
    out = ROOT / 'assets/data/i18n_content'
    out.mkdir(parents=True, exist_ok=True)
    base = ROOT / 'data/i18n/content_tr'
    for d in sorted(p for p in base.iterdir() if p.is_dir()) if base.exists() else []:
        if only and d.name != only: continue
        s, bad = {}, []
        for n, rows in chunks.items():
            f = d / f'{n}.json'
            tr = json.loads(f.read_text(encoding='utf-8')) if f.exists() else {}
            for k, r in rows.items():
                if d.name == 'en' and r['en'] != r.get('ko'): continue  # 영어 묶음은 편 제목만(나머지는 원문이 영어)
                w = why(r, tr.get(k))
                if w: bad.append((n, k, w))
                else: s[r['en']] = tr[k]
        print(f'{d.name}: {len(s)}/{total} · 걸림 {len(bad)}')
        ui = ROOT / f'assets/data/i18n/{d.name}.json'  # 화면 문구와 같은 영어라 원본에서 뺀 것은 화면 번역으로
        if ui.exists():
            u = json.loads(ui.read_text(encoding='utf-8'))['s']
            for r in json.loads((ROOT / 'data/i18n/ui_src.json').read_text(encoding='utf-8'))['s']:
                if r['en'] and r['ko'] in u: s.setdefault(r['en'], u[r['ko']])
            # 화면 원본에서 빠졌지만 영어 원고(tr/en.json)에 남은 회화 편 제목 등(12-13: 새 언어에서 33개가 빠졌던 것)
            en_tr = json.loads((ROOT / 'data/i18n/tr/en.json').read_text(encoding='utf-8'))['s']
            own = json.loads((ROOT / f'data/i18n/tr/{d.name}.json').read_text(encoding='utf-8'))['s'] if (ROOT / f'data/i18n/tr/{d.name}.json').exists() else {}
            for k, v in own.items():
                e = en_tr.get(k)
                if e and v and not HAN.search(v): s.setdefault(e, v)
        if only:
            for n, k, w in bad[:80]: print(f'  {n}.json #{k} {w}')
            continue
        (out / f'{d.name}.json').write_text(json.dumps({'s': s}, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')


if __name__ == '__main__':
    main()
