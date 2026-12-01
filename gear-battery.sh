#~/.local/bin/gear-battery.sh (dia chi chinh script)

#!/bin/bash

# Read ATK S1 battery percentage via atkctl
MOUSE_RAW=$(atkctl battery 2>/dev/null || atkctl --battery 2>/dev/null || atkctl info 2>/dev/null)
MOUSE_BAT=$(echo "$MOUSE_RAW" | grep -oiE 'battery[^0-9]*[0-9]+|[0-9]+%' | grep -oE '[0-9]+' | head -n1)

# Read AULA F75 battery percentage from aula info output
KB_RAW=$(python3 -m aula info 2>/dev/null)
KB_BAT=$(echo "$KB_RAW" | grep -oiE 'Battery[^0-9]*[0-9]+' | grep -oE '[0-9]+' | head -n1)

MOUSE_STR="${MOUSE_BAT:+${MOUSE_BAT}%}"
MOUSE_STR="${MOUSE_STR:-Sleep}"

KB_STR="${KB_BAT:+${KB_BAT}%}"
KB_STR="${KB_STR:-Sleep}"

# Trigger critical desktop notification when battery is <= 15%
if [[ -n "$MOUSE_BAT" && "$MOUSE_BAT" -le 15 ]]; then
    notify-send -u critical "Chuột ATK S1 yếu pin!" "Pin còn ${MOUSE_BAT}% - Hãy cắm sạc."
fi

if [[ -n "$KB_BAT" && "$KB_BAT" -le 15 ]]; then
    notify-send -u critical "Bàn phím AULA F75 yếu pin!" "Pin còn ${KB_BAT}% - Hãy cắm sạc."
fi

echo "🖱️ ${MOUSE_STR} | ⌨️ ${KB_STR}"
EOF

chmod +x ~/.local/bin/gear-battery.sh
~/.local/bin/gear-battery.sh
