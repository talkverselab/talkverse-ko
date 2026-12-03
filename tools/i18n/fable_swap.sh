#!/bin/bash
# tools/i18n/fable_swap.sh <code> <한국어 언어 이름> — Fable 번역을 tr/ 로 옮기고 묶음·커밋
set -e; cd ~/talkverse/ko; c=$1
python3 - "$c" <<'PY'
import json,sys,re
sys.path.insert(0,'tools/i18n'); from pack_ui import ok
c=sys.argv[1]; src=[r['ko'] for r in json.load(open('data/i18n/ui_src.json'))['s']]
d=json.load(open(f'data/i18n/tr_fable/{c}.json'))['s']
bad=[k for k in src if not d.get(k) or not ok(k,d[k])]
print(c,'missing/bad',len(bad),bad[:3])
json.dump({'s':{k:d[k] for k in sorted(d)}},open(f'data/i18n/tr/{c}.json','w'),ensure_ascii=False,indent=0); open(f'data/i18n/tr/{c}.json','a').write('\n')
PY
python3 tools/i18n/pack_ui.py | grep "^$c:"
git commit -q data/i18n/tr/$c.json assets/data/i18n/$c.json -m "화면 언어 $2: 923문구를 Fable 로 다시 번역 [skip ci]

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_019ME4VwGMZKkuWNCSo29m1s"
git log --oneline -1
