#!/bin/bash
# Lance une commande lourde (APK, tests, fabrication) sans gêner l'utilisateur : priorité la
# plus basse (processeur et disque), un seul des deux cœurs, et au plus 50 % d'un cœur quand
# systemd le permet. Plus lent, mais l'ordinateur reste fluide (vidéo, navigation).
# Usage : ~/Echecs/outils/doux.sh commande arguments...
if systemd-run --user --scope -q -p CPUQuota=50% true 2>/dev/null; then
    exec systemd-run --user --scope -q -p CPUQuota=50% -p IOWeight=10 \
        nice -n 19 ionice -c 3 taskset -c 1 "$@"
fi
exec nice -n 19 ionice -c 3 taskset -c 1 "$@"
