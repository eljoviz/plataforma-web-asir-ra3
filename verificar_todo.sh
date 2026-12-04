#!/bin/bash
# ==============================================================================
# VERIFICADOR AUTOMÁTICO - PLATAFORMA WEB ASIR (RA3)
# Comprueba todos los servicios y requisitos de T1 a T6.
# ==============================================================================

VERDE='\033[0;32m'
ROJO='\033[0;31m'
AZUL='\033[0;34m'
NC='\033[0m'

OK=0
FALLO=0

comprobar() {
    local desc="$1"
    local cmd="$2"
    if eval "$cmd" >/dev/null 2>&1; then
        echo -e "${VERDE}[OK]${NC} $desc"
        OK=$((OK + 1))
    else
        echo -e "${ROJO}[FALLO]${NC} $desc"
        FALLO=$((FALLO + 1))
    fi
}

echo -e "${AZUL}=== INICIANDO AUDITORÍA AUTOMÁTICA DE LA PLATAFORMA ===${NC}"

comprobar "Servicio Nginx activo" "systemctl is-active --quiet nginx"
comprobar "Servicio Apache2 activo" "systemctl is-active --quiet apache2"
comprobar "Servicio Varnish activo" "systemctl is-active --quiet varnish"

comprobar "Sintaxis Nginx válida (nginx -t)" "nginx -t"
comprobar "Sintaxis Apache válida (apache2ctl -t)" "apache2ctl -t"

comprobar "HTTPS funciona en www.asir.lan con CA confiable (sin -k)" "curl -sI https://www.asir.lan/ | grep -q '200'"
comprobar "Redirección 301 de HTTP a HTTPS en www.asir.lan" "curl -sI http://www.asir.lan/ | grep -q '301 Moved Permanently'"
comprobar "Cabecera HSTS presente en HTTPS" "curl -sI https://www.asir.lan/ | grep -iq 'strict-transport-security'"
comprobar "TLS 1.1 rechazado por seguridad" "! openssl s_client -connect 127.0.0.1:443 -servername www.asir.lan -tls1_1 </dev/null 2>&1 | grep -q 'Verify return code: 0'"
comprobar "TLS 1.3 aceptado y verificado (Verify return code: 0)" "openssl s_client -connect 127.0.0.1:443 -servername www.asir.lan -tls1_3 </dev/null 2>/dev/null | grep -q 'Verify return code: 0'"

comprobar "Host desconocido rechazado con 444" "curl -s -H 'Host: x.asir.lan' http://127.0.0.1/ ; [ \$? -eq 52 ]"
comprobar "Redirección 301 /viejo -> /nuevo en intranet" "curl -sI http://intranet.asir.lan/viejo | grep -q '301 Moved Permanently'"
comprobar "URL amigable /articulo/42 (200 OK sin redirección)" "curl -s http://intranet.asir.lan/articulo/42 | grep -q 'id: 42'"
comprobar "Monitor stub_status accesible en localhost" "curl -s http://intranet.asir.lan/nginx_status | grep -q 'Active connections'"

comprobar "GoAccess /stats/ bloqueado sin contraseña (401)" "curl -sI http://intranet.asir.lan/stats/ | grep -q '401 Unauthorized'"
comprobar "GoAccess /stats/ accesible con usuario ana (200 OK)" "curl -su ana:asir1234 http://intranet.asir.lan/stats/ | grep -q '200\\|Server'"

echo -e "${AZUL}-------------------------------------------------------${NC}"
echo -e "Resultado final: ${VERDE}$OK pruebas superadas${NC} | ${ROJO}$FALLO fallos${NC}"

if [ "$FALLO" -gt 0 ]; then
    exit 1
fi
exit 0
