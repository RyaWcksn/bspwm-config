#!/bin/bash

# Run iwgetid to get the SSID
ssid=$(nmcli -t -f ACTIVE,SSID dev wifi list --rescan no | grep '^yes:' | cut -d: -f2)

# Check if SSID is empty
if [ -z "$ssid" ]; then
    echo "[ 無し ]"
else
    echo "[ $ssid ]"
fi

