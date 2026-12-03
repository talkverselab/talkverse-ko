#!/usr/bin/env python3
"""MOSS 로 나중에 만들 줄 표시(uk 공지 58b2f1a1, 사용자 「moss tts음성 작업할거는 다 표시해두고 몇일뒤 한번에」).
  python3 tools/newdlg/moss_pending.py   → ~/talkverse/train/moss_pending/ko.tsv (편id·턴·목소리 m/f·본문·까닭, 탭 구분)
대상 = 앱 회화 가운데 녹음 목록(data/tts/audio_ko.json)에 없는 턴 → 까닭 new(새 회화) / redo(옛 편인데 빠짐).
목소리 = 화자 역할 이름으로 가림(엄마·누나·여자 친구… → f, 아빠·형·남자 친구… → m). 역할로 알 수 없으면 ?(추측 금지).
그 줄은 앱에서 기기 TTS 로 나온다."""
import glob, json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
OUT = Path.home() / 'talkverse/train/moss_pending/ko.tsv'
F = ('엄마', '누나', '언니', '여동생', '딸', '아내', '여자', '할머니', '큰엄마', '손녀', '어머니', '여사친')
M = ('아빠', '형', '오빠', '남동생', '아들', '남편', '남자', '할아버지', '아버지', '남사친')
NAMES_F = {'지민', '수아', '예린', '서연', '하은', '유나', '채원', '지우', '소희', '다은', '나래', '보람', '민지', '하린', '유진', '세영', '수빈', '가영', '혜진', '아름', '은지', '소연', '지은', '지수', '수진', '서아'}
NAMES_M = {'현우', '민준', '도윤', '태오', '준호', '건우', '승민', '재현', '동현', '지훈', '지호', '성민', '태민', '우진', '재원', '승우', '경수', '민호', '하준', '태현', '서준', '마크', '민수'}


def voice(role):
    r = role.replace(' ', '')
    if r in NAMES_F or any(w in r for w in F): return 'f'
    if r in NAMES_M or any(w in r for w in M): return 'm'
    return '?'


def main():
    a = json.load(open(ROOT / 'data/tts/audio_ko.json', encoding='utf-8'))
    rows = []
    for p in sorted(glob.glob(str(ROOT / 'assets/data/dialogues/R*/*/*.json'))):
        e = json.load(open(p, encoding='utf-8'))
        have = {x['turn'] for x in a.get(e['id'], [])}
        for t in e['turns']:
            if t['num'] in have: continue
            why = 'new' if e['id'].startswith('n_') else 'redo'
            rows.append((e['id'], t['num'], voice(e['speakers'].get(t['speaker'], '')), re.sub(r'\s+', ' ', t['ko']), why))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(''.join('\t'.join(map(str, r)) + '\n' for r in rows), encoding='utf-8')
    from collections import Counter
    print(OUT, len(rows), '줄', Counter(r[4] for r in rows), Counter(r[2] for r in rows))


if __name__ == '__main__':
    main()
