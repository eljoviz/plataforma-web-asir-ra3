# T6 · Logs, Estadísticas, GoAccess y Seguridad Anti-Escaneo (Criterio i)

[⬅️ T5 Proxy Inverso y Balanceo](./05-T5-proxy-balanceo-rendimiento.md) · [Índice Principal](../README.md) · [Siguiente: Arquitectura AWS y Failover ➡️](./07-arquitectura-aws-failover.md)

---

## 1. Formatos de Log con Tiempos de Respuesta (`tiempos`)

### En Nginx ([`configs/nginx/nginx.conf`](../configs/nginx/nginx.conf))
```nginx
log_format tiempos '$remote_addr - $remote_user [$time_local] '
                   '"$request" $status $body_bytes_sent '
                   'rt=$request_time urt="$upstream_response_time"';
access_log /var/log/nginx/tiempos.log tiempos;
```
- **`$request_time` (`rt`):** tiempo total desde que Nginx recibe el primer byte del cliente hasta que envía el último byte.
- **`$upstream_response_time` (`urt`):** tiempo que tardó el servidor *backend* en responder. Permite diferenciar si una lentitud proviene de la red del cliente o de un *backend* sobrecargado.

### En Apache (`/etc/apache2/apache2.conf`)
```apache
LogFormat "%h %l %u %t \"%r\" %>s %O %D" tiempos
CustomLog ${APACHE_LOG_DIR}/tiempos.log tiempos
```
- **`%D`:** tiempo empleado en atender la petición medido en **microsegundos**.

![Log de tiempos en Nginx](../img/evidencias/t6_log_format_tiempos.png)

---

## 2. Estadísticas de Logs con `awk`, `sort` y `uniq`

Consultas ejecutadas sobre `/var/log/nginx/tiempos.log`:
```bash
# Top 10 IPs
awk '{print $1}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr | head -n 10

# Distribución de códigos HTTP
awk '{print $9}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr

# Top 10 URLs
awk '{print $7}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr | head -n 10

# Top URLs con error 404
awk '$9 == 404 {print $7}' /var/log/nginx/tiempos.log | sort | uniq -c | sort -nr

# Peticiones lentas con tiempo > 0,5 s
awk '{for(i=1;i<=NF;i++) if($i ~ /^rt=/) {split($i,a,"="); if(a[2]+0 > 0.5) print $0}}' /var/log/nginx/tiempos.log
```
Todas las respuestas estuvieron por debajo de `0.005 s` gracias a la aceleración en RAM de Varnish Cache (0 líneas por encima de `0.5 s`), mientras que en los `404` destacan las rutas de escaneo generadas (`/wp-login.php`, `/.env`, `/noexiste`).

![Análisis awk/sort/uniq](../img/evidencias/t6_awk_sort_uniq.png)

---

## 3. Informe Visual con GoAccess Protegido con Basic Auth

Instalado `goaccess 1.9.3` y generado el informe interactivo sobre más de **57.000 peticiones** de `/var/log/nginx/access.log`:
```bash
sudo goaccess /var/log/nginx/access.log --log-format=COMBINED -o /var/www/intranet/stats/index.html
```
Publicado en `http://intranet.asir.lan/stats/` protegido con `auth_basic` ([`configs/nginx/intranet.conf`](../configs/nginx/intranet.conf)):
- Sin credenciales devuelve `HTTP/1.1 401 Unauthorized`.
- Con usuario `ana` devuelve `200 OK` mostrando el dashboard completo de GoAccess.

| Verificación `401` / `200` con `curl` | Panel Gráfico Real de GoAccess (Chrome) |
| :---: | :---: |
| ![GoAccess curl](../img/evidencias/t6_goaccess_auth_curl.png) | ![GoAccess Panel](../img/captura_goaccess_panel.png) |

---

## 4. Casos Clave de Diagnóstico de Incidencias en Logs

1. **`403 Forbidden` por permisos / IP:** En `error.log` aparece `client denied by server configuration` o `Permission denied`. Se soluciona revisando `Require all granted`/`allow` y permisos `755` (directorios) / `644` (ficheros).
2. **`alias` mal formado en Nginx:** Si falta o sobra la barra final `/` (`location /docs/ { alias /srv/documentacion; }`), `error.log` registra `open() "/srv/documentacionguia.html" failed`. Ambas rutas deben terminar en `/`.
3. **`502 Bad Gateway`:** `error.log` registra `connect() failed (111: Connection refused) while connecting to upstream`. Indica que el *backend* (Apache o Varnish) está caído o escuchando en otro puerto.
4. **`504 Gateway Timeout`:** `error.log` registra `upstream timed out (110: Connection timed out)` y en `tiempos.log` aparece `urt="60.000"`. El *backend* aceptó la conexión pero tardó demasiado en responder.
5. **Escaneo de rutas (`/.env`, `/wp-login.php`):** Ráfagas continuas de `404` desde una misma IP buscando archivos sensibles o paneles de CMS.
6. **Certificado sin cadena intermedia:** `openssl s_client` muestra `Verify return code: 21 (unable to verify the first certificate)` cuando se configura `cert.pem` en lugar de `fullchain.pem`.

---

## 5. Medida Automatizada contra Escaneo: `limit_req` con código `429`

Para frenar bots que escanean rutas sensibles (`/.env`, `/wp-login.php`, `/wp-admin`), se definió una cubeta de tasa por IP en [`configs/nginx/nginx.conf`](../configs/nginx/nginx.conf):
```nginx
limit_req_zone $binary_remote_addr zone=antiescaneo:10m rate=5r/m;
```
Y se aplicó en [`configs/nginx/intranet.conf`](../configs/nginx/intranet.conf):
```nginx
location ~ /(\.env|wp-login\.php|wp-admin) {
    limit_req zone=antiescaneo burst=1 nodelay;
    limit_req_status 429;
    try_files $uri =404;
}
```
> **Detalle técnico importante (Fases de Nginx):** Se usa `try_files $uri =404;` (evaluado en fase *content*) en lugar de `return 404;` (evaluado en fase *rewrite*). Como `limit_req` se ejecuta en la fase *preaccess* (después de *rewrite* y antes de *content*), usar `return 404` habría devuelto el `404` antes de que `limit_req` llegara a ejecutarse. Con `try_files`, las peticiones 1 y 2 devuelven `404` y a partir de la 3.ª Nginx bloquea automáticamente el escaneo devolviendo **`HTTP 429 Too Many Requests`**.

---

[⬅️ T5 Proxy Inverso y Balanceo](./05-T5-proxy-balanceo-rendimiento.md) · [Índice Principal](../README.md) · [Siguiente: Arquitectura AWS y Failover ➡️](./07-arquitectura-aws-failover.md)
