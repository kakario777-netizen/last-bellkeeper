#!/bin/sh
# 화면 찍기: shots/ 에 저장
timeout -k 3 ${T:-280} xvfb-run -a -s "-screen 0 ${R:-2340x1080}x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution ${R:-2340x1080} --fixed-fps 24 -s shot.gd -- "$@" 2>&1 | grep -vE "^$|Godot|OpenGL|V-Sync|use_vsync|cpu-note|WARNING: Could"
