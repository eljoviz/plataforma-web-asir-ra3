# 08 · Manual de Operación, Mantenimiento y Troubleshooting

[⬅️ Arquitectura AWS y Failover](./07-arquitectura-aws-failover.md) · [Índice Principal](../README.md)

---

## 1. Operación Diaria de Servicios

### Validar antes de aplicar cambios (obligatorio)
```bash
sudo nginx -t && sudo systemctl reload nginx
sudo apache2ctl -t && sudo systemctl reload apache2
```
- **Cuándo usar `reload`:** cambios en VirtualHosts, rutas `location`, proxies, redirecciones o cabeceras (no corta conexiones activas).
- **Cuándo usar `restart`:** cambios de puerto `Listen`, activación/desactivación de módulos Apache (`a2enmod`/`a2dismod`) o cambios en Varnish (`default.vcl`).

### Comprobación de estado y puertos activos
```bash
sudo systemctl status nginx apache2 varnish --no-pager
sudo ss -tlnp | grep -E ':(80|443|6081|8080|8081)\b'
```

---

## 2. Rotación de Logs, Monitorización y Copias de Seguridad

### Rotación de logs (`logrotate`)
Los logs estándar (`/var/log/nginx/access.log`, `/var/log/apache2/*.log`) rotan automáticamente mediante `/etc/logrotate.d/nginx` y `/etc/logrotate.d/apache2`. Para incluir también nuestros logs personalizados (`tiempos.log` y `check_web.log`), se recomienda asegurar estas líneas en `/etc/logrotate.d/nginx`:
```text
/var/log/nginx/*.log /var/log/check_web.log {
    daily
    missingok
    rotate 14
    compress
    delaycompress
    notifempty
    sharedscripts
    postrotate
        invoke-rc.d nginx rotate >/dev/null 2>&1 || true
    endscript
}
```

### Vigilancia y actualización de estadísticas
- [`scripts/check_web.sh`](../scripts/check_web.sh) se ejecuta cada 5 minutos mediante [`configs/check_web.cron`](../configs/check_web.cron). Consultar historial: `tail -n 30 /var/log/check_web.log`.
- Regenerar informe GoAccess bajo demanda:
  ```bash
  sudo goaccess /var/log/nginx/access.log --log-format=COMBINED -o /var/www/intranet/stats/index.html
  ```

### Renovación de certificados
- **Let's Encrypt (`eljoviz.servepics.com`):** validez de **90 días**; renovación automática con `certbot renew --dry-run` (verificación) y timer `certbot.timer`.
- **CA Propia (`ASIR Root CA`):** certificados hoja válidos **397 días**; renovar regenerando con el `.csr` antes de su fecha `notAfter`.

### Copias de seguridad recomendadas
```bash
sudo tar -czf /root/backup_web_$(date +%F).tar.gz \
  /etc/nginx /etc/apache2 /etc/varnish /var/www /srv/documentacion /etc/nftables.conf
```
*(La clave privada de la CA raíz `/root/ca-asir/asir-ca.key` debe resguardarse cifrada offline).*

---

## 3. Guía Extendida de Resolución de Incidencias (Runbook)

| Síntoma | Dónde mirar | Causa probable | Solución verificada |
| :--- | :--- | :--- | :--- |
| **`403 Forbidden`** | `/var/log/nginx/error.log` o `/var/log/apache2/error.log` | IP no permitida en `Require ip` / `allow`, o falta `index.html` con `Options -Indexes`. | Añadir la subred correcta (incluyendo `::1` si hay IPv6 local) y verificar permisos `755`/`644`. |
| **`404` en ruta `alias`** | `error.log`: `open() "/srv/documentacionarchivo" failed` | Falta barra final `/` en `location` o en `alias`. | Escribir `location /docs/ { alias /srv/documentacion/; }`. |
| **`502 Bad Gateway`** | `error.log`: `Connection refused while connecting to upstream` | Apache o Varnish están detenidos o en otro puerto. | `sudo systemctl start apache2 varnish` y revisar puertos con `ss -tlnp`. |
| **`504 Gateway Timeout`** | `error.log`: `upstream timed out` y `urt="60.000"` | El *backend* está bloqueado o responde demasiado lento. | Revisar carga de CPU/BD en *backend*, habilitar caché Varnish o ajustar `proxy_read_timeout`. |
| **`429 Too Many Requests`** | `/var/log/nginx/tiempos.log` | Se superó `rate=5r/m` de `limit_req` en `/.env` o `/wp-login.php`. | Comportamiento esperado ante bots; esperar 12–15 s para uso legítimo. |
| **Aviso de certificado en Firefox** | Barra del navegador (`SEC_ERROR_UNKNOWN_ISSUER`) | Firefox usa almacén propio independiente del de Debian. | Importar `asir-ca.crt` en *Ajustes ➔ Certificados ➔ Autoridades*. |
| **`401` continuo en Digest** | `WWW-Authenticate: Digest realm="..."` | `AuthName` distinto al *realm* de `.htdigest`. | Igualar `AuthName` exactamente con el campo 2 de `.htdigest`. |
| **Faltan cabeceras de seguridad** | `curl -I` | Se declaró un `add_header` dentro de un `location` hijo en Nginx. | Repetir todas las cabeceras de seguridad dentro de ese `location`. |
| **AWS EC2 cambia de IP al reiniciar** | Panel AWS EC2 / `dig eljoviz.servepics.com` | Instancia sin Elastic IP. | Actualizar el registro A en No-IP con la nueva IP pública del **Frontend** (Varnish). |

---

## 4. Recomendaciones de Uso

### Para usuarios finales
- Acceder siempre a **`https://eljoviz.servepics.com/`** o **`https://www.asir.lan/`**. Si entras por `http://`, el servidor te redirigirá automáticamente de forma segura.
- Para consultar las estadísticas en **`http://intranet.asir.lan/stats/`**, solicita usuario y contraseña al administrador (`ana`).
- No aceptes excepciones manuales en navegadores si el certificado muestra error de entidad desconocida; importa primero `asir-ca.crt` siguiendo la [Guía para Principiantes](./00-guia-principiantes.md).

### Para administradores
- Mantén siempre el patrón **validar ➔ recargar** (`nginx -t && systemctl reload nginx`).
- No expongas jamás `/nginx_status` ni `/server-status` a Internet (`0.0.0.0/0`).
- Revisa periódicamente `/var/log/check_web.log` y los informes de GoAccess para anticipar caídas o ataques de escaneo.
- No subas claves privadas (`.key`, `.pem`) ni ficheros `.htpasswd`/`.htdigest` a GitHub.

---

[⬅️ Arquitectura AWS y Failover](./07-arquitectura-aws-failover.md) · [Índice Principal](../README.md)
