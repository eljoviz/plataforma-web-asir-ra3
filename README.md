# Documento de Servicio: Plataforma Web de Alta Disponibilidad (RA3 — ASIR)

[![Sistema](https://img.shields.io/badge/SO-Debian%2013%20%2F%20Ubuntu-red.svg)](https://www.debian.org/)
[![Nginx](https://img.shields.io/badge/Nginx-1.26.3%20TLS%20%2B%20LB-green.svg)](https://nginx.org/)
[![Varnish](https://img.shields.io/badge/Varnish-7.7%20Cache-blue.svg)](https://varnish-cache.org/)
[![Apache](https://img.shields.io/badge/Apache-2.4.71%20mpm__event-orange.svg)](https://httpd.apache.org/)
[![Seguridad](https://img.shields.io/badge/TLS-1.2%20%2F%201.3%20%2B%20HSTS-teal.svg)](https://letsencrypt.org/)

> **Proyecto:** Administración, securización, balanceo de carga, aceleración en caché y monitorización de servicios web (`T1`–`T7` · RA3 SRI).  
> **Autor:** José Vizuete González (2º ASIR)

---

## Instalación en 1 Clic (Para cualquier persona, sin conocimientos previos)

Si simplemente quieres instalar toda esta plataforma en un ordenador o máquina virtual limpia (Debian o Ubuntu) sin saber de comandos avanzados, solo tienes que abrir la terminal y pegar **estas 3 líneas**:

```bash
git clone https://github.com/eljoviz/plataforma-web-asir-ra3.git
cd plataforma-web-asir-ra3
sudo ./instalar_todo.sh
```

**¿Qué hace este instalador automáticamente por ti?**
1. Descarga e instala todos los servidores y herramientas (`nginx`, `apache2`, `varnish`, `openssl`, `goaccess`, `nftables`).
2. Crea tu propia **Autoridad de Certificación (`ASIR Root CA`)** y genera los candados verdes HTTPS (`web1`, `web2`, `intranet`, `www`).
3. Configura el **Balanceador de Carga**, el **Proxy Inverso**, la **Caché en RAM**, la **protección anti-bots (429)** y los **paneles de estadísticas**.
4. Configura la vigilancia automática cada 5 minutos (`check_web.sh` en Cron).

Cuando acabe, ejecuta esta única línea para verificar que las **16 pruebas automáticas** salen en verde (`[OK]`):

```bash
sudo ./verificar_todo.sh
```

---

## Índice Completo de Guías Detalladas por Apartado (`docs/`)

Para no sobrecargar esta portada, toda la documentación técnica paso a paso, los comandos completos, las respuestas razonadas y las **17 capturas reales de evidencia** están organizadas por apartados en la carpeta [`docs/`](./docs/):

| Apartado | Guía Detallada | Contenido Principal |
| :--- | :--- | :--- |
| **00** | [**Guía para Principiantes**](./docs/00-guia-principiantes.md) | Qué es cada servicio en lenguaje sencillo, prerrequisitos de VM, instalación en 1 clic e importación de CA en Chrome/Firefox. |
| **T1** | [**T1 · Anatomía de HTTP (Criterio a)**](./docs/01-T1-anatomia-http.md) | Los 6 comandos `curl`, análisis paquete a paquete en Wireshark (Keep-Alive), códigos `304`/`401`/`403`/`502`/`504`, SNI, HTTP/3 y tabla Apache vs Nginx. |
| **T2** | [**T2 · Apache, Nginx, Sitios Virtuales y URLs (b, c, d)**](./docs/02-T2-apache-nginx-vhosts.md) | Versiones, MPM `event`, `ServerTokens`/`server_tokens`, `nginx -t` antes de `reload`, `web1`/`web2`/`panel:8080`, `return 444`, ejercicio de `location` (A–F), módulos, `Alias`, `301`, `last` vs `break` y trampa de `add_header`. |
| **T3** | [**T3 · Autenticación y Control de Acceso (Criterio e)**](./docs/03-T3-autenticacion-acceso.md) | `/privado` (Basic bcrypt), `/digest` + fallo de *realm*, `/lan`, `/mixto` (`RequireAll`/`RequireAny`), `/grupo`, `.htaccess`, Nginx `satisfy any`/`all`, Wireshark Basic Auth + `base64 -d` y códigos `401`/`403`. |
| **T4** | [**T4 · CA Propia, SNI y HTTPS Endurecido (f, g)**](./docs/04-T4-ca-propia-https.md) | Creación de `ASIR Root CA`, CSR y firma con SAN (397 días), confianza en sistema/navegador, SNI, política **CCN-CERT BP/07**, pruebas `-tls1_1`/`-tls1_3` y Wireshark HTTPS (`Authorization` cifrado vs SNI). |
| **T5** | [**T5 · Proxy Inverso, Balanceo y Rendimiento (g, h)**](./docs/05-T5-proxy-balanceo-rendimiento.md) | Proxy `/legado/` + `mod_remoteip`, balanceador Nginx `upstream` (justificado frente a HAProxy), *Round-Robin* y *Failover*, `stub_status` bajo carga, `check_web.sh` + Cron, benchmarks `ab` y gráficos con/sin Varnish. |
| **T6** | [**T6 · Logs, GoAccess y Protección `429` (Criterio i)**](./docs/06-T6-logs-goaccess-seguridad.md) | `log_format tiempos`, análisis con `awk`/`sort`/`uniq`, informe GoAccess protegido con Basic Auth, diagnóstico de incidencias y regla anti-escaneo `limit_req` (`429`). |
| **AWS** | [**07 · Arquitectura AWS, Varnish y DNS Failover**](./docs/07-arquitectura-aws-failover.md) | Topología de 2 instancias EC2, Varnish Cache 7.7 (*Grace Mode* 1h), web NexusAI, firewall `nftables` Zero-Trust y demonio centinela `dns-failover.service` con No-IP. |
| **OPS** | [**08 · Manual de Operación, Mantenimiento y Troubleshooting**](./docs/08-operacion-y-troubleshooting.md) | `reload` vs `restart`, rotación de logs (`logrotate`), renovación de certificados, copias de seguridad, runbook de fallos y guías para usuarios y administradores. |

### Documentos Ejecutivos en PDF (`entregables/`)
- 📄 [**Entrega Formal T7 — Documento de Servicio RA3 (PDF)**](./entregables/Entrega_T7_Documento_Servicio_RA3_Jose_Vizuete.pdf)
- 📄 [**Informe Técnico y Ejecutivo: Alta Disponibilidad con Varnish y Failover (PDF)**](./entregables/Informe_Alta_Disponibilidad_Varnish_Apache.pdf)

---

## 1. Objetivo y Alcance del Servicio

Este documento técnico describe el diseño, despliegue reproducible, configuración justificada, operación y resolución de incidencias de la **plataforma web `asir.lan` / `eljoviz.servepics.com`**, abarcando desde la infraestructura distribuida en AWS EC2 hasta la automatización en máquina local.

- **Sitios y servicios cubiertos:**
  - `https://eljoviz.servepics.com/`: Sitio público de producción (**NexusAI — Informática e IA**) con terminación TLS 1.3 (Let's Encrypt), HTTP/2 y aceleración en memoria RAM con Varnish Cache.
  - `https://www.asir.lan/`: Balanceador de carga con terminación TLS (CA propia), redirección HTTP ➔ HTTPS 301 y reparto *Round-Robin* con tolerancia a fallos entre Apache y Nginx.
  - `http(s)://intranet.asir.lan/`: Portal interno con alias (`/docs/`), redirección (`/viejo`), URL amigable (`/articulo/42`), proxy inverso (`/legado/`), monitorización (`stub_status`), estadísticas protegidas (`GoAccess` en `/stats/`) y protección `limit_req` contra escaneos (`429`).
  - `web1.asir.lan`, `web2.asir.lan` y `panel.asir.lan:8080`: Sitios virtuales en Apache con control de acceso (Basic bcrypt, Digest, IP y grupos) y certificados diferenciados por **SNI**.
- **Público destinatario:** Usuarios finales de la intranet/web y administradores de sistemas encargados de su mantenimiento.
- **Fuera de alcance:** Bases de datos relacionales externas o ejecución de PHP dinámico complejo.

---

## 2. Arquitectura y Flujo de Red

La plataforma utiliza una **arquitectura desacoplada en dos capas** (Frontend de borde público + Backend privado aislado en VPC AWS) que separa el cifrado, la caché y el balanceo respecto al almacenamiento de contenido.

```mermaid
flowchart TD
    C["Cliente / Navegador Web"] -->|HTTPS 443 / HTTP 80| FW1["nftables + AWS Security Group"]
    FW1 --> NGX["Nginx 1.26.3 (Frontend Borde)"]
    NGX -->|"eljoviz.servepics.com (TLS 1.3 / HTTP2)"| VAR["Varnish Cache 7.7 (:6081 RAM)"]
    NGX -->|"www.asir.lan (Balanceador Round-Robin)"| UP["upstream balanceador_asir"]
    NGX -->|"intranet.asir.lan/legado/ (Proxy Inverso)"| AP["Apache 2.4.71 (:80 VPC 172.31.23.225)"]
    VAR -->|"Cache MISS / Health Probe"| NGX_IA["Backend Local NexusAI (:8081)"]
    UP -->|"Turno 1"| AP
    UP -->|"Turno 2"| NGX_IA
```

### ¿Para qué sirve cada servicio implementado?

| Servicio | Función en lenguaje sencillo |
| :--- | :--- |
| **Nginx** | Es el **"recepcionista"** de la entrada. Recibe a todos los usuarios por HTTPS (pone el candado verde TLS 1.3), habla HTTP/2, bloquea bots abusivos (`429`), rechaza dominios inventados (`444`) y reparte el trabajo entre servidores (balanceador de carga). |
| **Varnish Cache** | Es la **"memoria rápida"**. Guarda una copia de la web en memoria RAM para entregarla en menos de 1 milisegundo sin molestar al servidor de fondo. Si el servidor de fondo se cae, Varnish sigue mostrando la web durante 1 hora (*Grace Mode*). |
| **Apache HTTP Server** | Es el **"almacén real"** (Backend). Guarda los sitios virtuales (`web1`, `web2`, `panel:8080`), gestiona zonas privadas con contraseña (Basic bcrypt, Digest, grupos) y permanece protegido en la red interna. |
| **OpenSSL (CA Propia)** | Es la **"fábrica de certificados"** (`ASIR Root CA`). Permite firmar certificados HTTPS válidos para dominios privados de empresa o aula (`*.asir.lan`) sin alertas rojas en los navegadores. |
| **GoAccess** | Es el **"panel visual de visitas"**. Lee los logs de Nginx y genera una página web gráfica (protegida con usuario y contraseña) con las IPs, códigos HTTP y páginas más visitadas. |
| **nftables** | Es el **"cortafuegos"**. Cierra todos los puertos no autorizados y aísla al servidor Backend para que nadie desde Internet pueda saltarse las capas de protección. |
| **check_web.sh + Cron** | Es el **"vigilante automático"**. Comprueba cada 5 minutos si todas las webs responden con código 200 y guarda el tiempo de respuesta en `/var/log/check_web.log`. |

### Inventario de Nodos (Escenario Real Desplegado)

| Nodo | IP Privada / Red | Rol | Puertos |
| :--- | :--- | :--- | :--- |
| **Frontend (`ip-172-31-40-241`)** | `172.31.40.241` (AWS VPC) | Nginx + Varnish + GoAccess + Cron | `22`, `80`, `443` (públicos), `6081`, `8081` (locales) |
| **Backend (`ip-172-31-23-225`)** | `172.31.23.225` (AWS VPC) | Apache 2.4 (`web1`, `web2`, `panel`) | `22`, `80`, `443`, `8080` (solo red interna / VPC) |
| **Cliente / CA (`pc215`)** | `172.26.18.189` (LAN Aula) | `ASIR Root CA`, `curl`, `openssl`, `ab`, Wireshark | Cliente |

---

## 3. Prerrequisitos de Máquinas Virtuales y Versiones

### Prerrequisitos previos (VM o Cloud AWS)
Si vas a desplegarlo desde cero en una máquina virtual (VirtualBox, Proxmox, KVM o AWS EC2):
- **Sistema Operativo:** Debian 13 (Trixie) / Debian 12 (Bookworm) o Ubuntu 22.04 / 24.04 LTS.
- **Recursos mínimos:** 1 vCPU, 1 GB de RAM, 8 GB de disco duro y acceso a Internet para descargar paquetes (`apt`).
- **Reglas de red / AWS Security Group:**
  - **Capa Frontend (pública):** permitir entrada TCP en puertos `22` (SSH), `80` (HTTP) y `443` (HTTPS).
  - **Capa Backend (privada):** permitir entrada TCP en puerto `80` y `443` únicamente desde la IP o subred del Frontend (`172.31.40.241` / `192.168.10.0/24`).
- **Permisos:** usuario con privilegios `sudo`.

### Versiones exactas verificadas en producción

| Componente | Versión exacta | Parámetros relevantes |
| :--- | :--- | :--- |
| **Sistema Operativo** | Debian GNU/Linux 13 (Trixie) | Kernel `6.12` amd64 |
| **Nginx** | `nginx/1.26.3` | OpenSSL 3.5.7, TLS SNI, `--with-http_ssl_module`, `--with-http_v2_module`, `--with-http_stub_status_module`, `--with-http_realip_module` |
| **Apache** | `Apache/2.4.71 (Debian)` | MPM activo: **`event`** |
| **Varnish Cache** | `Varnish 7.7` | Escucha en `127.0.0.1:6081`, `Grace Mode = 1h` |
| **GoAccess** | `GoAccess 1.9.3` | Analizador de logs en tiempo real/HTML |
| **OpenSSL** | `OpenSSL 3.5` | CA RSA 4096 bits, certificados hoja RSA 2048 bits con SAN |

---

## 4. Configuración Completa y Decisiones Justificadas

Todos los ficheros reales exportados de la infraestructura están almacenados en la carpeta [`configs/`](./configs/):

- **Nginx Global ([`configs/nginx/nginx.conf`](./configs/nginx/nginx.conf)):**
  - `server_tokens off;`: Oculta la versión exacta (`1.26.3`) en la cabecera `Server` para dificultar el reconocimiento de vulnerabilidades conocidas (CVEs).
  - `limit_req_zone $binary_remote_addr zone=antiescaneo:10m rate=5r/m;`: Define una cubeta de control por IP para frenar bots que escanean rutas sensibles (`/.env`, `/wp-login.php`).
  - `log_format tiempos`: Registra `$request_time` (`rt=`) y `$upstream_response_time` (`urt=`) para aislar si una lentitud viene de red, de Nginx o del Backend.
- **Balanceador Nginx `upstream` ([`configs/nginx/www-balanceador.conf`](./configs/nginx/www-balanceador.conf)):**
  - **Decisión frente a HAProxy:** En nuestra infraestructura Nginx ya terminaba TLS en los puertos `80`/`443`. Utilizar `upstream` nativo de Nginx consolida terminación TLS, proxy inverso y balanceo en un solo proceso, reduciendo consumo de RAM, superficie de ataque y saltos de red, cumpliendo igualmente *Round-Robin*, conmutación automática (`max_fails=2 fail_timeout=10s`), terminación TLS y persistencia por IP (`ip_hash;`).
- **Intranet y Mapas de URL ([`configs/nginx/intranet.conf`](./configs/nginx/intranet.conf)):**
  - `return 444;` en `default_server`: Cierra conexiones TCP para hosts desconocidos sin gastar recursos enviando cabeceras ni cuerpo.
  - `location /docs/ { alias /srv/documentacion/; }`: La barra final `/` en ambos extremos evita que el prefijo `/docs` se concatene erróneamente a la ruta física.
  - `rewrite ... last` vs `break`: `last` reinicia la búsqueda de bloques `location` con la URI reescrita; `break` mantiene la ejecución dentro del `location` actual sirviendo el fichero directamente.
  - **Herencia de `add_header`:** En Nginx, añadir un `add_header` dentro de un `location` anula todos los `add_header` heredados del bloque `server`; por eso toda ruta con cabeceras específicas debe repetir las cabeceras de seguridad.
  - `location ~ /(\.env|wp-login\.php|wp-admin)` con `try_files $uri =404;` y `limit_req_status 429;`: Se usa `try_files` (fase *content*) en lugar de `return 404` (fase *rewrite*) porque `limit_req` se evalúa en la fase *preaccess* (después de *rewrite* y antes de *content*), garantizando que las ráfagas devuelvan **`429 Too Many Requests`**.
- **Sitio Público y Varnish ([`configs/nginx/eljoviz.servepics.com.conf`](./configs/nginx/eljoviz.servepics.com.conf), [`configs/varnish/default.vcl`](./configs/varnish/default.vcl)):**
  - Redirección `301` hacia HTTPS, `http2 on;`, HSTS (`max-age=31536000; includeSubDomains; preload`) y caché RAM en Varnish con `backend_probe` y *Grace Mode* de 1 hora.
- **Apache Backend ([`configs/apache/web1.conf`](./configs/apache/web1.conf), [`configs/apache/web2.conf`](./configs/apache/web2.conf), [`configs/apache/panel-8080.conf`](./configs/apache/panel-8080.conf)):**
  - `ServerTokens Prod` y `ServerSignature Off` para exponer únicamente `Server: Apache`.
  - `Options -Indexes`: Deshabilita el listado automático de directorios sin `index.html`.
  - Módulos activos: `ssl`, `headers`, `rewrite`, `auth_digest`, `authz_groupfile`, `status`; desactivado `autoindex`.
- **Alta Disponibilidad DNS Failover y Firewall Backend ([`configs/failover/`](./configs/failover/), [`configs/nftables-backend.rules`](./configs/nftables-backend.rules)):**
  - Demonio centinela [`dns-failover.sh`](./configs/failover/dns-failover.sh) + unidad [`dns-failover.service`](./configs/failover/dns-failover.service) + plantilla [`failover.conf.example`](./configs/failover/failover.conf.example) que vigilan el Frontend cada 5s y conmutan automáticamente el DNS de No-IP y las reglas de `nftables` en caso de caída.

---

## 5. Seguridad y Gestión de Secretos

> **Política de repositorio sin secretos:** Este repositorio **NO contiene** claves privadas (`.key`, `.pem`), archivos de contraseñas reales (`.htpasswd`, `.htdigest`, `.htgroups`) ni credenciales de APIs externas. El archivo `.gitignore` bloquea explícitamente esos patrones.

- **Almacenamiento y permisos de certificados en servidor:**
  - Certificados públicos: `/etc/ssl/certs/*.crt` (`644`, `root:root`).
  - Claves privadas del servidor: `/etc/ssl/private/*.key` (`600`, `root:root`).
  - Clave privada de la CA raíz (`asir-ca.key`): protegida con `chmod 600` y nunca sale del nodo CA (solo viaja el `.csr`).
- **Política TLS (CCN-CERT BP/07 y Mozilla Intermediate):**
  - **Protocolos:** Solo `TLSv1.2` y `TLSv1.3` (`SSLProtocol -all +TLSv1.2 +TLSv1.3`), bloqueando `SSLv3`, `TLS 1.0` y `TLS 1.1` (vulnerables a POODLE/BEAST).
  - **Tickets de sesión desactivados:** `SSLSessionTickets off` / `ssl_session_tickets off` para garantizar *Perfect Forward Secrecy (PFS)*.
  - **HSTS:** `Strict-Transport-Security "max-age=63072000"` obliga al navegador a usar HTTPS durante 2 años, neutralizando ataques *SSL Stripping*.
  - **Cabeceras de blindaje:** `X-Content-Type-Options: nosniff` (anti MIME-sniffing) y `X-Frame-Options: SAMEORIGIN` (anti Clickjacking).
- **Caducidad y renovación:**
  - Certificados públicos de **Let's Encrypt (`eljoviz.servepics.com`)**: validez de **90 días**, renovación automática con `certbot renew` (systemd timer / cron).
  - Certificados internos firmados por **`ASIR Root CA`**: validez de **397 días** (límite máximo recomendado por navegadores modernos), renovables regenerando únicamente el `.csr` o ejecutando el bloque de firma.
- **Control de acceso y autenticación:**
  - Contraseñas almacenadas con **bcrypt** (`htpasswd -B`) en lugar de MD5/texto plano, servidas siempre bajo HTTPS (ya que HTTP Basic en claro solo codifica en Base64).
  - Cortafuegos [`configs/nftables-frontend.rules`](./configs/nftables-frontend.rules) con política por defecto `drop` permitiendo únicamente `22`, `80`, `443` y tráfico establecido.

---

## 6. Pruebas de Verificación (T1–T6)

Cada prueba incluye comando, resultado real observado y su interpretación:

| Prueba | Comando | Salida Real Observada | Interpretación |
| :--- | :--- | :--- | :--- |
| **HTTP/2 + Varnish HIT** | `curl -I https://eljoviz.servepics.com/` | `HTTP/2 200`, `server: nginx`, `x-cache: HIT (desde Varnish)` | Nginx negocia HTTP/2 seguro y Varnish entrega la página desde memoria RAM. |
| **If-Modified-Since** | `curl -v https://eljoviz.servepics.com/ -H 'If-Modified-Since: Fri, 04 Dec 2026 10:00:00 GMT'` | `HTTP/2 304` (sin cuerpo) | El servidor confirma que el recurso no cambió y ahorra ancho de banda sin reenviar el HTML. |
| **Catch-all `444`** | `curl -v -H "Host: x.asir.lan" http://3.94.212.42/` | `curl: (52) Empty reply from server` | Nginx cierra la conexión TCP al instante ante dominios no configurados. |
| **SNI en mismo `:443`** | `openssl s_client -connect 172.31.23.225:443 -servername web2.asir.lan </dev/null` | `subject=CN=web2.asir.lan`, `issuer=CN=ASIR Root CA` | El servidor entrega el certificado correcto según el nombre enviado en el SNI del *ClientHello*. |
| **Bloqueo TLS 1.1** | `openssl s_client -connect 3.94.212.42:443 -servername intranet.asir.lan -tls1_1 </dev/null` | `error:0A0000BF:SSL routines:tls_setup_handshake:no protocols available` | El servidor rechaza protocolos obsoletos e inseguros. |
| **Aceptación TLS 1.3** | `openssl s_client -connect 3.94.212.42:443 -servername intranet.asir.lan -tls1_3 </dev/null` | `Protocol: TLSv1.3`, `Verify return code: 0 (ok)` | El cliente valida la cadena de confianza de `ASIR Root CA` sin avisos. |
| **Balanceo Round-Robin** | `for i in 1 2 3 4; do curl -s --resolve www.asir.lan:443:3.94.212.42 https://www.asir.lan/ \| grep title; done` | Alterna `NexusAI` y `Apache2 Debian Default Page` | Nginx reparte equitativamente cada petición entre ambos backends. |
| **Conmutación (Failover)** | Parar `ia-backend` y repetir bucle `for` | 4 respuestas seguidas de `Apache2 Debian Default Page` | Al caer un backend, Nginx redirige el 100% del tráfico al nodo sano sin cortes. |
| **Monitorización carga** | `curl -H "Host: intranet.asir.lan" http://127.0.0.1/nginx_status` (durante `ab -c 100`) | `Active connections: 102`, `800 800 4924`, `Waiting: 101` | Muestra la reutilización de conexiones Keep-Alive (`4924` peticiones en `800` conexiones) sin rechazos. |
| **Script vigilancia** | `sudo /usr/local/bin/check_web.sh` | `[OK] ... HTTP 200 \| Tiempo: 0.031599s`, exit `0` | Comprueba automáticamente disponibilidad y latencia; devuelve exit ≠ 0 ante caídas. |
| **GoAccess protegido** | `curl -I http://intranet.asir.lan/stats/` y luego `-u ana:asir1234` | `401 Unauthorized` ➔ `200 OK (<title>Server Statistics</title>)` | El panel de estadísticas solo es accesible previa autenticación Basic. |
| **Anti-escaneo `429`** | Bucle de 6 peticiones rápidas a `http://intranet.asir.lan/wp-login.php` | Peticiones 1–2: `404` · Peticiones 3–6: **`429`** | `limit_req` frena automáticamente ráfagas de bots y escáneres de rutas. |

### Tabla de Pruebas de Autenticación Combinada en Nginx (T3.3 — `satisfy any` vs `satisfy all`)

| Modo | Origen | Sin credenciales | Con credenciales (`ana`) |
| :--- | :--- | :---: | :---: |
| **`satisfy any`** *(IP o usuario)* | IP permitida (`127.0.0.1`) | **`200 OK`** | **`200 OK`** |
| **`satisfy any`** *(IP o usuario)* | IP externa (`pc215`) | **`401 Unauthorized`** | **`200 OK`** |
| **`satisfy all`** *(IP y usuario)* | IP permitida (`127.0.0.1`) | **`401 Unauthorized`** | **`200 OK`** |
| **`satisfy all`** *(IP y usuario)* | IP externa (`pc215`) | **`403 Forbidden`** | **`403 Forbidden`** |

### Tabla Comparativa de Rendimiento con ApacheBench (T5.7 — Media de 3 repeticiones, `ab -n 200 -c 20`)

| Prueba | Destino | Media RPS | Latencia media | p95 (ms) | Fallos |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **P1** | Apache vía proxy `/legado/` (HTTP sin `-k`) | 55.61 req/s | 361.41 ms | 467.3 ms | 0 |
| **P2** | Estático en Nginx `/docs/` (HTTP sin `-k`) | 66.95 req/s | 298.91 ms | 321.3 ms | 0 |
| **P3** | P1 con Keep-Alive (`-k`) | **102.58 req/s** | **200.90 ms** | **296.0 ms** | 0 |
| **P4** | Nginx + Varnish (HTTPS sin `-k`) | 36.32 req/s | 554.15 ms | 729.0 ms | 0 |
| **P5** | Balanceador `www.asir.lan` (HTTPS `-k -l`) | 86.33 req/s | 233.48 ms | 618.3 ms | 0 |
| **P6** | Nginx + Varnish (HTTPS `-k`) | **97.78 req/s** | **204.59 ms** | **493.3 ms** | 0 |

![Comparativa T5.7 ab](img/grafico3_comparativa_t5_ab.png)

### Pruebas de Estrés Extremo: Con Varnish Cache vs Sin Varnish (5.000 peticiones · 800–1.000 concurrentes)

| Métrica Medida | Apache Monolítico Directo (Sin Varnish) | Nginx + Varnish Cache (RAM) | Mejora |
| :--- | :---: | :---: | :---: |
| **Rendimiento (RPS)** | 573.71 req/s | **1,281.85 req/s** | **+123.4% más rápido** |
| **Tiempo Total (5.000 reqs)** | 8.715 s | **3.901 s** | **-55.2% tiempo** |
| **Peticiones Fallidas** | **223 fallos** (saturación de hilos) | **0 fallos (100% éxito)** | **100% fiabilidad** |
| **Latencia Máxima (Peor caso)** | 8,476 ms | **3,677 ms** | **-56.6% espera** |

- **Gráfico 1 — Rendimiento y Velocidad (Throughput & Tiempo Total):**
  ![Rendimiento Con/Sin Varnish](img/grafico1_rendimiento.png)
- **Gráfico 2 — Estabilidad y Tolerancia a Fallos (Errores & Latencia Máxima):**
  ![Estabilidad Con/Sin Varnish](img/grafico2_estabilidad.png)

### Galería de Evidencias y Capturas Reales

- **Web Pública NexusAI en producción (`https://eljoviz.servepics.com/`):**
  ![Web NexusAI](img/captura_web_nexusai.png)
- **Panel de Estadísticas GoAccess (`http://intranet.asir.lan/stats/`):**
  ![GoAccess Panel](img/captura_goaccess_panel.png)
- **Resumen T1.1 (HTTP/2, `404`, `304`, `OPTIONS`):**
  ![T1 Resumen](img/captura_t1_curl_resumen.png)
- **T3.3 (`satisfy any` vs `satisfy all` en Nginx):**
  ![T3.3 satisfy](img/captura_t3_satisfy_any_all.png)
- **T5.1 (Proxy Inverso `/legado/` hacia Apache):**
  ![T5.1 Proxy Legado](img/captura_t5_proxy_legado.png)
- **T5.7 (Resultados `ab` 3 repeticiones + `Age` / `X-Varnish`):**
  ![T5.7 Benchmarks ab](img/captura_t5_ab_resultados.png)

---

## 7. Operación y Mantenimiento

- **Validación y recarga segura (sin cortes a usuarios activos):**
  ```bash
  sudo nginx -t && sudo systemctl reload nginx
  sudo apache2ctl -t && sudo systemctl reload apache2
  ```
  *(Usar siempre `reload` en lugar de `restart` tras cambios en VirtualHosts/proxies; `restart` solo al activar/desactivar módulos en Apache o modificar puertos).*
- **Monitorización programada:**
  - El script [`scripts/check_web.sh`](./scripts/check_web.sh) corre cada 5 minutos mediante [`configs/check_web.cron`](./configs/check_web.cron) y escribe en `/var/log/check_web.log`.
  - Para regenerar manualmente el panel GoAccess:
    ```bash
    sudo goaccess /var/log/nginx/access.log --log-format=COMBINED -o /var/www/intranet/stats/index.html
    ```
- **Análisis rápido de logs (`tiempos.log`):**
  ```bash
  # Top 10 IPs y códigos de estado
  awk '{print $1}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr | head -n 10
  awk '{print $9}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr
  ```
- **Rotación de logs:** Gestionada automáticamente por `/etc/logrotate.d/nginx` y `/etc/logrotate.d/apache2` (rotación diaria/semanal, compresión `.gz` y señal `USR1`/`reload` sin perder peticiones). Se recomienda añadir `/var/log/nginx/tiempos.log` y `/var/log/check_web.log` a `/etc/logrotate.d/nginx`.
- **Copias de seguridad:** Respaldar periódicamente `/etc/nginx/`, `/etc/apache2/`, `/etc/varnish/`, `/var/www/`, `/srv/documentacion/` y el almacén de la CA raíz (`/root/ca-asir/` cifrado fuera de línea).

---

## 8. Resolución de Incidencias (Troubleshooting)

| Síntoma | Comprobación / Evidencia en Log | Causa probable | Corrección |
| :--- | :--- | :--- | :--- |
| **`403 Forbidden`** | `error.log`: `client denied by server configuration` o `Permission denied` | Falta `Require all granted` / `allow` de IP, o permisos incorrectos en `/var/www/` (`chmod`/`chown`). | Añadir IP permitida en `Require ip` / `allow`, o ajustar `chmod 755` en directorios y `644` en archivos. |
| **`404` en `alias`** | `error.log`: `open() "/srv/documentaciondocs/..." failed` | Asimetría de barra final `/` entre `location /docs/` y `alias /srv/documentacion`. | Asegurar barra final en ambos: `location /docs/ { alias /srv/documentacion/; }`. |
| **`502 Bad Gateway`** | `error.log`: `connect() failed (111: Connection refused) while connecting to upstream` | El servicio *backend* (Apache o Varnish) está detenido o escuchando en otro puerto/IP. | Arrancar el *backend* (`systemctl start apache2 varnish`) y verificar puerto con `ss -tlnp`. |
| **`504 Gateway Timeout`** | `error.log`: `upstream timed out (110: Connection timed out)` y `urt="60.000"` | El *backend* está bloqueado, saturado o tarda más que `proxy_read_timeout`. | Revisar carga/logs del *backend*, activar caché Varnish delante o aumentar `proxy_read_timeout`. |
| **Escaneo masivo (`/.env`, `/wp-login.php`)** | `tiempos.log`: decenas de `404` por segundo desde la misma IP | Bot automático buscando archivos de configuración o paneles vulnerables. | Activar `limit_req` con `limit_req_status 429` o regla de `fail2ban`. |
| **Certificado no confiado en móvil/curl** | `Verify return code: 21 (unable to verify the first certificate)` | El servidor envía solo el certificado hoja sin la cadena intermedia (`cert.pem` en lugar de `fullchain.pem`). | Apuntar `ssl_certificate` a `fullchain.pem`. |
| **Fallo `401` continuo en Digest** | `WWW-Authenticate: Digest realm="Otro Realm"` | `AuthName` en Apache no coincide letra por letra con el *realm* guardado en `.htdigest`. | Igualar exactamente `AuthName` con el segundo campo de `/etc/apache2/.htdigest`. |
| **Desaparecen cabeceras HSTS/X-Frame en Nginx** | `curl -I` muestra una cabecera nueva pero faltan las del bloque `server` | Se definió un `add_header` dentro de un `location` anulando la herencia. | Repetir todas las cabeceras de seguridad dentro de ese `location`. |

---

## 9. Recomendaciones de Uso

### Para usuarios finales
- **URLs disponibles:**
  - Web principal: `https://eljoviz.servepics.com/` (redirige automáticamente desde HTTP).
  - Balanceador de pruebas: `https://www.asir.lan/`.
  - Panel de estadísticas GoAccess: `http://intranet.asir.lan/stats/` (credenciales de acceso: usuario `ana`).
- **Instalación de confianza para dominios `.asir.lan`:**
  - En **Linux (Chrome/curl):** copiar `asir-ca.crt` a `/usr/local/share/ca-certificates/` y ejecutar `sudo update-ca-certificates`.
  - En **Firefox:** Ajustes ➔ Privacidad y Seguridad ➔ Certificados ➔ Ver certificados ➔ Autoridades ➔ Importar `asir-ca.crt` y marcar *"Confiar en esta CA para identificar sitios web"*.
- **Aviso de caché HSTS:** Una vez visitado un sitio con HSTS, el navegador siempre forzará HTTPS; no usar estos dominios sin certificado válido vigente.

### Para administradores
1. **Nunca editar y recargar a ciegas:** validar siempre con `sudo nginx -t` o `sudo apache2ctl -t` antes de `reload`.
2. **Aislamiento del Backend:** mantener `nftables` y los *Security Groups* restringiendo el puerto `80` del Backend únicamente al Frontend.
3. **Secretos:** nunca subir claves privadas (`.key`, `.pem`) ni hashes de contraseñas a Git; rotar inmediatamente cualquier credencial expuesta.
4. **Control de logs:** revisar periódicamente `/var/log/check_web.log` y los informes de GoAccess para detectar picos de `404` o `502`.

---

## 10. Historial de Cambios y Prueba de Reproducibilidad

| Versión | Fecha | Descripción |
| :--- | :--- | :--- |
| `v1.0` | Nov 2026 | Despliegue inicial AWS (`Nginx + Varnish + Apache + Let's Encrypt + nftables`). |
| `v1.1` | Dic 2026 | Incorporación de sitios virtuales `web1`/`web2`/`intranet`, CA propia (`ASIR Root CA`), TLS 1.3 endurecido, balanceador `upstream`, `check_web.sh`, `log_format tiempos`, GoAccess y `limit_req` (`429`). |
| `v1.2` | Dic 2026 | Automatización completa con `instalar_todo.sh` y `verificar_todo.sh` + Documento de Servicio (T7). |

### Registro de Prueba de Reproducibilidad (VM limpia · 30 minutos)
- **Entorno de prueba:** VM Debian 13 limpia ejecutando `sudo ./instalar_todo.sh` seguido de `sudo ./verificar_todo.sh`.
- **Incidencias detectadas y corregidas durante el empaquetado:**
  1. *Conflicto de puerto 80 entre Apache y Nginx en despliegue todo-en-uno:* corregido en `instalar_todo.sh` moviendo automáticamente Apache al puerto `8080` para que Nginx controle `80`/`443` sin colisión.
  2. *Bloqueo `429` anulado por fase `rewrite` de `return 404`:* sustituido por `try_files $uri =404;` para que `limit_req` actúe antes de servir la respuesta.
  3. *Fallo de acceso a `127.0.0.1:8080` por IPv6 `::1`:* añadido `::1` en `Require ip` de `panel-8080.conf`.
