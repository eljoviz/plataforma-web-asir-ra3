# T5 · Proxy Inverso, Balanceo de Carga y Rendimiento (Criterios g, h)

[⬅️ T4 CA Propia y HTTPS](./04-T4-ca-propia-https.md) · [Índice Principal](../README.md) · [Siguiente: T6 Logs y GoAccess ➡️](./06-T6-logs-goaccess-seguridad.md)

---

## Parte A — Arquitectura: Proxy Inverso y Balanceo (Criterio g)

### 1. Proxy Inverso `/legado/` y propagación de IP real (`mod_remoteip`)
En [`configs/nginx/intranet.conf`](../configs/nginx/intranet.conf) se expone la ruta `/legado/` hacia Apache (`172.31.23.225:80`) reenviando la identidad del cliente original:
```nginx
location /legado/ {
    proxy_pass http://172.31.23.225/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```
- **Por qué hace falta:** sin estas cabeceras, Apache registraría en su `access.log` únicamente la IP privada del proxy (`172.31.40.241`). Habilitando `mod_remoteip` (`RemoteIPHeader X-Forwarded-For`, `RemoteIPTrustedProxy 172.31.40.241`), Apache reemplaza la IP del proxy por la IP real del usuario en los logs y controles `Require ip`.

![Prueba Proxy Inverso /legado](../img/captura_t5_proxy_legado.png)

### 2. Balanceador de carga con Nginx `upstream` (`www.asir.lan`)
Configurado en [`configs/nginx/www-balanceador.conf`](../configs/nginx/www-balanceador.conf) con terminación TLS (`www.crt`), redirección `301` desde HTTP y reparto entre los dos servidores reales:
```nginx
upstream balanceador_asir {
    server 172.31.23.225:80 max_fails=2 fail_timeout=10s;
    server 127.0.0.1:8081 max_fails=2 fail_timeout=10s;
}
```
- **Justificación técnica frente a HAProxy:** En nuestra arquitectura en producción sobre AWS, Nginx ya actúa como servidor de borde y terminador TLS en los puertos `80`/`443`. Aprovechar el módulo nativo `upstream` de Nginx evita introducir un segundo proxy delante compitiendo por los mismos puertos, reduce el consumo de RAM y la superficie de ataque, y cumple de forma equivalente con terminación TLS, *Round-Robin*, conmutación automática ante caídas (`max_fails`/`fail_timeout`), persistencia (`ip_hash;`) y monitorización (`stub_status`).

### 3. Demostración de reparto *Round-Robin* y conmutación (*Failover*)
- **Reparto normal:** 4 peticiones seguidas a `https://www.asir.lan/` alternan equitativamente entre `NexusAI` (Nginx `:8081`) y `Apache2 Debian Default Page` (Apache `:80`).
- **Conmutación ante fallo:** al deshabilitar `ia-backend`, Nginx detecta el fallo y conmuta automáticamente el 100% de las peticiones hacia Apache sin ningún error para el cliente.

| Reparto Round-Robin normal | Conmutación tras caída de un Backend |
| :---: | :---: |
| ![Reparto Round-Robin](../img/evidencias/t5_balanceo_roundrobin.png) | ![Conmutación Failover](../img/evidencias/t5_failover_conmutacion.png) |

### 4. Persistencia de sesión y el problema del carrito
- En Nginx la afinidad de sesión se activa con `ip_hash;` dentro de `upstream` (en HAProxy con `cookie SRV insert`).
- **Relación con el carrito de la compra:** Si una aplicación guarda la sesión o el carrito del usuario en la memoria/disco local de un servidor concreto, un balanceador *Round-Robin* puro enviaría su siguiente clic al otro servidor, donde la sesión no existe y el usuario vería su carrito vacío. La persistencia garantiza que un cliente permanezca siempre en el mismo *backend* (o se resuelve centralizando sesiones en Redis/BD).

---

## Parte B — Monitorización y Rendimiento (Criterio h)

### 5. Monitor `stub_status` durante prueba de carga (`ab -c 100`)
Activado en `/nginx_status` restringido por IP (`allow 127.0.0.1; allow 172.31.0.0/16; allow 192.168.10.0/24; deny all;` — devuelve `403 Forbidden` desde Internet).

![stub_status bajo carga ab -c 100](../img/evidencias/t5_stub_status_carga.jpg)

**Interpretación de los campos observados durante la carga (`ab -n 3000 -c 100 -k`):**
- **`Active connections: 102`:** 100 conexiones concurrentes de `ab` más la consulta actual.
- **`server accepts handled requests` (`800 800 4924`):** 800 conexiones TCP aceptadas, 800 atendidas (0 perdidas: `accepts == handled`) y 4.924 peticiones HTTP procesadas gracias a la reutilización *Keep-Alive*.
- **`Reading: 0` / `Writing: 1` / `Waiting: 101`:** 101 conexiones *keep-alive* abiertas en espera de nuevas peticiones.

### 6. Vigilancia automatizada: [`scripts/check_web.sh`](../scripts/check_web.sh) + Cron
El script comprueba cada 5 minutos ([`configs/check_web.cron`](../configs/check_web.cron)) una lista de URLs usando `curl -w "%{http_code} %{time_total}"`, imprime estado y latencia en `/var/log/check_web.log` y retorna `exit 1` si alguna URL falla (`>= 400` o `000`).

### 7. Pruebas de carga con `ab` (Media de 3 repeticiones · `ab -n 200 -c 20`)

| Prueba | Destino | Media RPS | Latencia media | p95 (ms) | Fallos |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **P1** | Apache vía proxy `/legado/` (HTTP sin `-k`) | 55.61 req/s | 361.41 ms | 467.3 ms | 0 |
| **P2** | Estático en Nginx `/docs/` (HTTP sin `-k`) | 66.95 req/s | 298.91 ms | 321.3 ms | 0 |
| **P3** | P1 con Keep-Alive (`-k`) | **102.58 req/s** | **200.90 ms** | **296.0 ms** | 0 |
| **P4** | Nginx + Varnish (HTTPS sin `-k`) | 36.32 req/s | 554.15 ms | 729.0 ms | 0 |
| **P5** | Balanceador `www.asir.lan` (HTTPS `-k -l`) | 86.33 req/s | 233.48 ms | 618.3 ms | 0 |
| **P6** | Nginx + Varnish (HTTPS `-k`) | **97.78 req/s** | **204.59 ms** | **493.3 ms** | 0 |

![Resultados ab T5.7](../img/captura_t5_ab_resultados.png)
![Gráfico comparativo T5.7](../img/grafico3_comparativa_t5_ab.png)

### Pruebas de Estrés Extremo: Con Varnish vs Sin Varnish (5.000 reqs · 800–1.000 concurrentes)

| Parámetro | Apache Directo (Sin Caché) | Nginx + Varnish Cache (RAM) | Mejora |
| :--- | :---: | :---: | :---: |
| **RPS** | 573.71 req/s | **1,281.85 req/s** | **+123.4%** |
| **Tiempo Total** | 8.715 s | **3.901 s** | **-55.2%** |
| **Errores / Fallos** | **223 peticiones fallidas** | **0 fallos (100% éxito)** | **+100% fiabilidad** |
| **Latencia Máxima** | 8,476 ms | **3,677 ms** | **-56.6%** |

| Rendimiento (RPS & Tiempo) | Estabilidad (Errores & Latencia Máx) |
| :---: | :---: |
| ![Gráfico 1 Rendimiento](../img/grafico1_rendimiento.png) | ![Gráfico 2 Estabilidad](../img/grafico2_estabilidad.png) |

### 8. Conclusiones Razonadas
1. **¿Qué servidor rinde más con estáticos y por qué?** **Nginx** (y aún más con **Varnish Cache** en RAM), gracias a su arquitectura asíncrona dirigida por eventos con mínimo consumo de RAM y ausencia de búsqueda `.htaccess`, frente a Apache que asigna hilos y colapsa su `MaxRequestWorkers` antes.
2. **¿Cuánto cuesta TLS?** Sin *keep-alive*, el *handshake* TLS en cada conexión añade ~200–255 ms extra de latencia y reduce el rendimiento a casi la mitad (`P4`: 36.32 req/s frente a `P2`: 66.95 req/s).
3. **¿Qué aporta `keep-alive` (`-k`)?** Reutiliza el túnel TCP y la sesión TLS ya negociada para múltiples peticiones, multiplicando los RPS (`P3`: 102.58 vs `P1`: 55.61; `P6`: 97.78 vs `P4`: 36.32).
4. **Limitaciones de `ab`:** Solo soporta HTTP/1.1 (no mide multiplexación de HTTP/2 ni HTTP/3), corre en un único hilo cliente (puede saturar CPU local en HTTPS), solicita una única URL fija sin recursos secundarios ni tiempos de espera humanos, y desde el aula hacia AWS Virginia la latencia RTT de Internet (~200 ms) condiciona las pruebas sin `-k`.

---

[⬅️ T4 CA Propia y HTTPS](./04-T4-ca-propia-https.md) · [Índice Principal](../README.md) · [Siguiente: T6 Logs y GoAccess ➡️](./06-T6-logs-goaccess-seguridad.md)
