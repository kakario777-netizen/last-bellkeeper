#!/bin/sh
# 스토리 자동 플레이를 여러 개 나눠 돌린다: tools/par.sh 사람수(한 묶음) [묶음 수]
rm -f /tmp/st[0-9]*.txt; for b in ${B:-} $(seq 1 ${2:-4}); do timeout -k 3 ${T:-110} godot --headless -s bot.gd -- $1 story $((b*100+${S:-0})) > /tmp/st$b.txt 2>&1 & done; wait
grep -hv '^$\|Godot Eng' /tmp/st*.txt | cut -c1-400
