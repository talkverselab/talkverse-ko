#!/bin/bash
# 나라별 L0 동네 지도(<폴더>/<언어>.jpg, 3:2)를 공용 그림 저장소 talkverselab/talkversehanja 의
# talkverse_art/map/<언어>/l0_town.jpg 로 푸시한다 — uk 세션이 R2 로 올린다(사용자 12-11 「언어 맵들 만들어서 서버 공간 만들어서 올리고」).
# 핀 자리는 모든 나라 같은 배치 = talkverse_art/map/places.json(ko assets/data/map_places.json 의 ix·iy).
# 사용: SCRATCH=<스크래치> tools/push_maps.sh <지도 폴더>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$1"; S="${SCRATCH:?SCRATCH}"; C="$S/map_push"
if [ ! -d "$C/.git" ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/talkverselab/talkversehanja.git "$C"
  git -C "$C" sparse-checkout set talkverse_art/map
  git -C "$C" config user.email talkverse.lab@gmail.com; git -C "$C" config user.name "talkverse-ko session"
fi
git -C "$C" reset -q --hard; git -C "$C" pull -q --rebase origin main
mkdir -p "$C/talkverse_art/map"
for f in "$SRC"/*.jpg; do
  L=$(basename "$f" .jpg); [[ "$L" =~ ^[a-z]{2,3}$ ]] || continue
  mkdir -p "$C/talkverse_art/map/$L"; cp "$f" "$C/talkverse_art/map/$L/l0_town.jpg"
done
python3 - "$ROOT/assets/data/map_places.json" "$C/talkverse_art/map/places.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8'))
out={"_meta":"모든 나라 지도가 같은 배치 — 장소 id 별 핀 자리(0~1, 3:2 그림 기준, 핀 끝이 이 점). 이름은 각 언어 앱이 붙인다.",
     "places":[{"id":p["id"],"emoji":p["emoji"],"x":p["ix"],"y":p["iy"]} for p in d["places"]]}
open(sys.argv[2],'w',encoding='utf-8').write(json.dumps(out,ensure_ascii=False,indent=1)+'\n')
PY
git -C "$C" add talkverse_art/map
git -C "$C" diff --cached --quiet && { echo "바뀐 것 없음"; exit 0; }
git -C "$C" commit -q -m "map: 나라별 L0 동네 지도 (talkverse-ko)"
for n in 1 2 3; do git -C "$C" push -q origin main && { echo "푸시 완료"; exit 0; }; git -C "$C" pull -q --rebase origin main; done
echo "푸시 실패"; exit 1
