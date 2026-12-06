#!/usr/bin/env sh
kpackagetool6 --type=KWin/Script -u "$(dirname "$(realpath "$0")")" ||
    kpackagetool6 --type=KWin/Script -i "$(dirname "$(realpath "$0")")"
qdbus-qt6 org.kde.KWin /KWin reconfigure
