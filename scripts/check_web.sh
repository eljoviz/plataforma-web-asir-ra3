#!/bin/bash
URLS=(
    "https://eljoviz.servepics.com/"
    "http://172.31.23.225/"
    "http://127.0.0.1:8081/"
)

EXIT_CODE=0
echo "=== Comprobacion $(date "+%Y-%m-%d %H:%M:%S") ==="

for url in "${URLS[@]}"; do
    RES=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" -m 5 "$url")
    CODE=$(echo "$RES" | awk "{print \$1}")
    TIME=$(echo "$RES" | awk "{print \$2}")

    if [ "$CODE" -ge 200 ] && [ "$CODE" -lt 400 ]; then
        echo "[OK] $url -> HTTP $CODE | Tiempo: ${TIME}s"
    else
        echo "[ERROR] $url -> HTTP $CODE | Tiempo: ${TIME}s"
        EXIT_CODE=1
    fi
done

exit $EXIT_CODE
