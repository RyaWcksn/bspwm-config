#!/bin/bash
# Elapsed recording time (mm:ss) for the 録画 indicator.
start=$(cat "${XDG_RUNTIME_DIR:-/tmp}/record.start" 2>/dev/null || date +%s)
s=$(( $(date +%s) - start ))
printf "%02d:%02d\n" $((s / 60)) $((s % 60))
