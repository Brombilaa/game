#!/bin/bash
cd /home/user/game
for spec in "$@"; do
  p=${spec%%:*}; d=${spec##*:}
  xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 24 --write-movie /tmp/tr/$p.avi -s tools/trailer/plano.gd -- $p $d > /tmp/tr/$p.log 2>&1
  echo "feito $p" >> /tmp/tr/progresso.txt
done
