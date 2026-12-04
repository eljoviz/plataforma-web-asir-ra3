# 07 · Arquitectura en Producción AWS, Varnish Cache y DNS Failover

[⬅️ T6 Logs y GoAccess](./06-T6-logs-goaccess-seguridad.md) · [Índice Principal](../README.md) · [Siguiente: Operación y Troubleshooting ➡️](./08-operacion-y-troubleshooting.md)

---

Esta guía documenta la infraestructura real desplegada en **Amazon Web Services (AWS EC2)** con dos instancias Debian 13 desacopladas, protección Zero-Trust mediante `nftables` y un sistema automático de **DNS Failover** con No-IP.

---

## 1. Topología de Dos Capas (Normal vs Contingencia)

```mermaid
flowchart LR
    U["Usuario Internet"] -->|"https://eljoviz.servepics.com"| F["Frontend AWS (Nginx + Varnish)"]
    F -->|"VPC Privada 172.31.23.225:80"| B["Backend AWS (Apache 2.4 + nftables)"]
    F -->|"127.0.0.1:8081"| N["NexusAI (Web Informática e IA)"]
    B -.->|"Sondeo cada 5s (dns-failover.service)"| F
    B -.->|"Si Frontend cae: API No-IP + abre nftables"| DNS["No-IP DNS"]
```

### Web Pública en Producción (`https://eljoviz.servepics.com/`)
Desplegada detrás de Varnish Cache y Nginx HTTP/2 con diseño moderno **NexusAI — Informática e Inteligencia Artificial**:

![Web Pública NexusAI en HTTPS](../img/captura_web_nexusai.png)

---

## 2. Varnish Cache 7.7: Velocidad y Alta Disponibilidad

Configurado en [`configs/varnish/default.vcl`](../configs/varnish/default.vcl):
- **Caché en RAM (`malloc 256MB`):** Almacena respuestas HTTP en memoria para servirlas en submilisegundos (`X-Cache: HIT (desde Varnish)`) sin generar carga en Apache.
- **Sonda de salud (`backend_probe`):** Comprueba cada 3 segundos (`timeout 2s`, ventana `5`, umbral `3`) si el servidor origen responde.
- **Grace Mode (`1h`):** Si el servidor de fondo sufre una caída temporal, Varnish continúa sirviendo la copia en caché a los clientes durante **1 hora**, evitando mostrar errores `502`/`503`.

### Optimización de Nginx frente a alta concurrencia (`ab -c 800`)
Durante las pruebas extremas (`ab -n 5000 -c 800`), la configuración por defecto de Nginx (`worker_connections 768`) provocó errores `SSL handshake failed (5)` por agotamiento de descriptores. Se resolvió ajustando:
- `worker_connections 4096;` en [`configs/nginx/nginx.conf`](../configs/nginx/nginx.conf).
- `keepalive 200;` en el `upstream` hacia Varnish ([`configs/nginx/eljoviz.servepics.com.conf`](../configs/nginx/eljoviz.servepics.com.conf)).

---

## 3. Cortafuegos Zero-Trust (`nftables`)

- **Frontend ([`configs/nftables-frontend.rules`](../configs/nftables-frontend.rules)):** Política por defecto `drop`; solo acepta `lo`, conexiones establecidas/relacionadas, `ICMP`, SSH (`22`), HTTP (`80`) y HTTPS (`443`).
- **Backend ([`configs/nftables-backend.rules`](../configs/nftables-backend.rules)):** Política por defecto `drop`; **bloquea todo acceso web público directo desde Internet**, permitiendo el tráfico al puerto `80` **únicamente desde la IP privada del Frontend (`172.31.40.241`)**.

---

## 4. Demonio Centinela de DNS Failover Automático

Para evitar un **punto único de fallo (SPOF)** en caso de caída completa de la instancia Frontend (Varnish + Nginx), se implementó en la instancia Backend el servicio systemd [`dns-failover.service`](../configs/failover/dns-failover.service) que ejecuta el script [`dns-failover.sh`](../configs/failover/dns-failover.sh) (parametrizado mediante [`failover.conf.example`](../configs/failover/failover.conf.example) sin credenciales en Git):

1. **Vigilancia continua:** Cada 5 segundos (`CHECK_INTERVAL=5`), Apache sondea por la red privada la salud del Frontend (`http://172.31.40.241:80/`).
2. **Conmutación automática (Failover):** Si detecta **3 fallos seguidos** (`MAX_FAILS=3`), el demonio:
   - Abre en caliente los puertos `80` y `443` en `nftables` del Backend para aceptar tráfico público.
   - Llama automáticamente a la API dinámica de **No-IP** (`dynupdate.no-ip.com`) actualizando `eljoviz.servepics.com` hacia la IP pública del Backend.
3. **Recuperación automática (Failback):** En cuanto el Frontend vuelve a responder, restaura las reglas restrictivas de `nftables` (`/etc/nftables.conf`) y devuelve el DNS en No-IP hacia el Frontend.

---

[⬅️ T6 Logs y GoAccess](./06-T6-logs-goaccess-seguridad.md) · [Índice Principal](../README.md) · [Siguiente: Operación y Troubleshooting ➡️](./08-operacion-y-troubleshooting.md)
