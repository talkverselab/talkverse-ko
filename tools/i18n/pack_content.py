#!/usr/bin/env python3
"""학습 자료 뜻풀이 번역 원고 → 서버 묶음(한국어앱).

  python3 tools/i18n/pack_content.py            # 묶음만 만들어 수를 본다(build/i18n_content/<코드>.json)
  python3 tools/i18n/pack_content.py --upload   # 서버 script/ko/i18n_content/<코드>.json 에 올린다(R2)

원고 = data/i18n/content_tr/<코드>/*.json {영어 원문: 번역}. 묶음 = {"s": {영어: 번역}} — 고른 언어 것만 앱이 받는다(빌드 없이 반영).
검사: 원본(content_src)에 없는 키·빈 값·자리표({…})가 원문과 다른 것·한글이 원문보다 많이 남은 것은 뺀다(앱은 영어로 보인다).
앱 쪽(뜻풀이 칸에서 묶음을 찾아 바꿔 보이는 것)은 번역이 생길 때 붙인다 — 지금은 도구까지(사용자 12-03).
"""
import glob, json, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HAN = re.compile('[가-힣ㄱ-ㅎㅏ-ㅣ]+')
PH = re.compile(r'\{[^{}]*\}')


def ph_key(x):
    return '|' + x.rsplit('|', 1)[1] if '|' in x else x  # {On|4} 색칠 표시는 번호만 견준다


def main():
    src = {r['en'] for p in glob.glob(str(ROOT / 'data/i18n/content_src/*.json')) for r in json.load(open(p))}
    out_dir = ROOT / 'build/i18n_content'
    out_dir.mkdir(parents=True, exist_ok=True)
    base = ROOT / 'data/i18n/content_tr'
    if not base.exists():
        print('번역 원고가 아직 없습니다 — data/i18n/content_tr/<코드>/<갈래>.json')
        return
    for d in sorted(p for p in base.iterdir() if p.is_dir()):
        s, empty, han, ph = {}, 0, 0, 0
        for p in sorted(d.glob('*.json')):
            for en, tr in json.loads(p.read_text(encoding='utf-8')).items():
                if en not in src: continue
                if not tr: empty += 1; continue
                if any(h not in en for h in HAN.findall(PH.sub('', tr))): han += 1; continue
                if sorted(map(ph_key, PH.findall(en))) != sorted(map(ph_key, PH.findall(tr))): ph += 1; continue
                s[en] = tr
        f = out_dir / f'{d.name}.json'
        f.write_text(json.dumps({'s': s}, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
        print(f'{d.name}: {len(s)}/{len(src)} · 빈 값 {empty} · 한글 남아 뺌 {han} · 자리표 달라 뺌 {ph} · {f.stat().st_size // 1024}KB')
        if '--upload' in sys.argv:
            r = subprocess.run(['npx', '-y', 'wrangler@4', 'r2', 'object', 'put', f'talkverse-art/script/ko/i18n_content/{d.name}.json', '--file', str(f),
                                '--content-type', 'application/json; charset=utf-8', '--remote'], cwd=ROOT, capture_output=True, text=True)
            if r.returncode != 0: sys.exit(f'올리기 실패 {d.name}\n{r.stdout[-300:]}{r.stderr[-300:]}')
            print('  올림')


if __name__ == '__main__':
    main()
