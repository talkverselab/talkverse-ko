#!/usr/bin/env python3
"""확정한 새 회화(data/newdlg/reviewed) → 앱 편 JSON(assets/data/dialogues/R<n>/<주제>/<id>.json). 사용자 12-03 「회화만 쓰고 마무리」(uk e30fdbf3).
  python3 tools/newdlg/to_app.py      — 그 뒤 add_lemmas(kiwi) · set_free · usage_catalog · script_publish
L1→R1, L2→R2, L3→R3. 주제(island)는 아래 표(제목·장면을 읽고 정함). 채팅 장면이면 kind=chat, 아니면 short.
턴: rd = tools/rd_ko.py, note = 그 턴에 든 핵심 표현 「표현 = 영어 뜻」, lemmas 는 add_lemmas 가 채움.
편 id 는 n_l1_01 그대로(앱 orderKey 는 id 를 그대로 써서 기존 편 뒤에 온다). 음성·그림은 아직 없음(기기 음성으로 재생). twist = 가운데 턴(밑글 지시문의 「가운데에 작은 사건」 자리, 따로 적은 값이 없어 가운데로 둠).
written_by 는 앱 자료에 넣지 않는다(목록 ~/talkverse/train/written_by/ko.tsv 에만, uk da7bf34e 바로잡음)."""
import glob, json, os, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools')); import rd_ko
I = {}
def put(lv, s):
    for k, v in (x.split(':') for x in s.split()):
        for n in k.split(','):
            a, b = (n.split('-') + [n])[:2]
            for i in range(int(a), int(b) + 1): I[f'n_{lv}_{i:02d}'] = v
put('l1', '1:life 2:work 3-4:friends 5:life 6:work 7:friends 8:survival 9:life 10:travel 11:life 12:survival 13:study 14:work 15:life 16:survival '
          '17:love 18-20:friends 21:life 22:work 23:life 24-26:friends 27:study 28:life 29-30:friends 31:love 32:friends 33-34:culture 35:life '
          '36:friends 37:life 38-40:friends')
put('l2', '1-10:love 11:work 12-15:friends 16-23:love 24:friends 25-26:love 27:friends 28:work 29:love 30:friends')
put('l3', '1-3:survival 4-9:life 10:survival 11-12:travel 13-20:life 21-24:work 25-26:study 27-30:travel 31:culture 32-33:friends 34:life '
          '35:work 36:study 37:work 38:culture 39:work 40:culture')
EMO = {'survival': '🆘', 'love': '💘', 'friends': '🤝', 'life': '🏠', 'travel': '✈️', 'culture': '🎬', 'work': '💼', 'study': '🎓'}
norm = lambda s: re.sub(r'[\s.,!?~…·"\']', '', s)


def main():
    n = 0
    for p in sorted(glob.glob(str(ROOT / 'data/newdlg/reviewed/*.json'))):
        r = json.load(open(p, encoding='utf-8'))
        src = json.load(open(glob.glob(str(ROOT / f"data/newdlg/L*/{r['id']}.json"))[0], encoding='utf-8'))
        reg = 'R' + r['level'][1]; isl = I[r['id']]
        out = ROOT / f'assets/data/dialogues/{reg}/{isl}/{r["id"]}.json'
        old = {t['num']: t for t in json.load(open(out, encoding='utf-8'))['turns']} if out.exists() else {}
        turns = []
        for t in r['lines']:
            notes = [f"{k['expr']} = {k['en']}" for k in r['key'] if norm(k['expr']) and norm(k['expr']) in norm(t['ko'])]
            o = old.get(t['num'], {})
            turns.append({'num': t['num'], 'speaker': t['speaker'], 'ko': t['ko'], 'rd': rd_ko.to_rd(t['ko']),
                          'en': t['en'], 'note': ' · '.join(notes), 'tags': [], 'new': [], 'lemmas': o.get('lemmas', []) if o.get('ko') == t['ko'] else []})
        e = {'id': r['id'], 'region': reg, 'island': isl, 'kind': 'chat' if '채팅' in r['scene'] else 'short', 'draft': False,
             'purpose': [isl], 'domain': [isl], 'title': r['title'], 'emoji': EMO[isl], 'scene': r['scene'], 'speakers': r['speakers'],
             'register': r['register'], 'twist': max(1, len(turns) // 2), 'twist_type': 'mid', 'flags': [], 'kdrama': '', 'expressions': [k['expr'] for k in r['key']],
             'goal': src.get('goal', ''), 'turns': turns}
        if out.exists() and json.load(open(out, encoding='utf-8')).get('free'): e['free'] = True
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(e, ensure_ascii=False, indent=1) + '\n', encoding='utf-8'); n += 1
    print(n, '편 → assets/data/dialogues')


if __name__ == '__main__':
    main()
