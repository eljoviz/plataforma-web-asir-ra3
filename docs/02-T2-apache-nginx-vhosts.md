# T2 · Apache y Nginx: Instalación, Módulos, URLs y Sitios Virtuales (Criterios b, c, d)

[⬅️ T1 Anatomía de HTTP](./01-T1-anatomia-http.md) · [Índice Principal](../README.md) · [Siguiente: T3 Autenticación y Acceso ➡️](./03-T3-autenticacion-acceso.md)

---

## Parte A — Instalación, Versiones y Endurecimiento Inicial (Criterio b)

### 1. Versiones, MPM activo, módulos y puertos (`ss -tlnp`)
- **Nginx (Frontend `172.31.40.241`):**
  - Versión: `nginx/1.26.3` (OpenSSL 3.5.7, soporte **TLS SNI**).
  - Módulos compilados (`sudo nginx -V`): `--with-http_ssl_module`, `--with-http_v2_module`, `--with-http_v3_module`, `--with-http_stub_status_module`, `--with-http_realip_module`, `--with-stream_ssl_module`.
  - Puertos activos (`ss -tlnp`): escucha en `0.0.0.0:80`, `0.0.0.0:443`, `[::]:80` y `[::]:443`.
- **Apache (Backend `172.31.23.225`):**
  - Versión: `Apache/2.4.71 (Debian)`.
  - **MPM activo (`apache2ctl -V`):** **`event`** (`mpm_event`).
  - Puertos activos: escucha en `*:80`, `*:443` y `*:8080`.

### 2. Ocultación de versión (`ServerTokens Prod` / `server_tokens off`)
Por defecto los servidores anuncian su versión exacta y sistema operativo (facilitando la búsqueda de CVEs conocidos):
- **Apache (`/etc/apache2/conf-available/security.conf`):**
  ```apache
  ServerTokens Prod
  ServerSignature Off
  ```
  - Antes: `Server: Apache/2.4.71 (Debian)` ➔ Después: **`Server: Apache`**
- **Nginx ([`configs/nginx/nginx.conf`](../configs/nginx/nginx.conf)):**
  ```nginx
  server_tokens off;
  ```
  - Antes: `server: nginx/1.26.3` ➔ Después: **`server: nginx`**

### 3. Validación de sintaxis antes de `reload` vs `restart`
Al introducir un error intencionado en `/etc/nginx/conf.d/error_prueba.conf` (`server { listen 80 }`, sin punto y coma), `nginx -t` lo detecta inmediatamente en la línea exacta:
```text
[emerg] unexpected "}" in /etc/nginx/conf.d/error_prueba.conf:1
nginx: configuration file /etc/nginx/nginx.conf test failed
```
- **¿Por qué validar siempre antes de `reload`?**
  > Ejecutar `systemctl reload` o `restart` con un error de sintaxis puede tumbar el servicio en producción o impedir la recarga de trabajadores. Validar primero con `nginx -t` o `apache2ctl -t` verifica los ficheros en frío **sin interrumpir el tráfico activo**: si hay un error, el servicio sigue funcionando con la configuración previa cargada en memoria hasta corregirlo.
- **`reload` vs `restart`:** `reload` aplica cambios en VirtualHosts/proxies enviando `SIGHUP` sin cerrar conexiones activas; `restart` detiene y vuelve a arrancar el proceso (necesario al cambiar puertos `Listen` o cargar módulos de Apache).

---

## Parte B — Sitios Virtuales y Selección de `location` (Criterio d)

### 4. Sitios virtuales en Apache (`web1`, `web2` y `panel:8080`)
Configurados en [`configs/apache/web1.conf`](../configs/apache/web1.conf), [`configs/apache/web2.conf`](../configs/apache/web2.conf) y [`configs/apache/panel-8080.conf`](../configs/apache/panel-8080.conf):
- `web1.asir.lan` y `web2.asir.lan`: basados en nombre (`*:80`), cada uno con su `DocumentRoot`, logs propios y `Options -Indexes`.
- `panel.asir.lan` (puerto `8080`): sitio por puerto restringido a la red interna con `Require ip 127.0.0.1 ::1 172.31.0.0/16 192.168.10.0/24`.

### 5. `apache2ctl -S` y sitio por defecto
Al ejecutar `sudo apache2ctl -S`, Apache lista los NameVirtualHosts del puerto 80. Si un cliente pide la IP directa sin cabecera `Host` conocida (ej. `http://172.31.23.225/`), Apache sirve el **primer VirtualHost definido** (`000-default.conf`, marcado como `default server`). Para evitar exponer una web concreta por IP, se configura `000-default.conf` con una página neutra o de rechazo (`403`/`444`).

### 6. Nginx: `intranet.asir.lan` y `default_server` con `return 444`
En [`configs/nginx/intranet.conf`](../configs/nginx/intranet.conf) se define un bloque `default_server` en puerto 80:
```nginx
server {
    listen 80 default_server;
    server_name _;
    return 444;
}
```
Al probar con `curl -v -H "Host: x.asir.lan" http://98.91.252.85/`, Nginx responde con `curl: (52) Empty reply from server`: el código interno **`444`** cierra el socket TCP al instante sin enviar cabeceras ni cuerpo, protegiendo el servidor contra escaneos por IP o dominios falsos.

### 7. Ejercicio de selección de `location` en Nginx
Nginx evalúa los `location` siguiendo **4 reglas estrictas**:
1. Coincidencia exacta **`=`** (gana siempre y termina).
2. Prefijo más largo; si ese prefijo ganador lleva **`^~`**, se detiene y no evalúa expresiones regulares.
3. Expresiones regulares (**`~`** sensible a mayúsculas, **`~*`** insensible) en **orden de aparición en el archivo** (gana la primera que coincida).
4. Si ninguna regex coincide, se usa el prefijo más largo recordado en el paso 2.

| Petición | Bloque Ganador | Explicación |
| :--- | :---: | :--- |
| **`/`** | **`A`** (`location /`) | Solo coincide el prefijo `/`. |
| **`/docs/`** | **`F`** (`location = /docs/`) | Coincidencia exacta `=` tiene máxima prioridad sobre prefijos y regex. |
| **`/docs/guia.html`** | **`B`** (`location /docs/`) | No aplica ninguna regex; entre `/` y `/docs/` gana el prefijo más largo (`/docs/`). |
| **`/docs/guia.pdf`** | **`E`** (`location ~ ^/docs/.*\.pdf$`) | El prefijo `/docs/` no lleva `^~`, así que las regex evalúan y gana `E`. |
| **`/docs/logo.PNG`** | **`D`** (`location ~* \.(png\|css)$`) | La regex `~*` es insensible a mayúsculas, coincide con `.PNG` y gana al prefijo `/docs/`. |
| **`/static/logo.png`** | **`C`** (`location ^~ /static/`) | El modificador `^~` bloquea la evaluación de expresiones regulares, evitando que entre `D`. |
| **`/img/logo.png`** | **`D`** (`location ~* \.(png\|css)$`) | El prefijo más largo es `/` (sin `^~`), evalúa regex y gana `D`. |

---

## Parte C — Módulos, Mapeo de URLs y Cabeceras (Criterio c)

### 8. Gestión de módulos en Apache (`apache2ctl -M`)
```bash
sudo a2enmod rewrite headers userdir status
sudo a2dismod -f autoindex
sudo systemctl restart apache2
```
Verificado antes/después con `sudo apache2ctl -M`: aparecen `headers_module`, `rewrite_module`, `status_module`, `userdir_module` y desaparece `autoindex_module` (evitando listar ficheros de carpetas sin `index.html`).

### 9. Alias, redirección `301`, URLs amigables y `last` vs `break`
- **`Alias` / `alias` (`/docs/` ➔ `/srv/documentacion/`):** Sirve ficheros desde una ruta fuera del `DocumentRoot`. *Regla crítica en Nginx:* usar siempre barra final en ambos lados (`location /docs/ { alias /srv/documentacion/; }`) para evitar errores `404` por concatenación de rutas.
- **Redirección permanente `301` (`/viejo` ➔ `/nuevo`):** `Redirect 301 /viejo /nuevo` (Apache) y `location = /viejo { return 301 /nuevo; }` (Nginx).
- **URL amigable interna (`/articulo/42`):**
  - Apache: `RewriteRule ^/articulo/([0-9]+)$ /articulo.html?id=$1 [L]`
  - Nginx: `rewrite ^/articulo/([0-9]+)$ /destino_articulo?id=$1 last;`
  - El cliente recibe `200 OK` directamente sin ver el cambio interno de URI.
- **Diferencia entre `rewrite ... last` y `rewrite ... break` en Nginx:**
  - **`last`** reescribe la URI y **reinicia la búsqueda de bloques `location`**: en nuestra prueba `/con-last/prueba.html` salta a `location /destino/` devolviendo `"Interceptado por location /destino/ gracias a LAST"`.
  - **`break`** reescribe la URI pero **permanece dentro del `location` actual** sin volver a evaluar otros bloques: `/con-break/prueba.html` busca directamente el fichero físico `/var/www/intranet/destino/prueba.html` en disco.

### 10. Cabeceras de seguridad y trampa de herencia de `add_header`
- En Apache (`mod_headers`) y Nginx (`add_header`) añadimos:
  - `X-Content-Type-Options: nosniff` (evita *MIME sniffing*).
  - `X-Frame-Options: SAMEORIGIN` (protege contra *Clickjacking*).
- **¿Qué ocurre si añades otro `add_header` dentro de un `location` en Nginx?**
  > En Nginx, `add_header` **no se suma**, sino que **anula por completo la herencia** del bloque padre. En nuestra prueba `/prueba-header` (que añadía `add_header X-Prueba "solo-este-location";`), desaparecieron automáticamente `X-Content-Type-Options` y `X-Frame-Options`. Si necesitas una cabecera concreta en un `location`, debes volver a escribir todas las cabeceras de seguridad dentro de ese bloque.

---

[⬅️ T1 Anatomía de HTTP](./01-T1-anatomia-http.md) · [Índice Principal](../README.md) · [Siguiente: T3 Autenticación y Acceso ➡️](./03-T3-autenticacion-acceso.md)
