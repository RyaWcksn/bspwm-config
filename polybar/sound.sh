#!/bin/bash
volume=$(wpctl get-volume @DEFAULT_SINK@ | awk '{print int($2 * 100)}')
echo "[ 音量:  $volume% ]"
