#!/usr/bin/env bash
# Brings back OpenCPN windows that were minimised, shaded or moved to another desktop.
# A hidden modal dialog would otherwise block the whole program
# (Openbox has no task bar to get such a window back).
while true; do
  sleep 2
  for w in $(wmctrl -l 2>/dev/null | awk '{print $1}'); do
    st=$(xprop -id "$w" _NET_WM_STATE WM_STATE 2>/dev/null)
    if echo "$st" | grep -qE '_NET_WM_STATE_HIDDEN|_NET_WM_STATE_SHADED|window state: Iconic'; then
      wmctrl -i -r "$w" -b remove,hidden,shaded 2>/dev/null
      wmctrl -i -a "$w" 2>/dev/null
    fi
    desk=$(wmctrl -l | awk -v id="$w" '$1==id{print $2}')
    [ -n "$desk" ] && [ "$desk" != "0" ] && [ "$desk" != "-1" ] && wmctrl -i -r "$w" -t 0
  done
done
