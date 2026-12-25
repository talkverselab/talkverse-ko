#!/usr/bin/env python3
"""토크버스 필수 회화(data/newdlg/TV/tv_*.json) 가운데 확정(confirmed)한 편 → 앱 편 JSON(assets/data/dialogues/R<n>/<주제>/<id>.json).
  python3 tools/newdlg/tv_to_app.py   — 그 뒤 add_lemmas(kiwi) · set_free · usage_catalog · script_publish
새 회화 to_app.py 와 같은 꼴. 턴의 note 는 원고에 적은 것을 그대로, 주제(island)는 아래 표. 음성·그림은 아직 없음(기기 음성으로 재생)."""
import glob, json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools')); import rd_ko
ISL = {'tv_01': 'life', 'tv_02': 'friends', 'tv_03': 'friends', 'tv_04': 'survival', 'tv_05': 'life', 'tv_06': 'friends', 'tv_07': 'friends', 'tv_08': 'friends', 'tv_09': 'life', 'tv_10': 'friends', 'tv_11': 'life'}
EMO = {'tv_01': '🔢', 'tv_02': '⏰', 'tv_03': '📅', 'tv_04': '💰', 'tv_05': '🏠', 'tv_06': '👪', 'tv_07': '🙋', 'tv_08': '🎂', 'tv_09': '🔌', 'tv_10': '🔭', 'tv_11': '💕'}
n = 0
for p in sorted(glob.glob(str(ROOT / 'data/newdlg/TV/tv_*.json'))):
    r = json.load(open(p, encoding='utf-8'))
    if not r.get('confirmed') or r['id'] not in ISL: continue
    reg = 'R' + r['level'][1]; isl = ISL[r['id']]
    out = ROOT / f'assets/data/dialogues/{reg}/{isl}/{r["id"]}.json'
    prev = json.load(open(out, encoding='utf-8')) if out.exists() else {}
    old = {t['num']: t for t in prev.get('turns', [])}
    turns = []
    for t in r['turns']:
        o = old.get(t['num'], {}); same = o.get('ko') == t['ko']
        x = {'num': t['num'], 'speaker': t['speaker'], 'ko': t['ko'], 'rd': rd_ko.to_rd(t['ko']), 'en': t['en'], 'note': t.get('note', ''),
             'tags': [], 'new': [], 'lemmas': o.get('lemmas', []) if same else []}
        if same and o.get('art'): x['art'] = o['art']
        turns.append(x)
    e = {'id': r['id'], 'region': reg, 'island': isl, 'kind': 'chat' if '메시지' in r['scene'] else 'short', 'draft': False,
         'purpose': [isl], 'domain': [isl], 'title': r['title'], 'emoji': EMO[r['id']], 'scene': r['scene'], 'speakers': r['speakers'],
         'register': r['register'], 'twist': max(1, len(turns) // 2), 'twist_type': 'mid', 'flags': [], 'kdrama': '', 'expressions': [],
         'goal': r.get('goal', ''), 'series': r.get('series', ''), 'turns': turns}
    e['free'] = True  # 추천 회화는 맛보기 — 무료(set_free.py 는 돌리면 이 표시를 지우니 다시 이 도구를 돌린다)
    for k in ('art_review',):
        if prev.get(k): e[k] = prev[k]
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(e, ensure_ascii=False, indent=1) + '\n', encoding='utf-8'); n += 1
print(n, '편 → assets/data/dialogues')
