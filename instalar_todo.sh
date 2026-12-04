#!/bin/bash
# ==============================================================================
# INSTALADOR AUTOMÁTICO "1 CLIC" - PLATAFORMA WEB ASIR (RA3)
# Despliega: Nginx (TLS + Proxy + Balanceador + RateLimit) + Varnish Cache +
#            Apache (Backends + Auth) + CA Propia (OpenSSL) + GoAccess + Cron
# Compatible con: Debian 12/13 y Ubuntu 22.04/24.04
# ==============================================================================
set -e

VERDE='\033[0;32m'
AZUL='\033[0;34m'
AMARILLO='\033[1;33m'
ROJO='\033[0;31m'
NC='\033[0m'

paso() {
    echo -e "\n${AZUL}=================================================================${NC}"
    echo -e "${VERDE}[PASO $1] $2${NC}"
    echo -e "${AZUL}=================================================================${NC}"
}

if [ "$EUID" -ne 0 ]; then
    echo -e "${ROJO}Error: Debes ejecutar este instalador como administrador (sudo).${NC}"
    echo "Ejecuta exactamente: sudo ./instalar_todo.sh"
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

paso "1/8" "Instalando todos los programas necesarios (Nginx, Apache, Varnish, GoAccess, OpenSSL)..."
apt-get update -qq
apt-get install -y -qq nginx apache2 apache2-utils varnish openssl curl goaccess cron nftables ca-certificates

paso "2/8" "Creando tu propia Autoridad de Certificación (ASIR Root CA) y certificados HTTPS..."
mkdir -p /root/ca-asir
cd /root/ca-asir

if [ ! -f asir-ca.key ]; then
    openssl genrsa -out asir-ca.key 4096 2>/dev/null
    chmod 600 asir-ca.key
    openssl req -x509 -new -key asir-ca.key -sha256 -days 3650 \
        -subj "/C=ES/O=IES Rodrigo Caro/CN=ASIR Root CA" -out asir-ca.crt 2>/dev/null
fi

# Instalar la CA en el almacén de confianza del sistema operativo
cp asir-ca.crt /usr/local/share/ca-certificates/asir-ca.crt
update-ca-certificates >/dev/null

# Generar y firmar certificados con SAN (397 días) para intranet, www, web1, web2
for host in web1 web2 intranet www; do
    openssl genrsa -out ${host}.key 2048 2>/dev/null
    openssl req -new -key ${host}.key -subj "/CN=${host}.asir.lan" -out ${host}.csr 2>/dev/null
    cat > ${host}.ext << EOF
basicConstraints = CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:${host}.asir.lan, DNS:www.${host}.asir.lan
EOF
    openssl x509 -req -in ${host}.csr -CA asir-ca.crt -CAkey asir-ca.key -CAcreateserial \
        -days 397 -sha256 -extfile ${host}.ext -out ${host}.crt 2>/dev/null
    cp ${host}.crt /etc/ssl/certs/${host}.crt
    cp ${host}.key /etc/ssl/private/${host}.key
    chmod 600 /etc/ssl/private/${host}.key
done

paso "3/8" "Creando contenidos web (NexusAI, Intranet, Documentación y Zonas Privadas)..."
mkdir -p /var/www/ia /var/www/intranet/stats /var/www/intranet/destino /srv/documentacion
mkdir -p /var/www/web1/{privado,digest,lan,mixto,grupo,nuevo} /var/www/web2

cat > /var/www/ia/index.html << 'EOF'
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>NexusAI — Informática e Inteligencia Artificial</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #070b14; color: #f3f4f6; text-align: center; padding: 3rem 1rem; }
    h1 { color: #38bdf8; font-size: 2.4rem; }
    .card { max-width: 700px; margin: 2rem auto; background: #111827; border: 1px solid #1f2937; border-radius: 12px; padding: 1.5rem; }
  </style>
</head>
<body>
  <h1>NexusAI — Informática e Inteligencia Artificial</h1>
  <div class="card">
    <p>Plataforma Web de Alta Disponibilidad · TLS 1.3 · HTTP/2 · Varnish Cache · Nginx Load Balancer</p>
  </div>
</body>
</html>
EOF

echo "<h1>Documentacion en /srv/documentacion</h1>" > /srv/documentacion/index.html
echo "<h1>Archivo estatico en /destino/</h1>" > /var/www/intranet/destino/prueba.html
echo "<h1>Bienvenido a web1.asir.lan (Backend Apache)</h1>" > /var/www/web1/index.html
echo "<h1>Bienvenido a web2.asir.lan (Backend Apache)</h1>" > /var/www/web2/index.html
echo "<h1>Pagina nueva (Apache)</h1>" > /var/www/web1/nuevo/index.html
echo "<h1>Articulo cargado internamente</h1>" > /var/www/web1/articulo.html
for d in privado digest lan mixto grupo; do
    echo "<h1>Acceso concedido a /$d/</h1>" > /var/www/web1/$d/index.html
done

paso "4/8" "Configurando Apache en puertos 8080/8443 (Backend seguro y ocultando versión)..."
# Movemos Apache al puerto 8080 para que Nginx escuche en 80/443 en una instalación todo-en-uno
sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/ports.conf
sed -i 's/<VirtualHost \*:80>/<VirtualHost *:8080>/g' /etc/apache2/sites-available/000-default.conf

sed -i 's/^ServerTokens .*/ServerTokens Prod/' /etc/apache2/conf-available/security.conf
sed -i 's/^ServerSignature .*/ServerSignature Off/' /etc/apache2/conf-available/security.conf

a2enmod -q ssl headers rewrite auth_digest authz_groupfile status
a2dismod -q -f autoindex || true

htpasswd -cbB /etc/nginx/.htpasswd ana asir1234 2>/dev/null
htpasswd -cbB /etc/apache2/.htpasswd ana asir1234 2>/dev/null
htpasswd -bB /etc/apache2/.htpasswd luis asir1234 2>/dev/null
printf "ana:Zona Digest:%s\n" "$(printf "ana:Zona Digest:asir1234" | md5sum | awk '{print $1}')" > /etc/apache2/.htdigest
echo "profes: ana" > /etc/apache2/.htgroups

cat > /etc/apache2/sites-available/web1.conf << 'EOF'
<VirtualHost *:8080>
    ServerName web1.asir.lan
    DocumentRoot /var/www/web1
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "SAMEORIGIN"
    <Directory /var/www/web1>
        Options -Indexes +FollowSymLinks
        AllowOverride None
        Require all granted
    </Directory>
    <Directory /var/www/web1/privado>
        AuthType Basic
        AuthName "Zona Privada"
        AuthBasicProvider file
        AuthUserFile /etc/apache2/.htpasswd
        Require valid-user
    </Directory>
</VirtualHost>
EOF
a2ensite -q web1
apache2ctl -t >/dev/null
systemctl restart apache2

paso "5/8" "Configurando Varnish Cache (Acelerador RAM + Grace Mode)..."
cat > /etc/varnish/default.vcl << 'EOF'
vcl 4.1;

probe backend_probe {
    .url = "/";
    .interval = 3s;
    .timeout = 2s;
    .window = 5;
    .threshold = 3;
}

backend default {
    .host = "127.0.0.1";
    .port = "8081";
    .probe = backend_probe;
}

sub vcl_recv {
    set req.grace = 1h;
}

sub vcl_backend_response {
    set beresp.ttl = 10m;
    set beresp.grace = 1h;
}

sub vcl_deliver {
    if (obj.hits > 0) {
        set resp.http.X-Cache = "HIT (desde Varnish)";
    } else {
        set resp.http.X-Cache = "MISS (desde Backend)";
    }
}
EOF
systemctl restart varnish

paso "6/8" "Configurando Nginx (Proxy Inverso, Balanceador Round-Robin, TLS 1.3, RateLimit y Logs)..."
cat > /etc/nginx/nginx.conf << 'EOF'
user www-data;
worker_processes auto;
pid /run/nginx.pid;
error_log /var/log/nginx/error.log;
include /etc/nginx/modules-enabled/*.conf;

events {
    worker_connections 4096;
}

http {
    sendfile on;
    tcp_nopush on;
    types_hash_max_size 2048;
    server_tokens off;

    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    limit_req_zone $binary_remote_addr zone=antiescaneo:10m rate=5r/m;

    log_format tiempos '$remote_addr - $remote_user [$time_local] '
                       '"$request" $status $body_bytes_sent '
                       'rt=$request_time urt="$upstream_response_time"';
    access_log /var/log/nginx/tiempos.log tiempos;
    access_log /var/log/nginx/access.log;

    gzip on;
    include /etc/nginx/conf.d/*.conf;
    include /etc/nginx/sites-enabled/*;
}
EOF

cat > /etc/nginx/sites-available/ia-backend << 'EOF'
server {
    listen 127.0.0.1:8081;
    root /var/www/ia;
    index index.html;
    location / { try_files $uri $uri/ =404; }
    location /salud { return 200 "OK\n"; }
}
EOF

cat > /etc/nginx/sites-available/intranet << 'EOF'
server {
    listen 80;
    server_name intranet.asir.lan;
    root /var/www/intranet;

    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;

    location /legado/ {
        proxy_pass http://127.0.0.1:8080/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location = /nginx_status {
        stub_status;
        allow 127.0.0.1;
        allow 192.168.10.0/24;
        deny all;
    }

    location /stats/ {
        auth_basic "Estadisticas GoAccess";
        auth_basic_user_file /etc/nginx/.htpasswd;
        try_files $uri $uri/ =404;
    }

    location ~ /(\.env|wp-login\.php|wp-admin) {
        limit_req zone=antiescaneo burst=1 nodelay;
        limit_req_status 429;
        try_files $uri =404;
    }

    location /docs/ {
        alias /srv/documentacion/;
        index index.html;
    }

    location = /viejo { return 301 /nuevo; }
    location = /nuevo { return 200 "Pagina nueva (Nginx)\n"; }

    location /articulo/ {
        rewrite ^/articulo/([0-9]+)$ /destino_articulo?id=$1 last;
    }
    location = /destino_articulo {
        return 200 "Interno -> URI: $uri | id: $arg_id\n";
    }
}

server {
    listen 80 default_server;
    server_name _;
    return 444;
}

server {
    listen 443 ssl;
    http2 on;
    server_name intranet.asir.lan;
    root /var/www/intranet;

    ssl_certificate /etc/ssl/certs/intranet.crt;
    ssl_certificate_key /etc/ssl/private/intranet.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers off;
    ssl_session_tickets off;

    add_header Strict-Transport-Security "max-age=63072000" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;

    location / { try_files $uri $uri/ =404; }
}
EOF

cat > /etc/nginx/sites-available/www-balanceador << 'EOF'
upstream balanceador_asir {
    server 127.0.0.1:8080 max_fails=2 fail_timeout=10s;
    server 127.0.0.1:8081 max_fails=2 fail_timeout=10s;
}

upstream varnish_cache {
    server 127.0.0.1:6081;
    keepalive 200;
}

server {
    listen 80;
    server_name www.asir.lan;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl default_server;
    http2 on;
    server_name www.asir.lan;

    ssl_certificate /etc/ssl/certs/www.crt;
    ssl_certificate_key /etc/ssl/private/www.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers off;
    ssl_session_tickets off;

    add_header Strict-Transport-Security "max-age=63072000" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;

    location / {
        proxy_pass http://balanceador_asir;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /cache/ {
        proxy_pass http://varnish_cache/;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host $host;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/ia-backend /etc/nginx/sites-enabled/ia-backend
ln -sf /etc/nginx/sites-available/intranet /etc/nginx/sites-enabled/intranet
ln -sf /etc/nginx/sites-available/www-balanceador /etc/nginx/sites-enabled/www-balanceador

nginx -t
systemctl restart nginx

paso "7/8" "Instalando monitorización automática (check_web.sh + Cron cada 5 min + GoAccess)..."
cat > /usr/local/bin/check_web.sh << 'EOF'
#!/bin/bash
URLS=(
    "https://www.asir.lan/"
    "https://intranet.asir.lan/"
    "http://127.0.0.1:8080/"
    "http://127.0.0.1:8081/salud"
)
EXIT_CODE=0
echo "=== Comprobacion $(date '+%Y-%m-%d %H:%M:%S') ==="
for url in "${URLS[@]}"; do
    RES=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" -m 5 "$url")
    CODE=$(echo "$RES" | awk '{print $1}')
    TIME=$(echo "$RES" | awk '{print $2}')
    if [ "$CODE" -ge 200 ] && [ "$CODE" -lt 400 ]; then
        echo "[OK] $url -> HTTP $CODE | Tiempo: ${TIME}s"
    else
        echo "[ERROR] $url -> HTTP $CODE | Tiempo: ${TIME}s"
        EXIT_CODE=1
    fi
done
exit $EXIT_CODE
EOF
chmod +x /usr/local/bin/check_web.sh
echo "*/5 * * * * root /usr/local/bin/check_web.sh >> /var/log/check_web.log 2>&1" > /etc/cron.d/check_web

paso "8/8" "Registrando nombres locales en /etc/hosts y generando informe inicial de GoAccess..."
for dom in web1.asir.lan web2.asir.lan intranet.asir.lan www.asir.lan; do
    if ! grep -q "$dom" /etc/hosts; then
        echo "127.0.0.1 $dom" >> /etc/hosts
    fi
done

curl -s https://www.asir.lan/ >/dev/null || true
curl -s http://intranet.asir.lan/docs/ >/dev/null || true
goaccess /var/log/nginx/access.log --log-format=COMBINED -o /var/www/intranet/stats/index.html 2>/dev/null || true

echo -e "\n${VERDE}=================================================================${NC}"
echo -e "${VERDE}  ¡INSTALACIÓN COMPLETADA CON ÉXITO!${NC}"
echo -e "${VERDE}=================================================================${NC}"
echo -e "Ya puedes probar todo ejecutando: ${AMARILLO}sudo ./verificar_todo.sh${NC}"
echo -e "URLs activas en este equipo:"
echo -e "  • Balanceador HTTPS (Round-Robin): ${AZUL}https://www.asir.lan/${NC}"
echo -e "  • Estadísticas GoAccess (ana/asir1234): ${AZUL}http://intranet.asir.lan/stats/${NC}"
echo -e "  • Documentación Alias: ${AZUL}http://intranet.asir.lan/docs/${NC}"
echo -e "  • Caché Varnish + Nginx: ${AZUL}https://www.asir.lan/cache/${NC}\n"
