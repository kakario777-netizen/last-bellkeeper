#!/bin/sh
# 묶음 뽑기: tools/px_run.sh '["묶음"]' 한도 '["다시뽑을이름"]'
cd "$(dirname "$0")/.."
echo "{\"batches\": $1, \"max_spend\": $2, \"redo\": ${3:-[]}, ${FT:+\"fetch_tiles\": \"$FT\", }\"t\": \"$(date +%s)\"}" > pixellab/run.json
git add -A; git commit -qm "픽셀랩 주문: $1"; git push -q; H=$(git rev-parse HEAD)
for i in $(seq 1 55); do sleep 10; git fetch -q origin +refs/heads/main:refs/remotes/origin/main; [ "$(git rev-parse origin/main)" != "$H" ] && break; done
git merge -q --ff-only origin/main; python3 -c "import json;d=json.load(open('pixellab/out/_log.json'));print(d['before'],d.get('after'),d.get('used'),d['result']);[print(str(t)[:300]) for t in d['tasks']]"
