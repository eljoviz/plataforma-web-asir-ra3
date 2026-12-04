# T1 · Anatomía de HTTP (Criterio a)

[⬅️ Guía Principiantes](./00-guia-principiantes.md) · [Índice Principal](../README.md) · [Siguiente: T2 Apache y Nginx ➡️](./02-T2-apache-nginx-vhosts.md)

---

**Objetivo:** Observar y explicar el protocolo HTTP/1.1 y HTTP/2 con tráfico real mediante `curl` y análisis de paquetes con `tcpdump` / Wireshark.

---

## 1. Pruebas de protocolo con `curl`

Las pruebas se ejecutaron desde cliente real contra el servidor desplegado (`https://eljoviz.servepics.com/` y `http://intranet.asir.lan/legado/` hacia Apache):

### 1.1 Petición `GET` completa (`-v`)
```bash
curl -v https://eljoviz.servepics.com/
```
- **Salida clave:** Negociación `ALPN: server accepted h2` (HTTP/2), certificado Let's Encrypt verificado (`SSL certificate verify ok`), cabecera `x-cache: HIT (desde Varnish)` y respuesta `HTTP/2 200`.
- **Interpretación:** El cliente establece conexión TLS 1.3 con Nginx usando HTTP/2 y recibe los bytes del recurso servido desde la memoria RAM de Varnish.

### 1.2 Petición `HEAD` (`-I`)
```bash
curl -I https://eljoviz.servepics.com/
```
- **Interpretación:** El método `HEAD` solicita únicamente las cabeceras de respuesta sin descargar el cuerpo HTML, permitiendo verificar estado (`200`), caché (`age`, `x-cache`) y cabeceras de seguridad ahorrando ancho de banda.

### 1.3 Recurso inexistente (`404 Not Found`)
```bash
curl -v https://eljoviz.servepics.com/noexiste
```
- **Interpretación:** El servidor devuelve `HTTP/2 404` indicando que la ruta `/noexiste` no existe en el servidor web.

### 1.4 Cabecera `Host` personalizada
```bash
curl -v -H "Host: otro.asir.lan" https://eljoviz.servepics.com/
```
- **Interpretación:** Al recibir una cabecera `Host` que no coincide con otro VirtualHost específico en el puerto 443, el servidor entrega la petición al bloque marcado como `default_server` (`000-default.conf` en Apache o `eljoviz.servepics.com` en Nginx).

### 1.5 Petición condicional (`If-Modified-Since` ➔ `304 Not Modified`)
```bash
curl -sI https://eljoviz.servepics.com/ -H 'If-Modified-Since: Fri, 04 Dec 2026 10:00:00 GMT'
```
- **Interpretación:** Como el archivo no se ha modificado desde la fecha enviada por el cliente, el servidor responde `HTTP/2 304` sin cuerpo, evitando retransmitir el HTML completo.

### 1.6 Métodos permitidos (`OPTIONS`)
```bash
curl -s -X OPTIONS -i http://intranet.asir.lan/legado/
```
- **Salida real (Apache):** `HTTP/1.1 200 OK` y `Allow: GET,POST,OPTIONS,HEAD`.
- **Interpretación:** El método `OPTIONS` consulta al servidor qué métodos HTTP están habilitados para esa ruta (`GET`, `POST`, `OPTIONS`, `HEAD`).

![Resumen pruebas curl T1](../img/captura_t1_curl_resumen.png)

---

## 2. Captura de tráfico real con `tcpdump -w` y Wireshark

Para observar el tráfico HTTP en texto claro sin cifrado TLS, se capturó con `tcpdump` en el salto interno de AWS (`lo`, puerto `6081` entre Nginx y Varnish) mientras se cargaba y recargaba la web desde el navegador:

```bash
sudo tcpdump -i lo -w /tmp/captura_aws.pcap port 6081
```

![Captura Wireshark Keep-Alive T1](../img/evidencias/t1_wireshark_keepalive.jpg)

### Interpretación paquete a paquete de la captura:
1. **Handshake TCP (Paquetes `1`, `2` y `3`):**
   - Paquete `1`: `40270 -> 6081 [SYN]` (inicio de conexión TCP).
   - Paquete `2`: `6081 -> 40270 [SYN, ACK]` (aceptación del servidor).
   - Paquete `3`: `40270 -> 6081 [ACK]` (conexión establecida en 3 pasos).
2. **Primera Petición HTTP (Paquete `4`):** `GET / HTTP/1.1` desde el puerto origen `40270` hacia `6081`.
3. **Primera Respuesta HTTP (Paquete `6`):** `HTTP/1.1 304 Not Modified` en `0.000344` segundos (el navegador valida caché sin descargar de nuevo los datos).
4. **Reutilización de conexión / Keep-Alive (Paquetes `8` y `9`):** En `t = 1.479 s`, una segunda petición `GET / HTTP/1.1` (paquete `8`) y su respuesta `304` (paquete `9`) utilizan **exactamente la misma conexión TCP (`40270 -> 6081`) sin ningún `[SYN]` nuevo**, demostrando que `keep-alive` mantiene el socket abierto hasta cerrarse con `[FIN, ACK]` tras 5 segundos de inactividad (paquetes `11`–`13`).

---

## 3. Respuestas Razonadas

### 3.1 ¿Qué cabecera permite que el cuarto `curl` llegue al sitio por defecto y por qué es la base del hosting virtual?
- La cabecera **`Host`** (`Host: otro.asir.lan`).
- Es la base del *Virtual Hosting* basado en nombre porque permite alojar múltiples sitios web distintos compartiendo **una sola IP pública y un mismo puerto (`80`/`443`)**. El servidor inspecciona esta cabecera en cada petición HTTP para decidir a qué `VirtualHost` o bloque `server` entregar la respuesta; si ningún nombre coincide, sirve el sitio predeterminado.

### 3.2 ¿Qué código obtienes con `If-Modified-Since` y qué ahorra?
- Se obtiene **`304 Not Modified`**.
- **Ahorra ancho de banda (tráfico de red)** y tiempo de lectura/transmisión, ya que el servidor confirma mediante cabeceras que el recurso no ha cambiado y no vuelve a enviar el cuerpo del documento, permitiendo que el navegador reutilice su caché local.

### 3.3 Diferencia entre códigos de estado HTTP
- **`401 Unauthorized` vs `403 Forbidden`:**
  - `401` indica que **falta autenticación** (el servidor no sabe quién eres y envía `WWW-Authenticate` pidiendo credenciales).
  - `403` indica **prohibición explícita** (incluso autenticado o por tu IP, no tienes permisos para acceder y repetir credenciales no lo resolverá).
- **`502 Bad Gateway` vs `504 Gateway Timeout`:**
  - Ambos ocurren cuando un proxy inverso (Nginx/Varnish) habla con un *backend* (Apache). `502` significa que el *backend* está caído, rechazó la conexión o devolvió una respuesta corrupta. `504` significa que el *backend* aceptó la conexión pero **tardó demasiado en contestar** y expiró el *timeout*.
- **`301 Moved Permanently` vs `302 Found`:**
  - `301` es una **redirección permanente** (los navegadores y buscadores actualizan la URL en caché y transfieren el SEO).
  - `302` es una **redirección temporal** (los clientes volverán a pedir la URL original en futuras visitas).

### 3.4 ¿Por qué en HTTPS hace falta SNI? ¿Qué transporte usa HTTP/3 y qué problema de HTTP/2 resuelve?
- **SNI (*Server Name Indication*):** En HTTPS, el cifrado TLS se negocia **antes** de enviar ninguna cabecera HTTP (incluida `Host`). Sin SNI, si varios dominios comparten IP y puerto `443`, el servidor no sabría qué certificado enviar. SNI envía el nombre del dominio en texto claro dentro del primer paquete **`ClientHello`** del *handshake* TLS.
- **HTTP/3:** Utiliza **QUIC sobre UDP** en lugar de TCP. Resuelve el problema del **bloqueo de cabecera de línea (*Head-of-Line blocking*) a nivel de transporte** de HTTP/2: en HTTP/2 sobre TCP, si se pierde un único paquete TCP, todos los flujos multiplexados de esa conexión se detienen esperando la retransmisión; con QUIC sobre UDP cada flujo es independiente y la pérdida de un paquete solo afecta a ese flujo concreto.

### 3.5 Tabla comparativa Apache vs Nginx

| Característica | Apache HTTP Server | Nginx |
| :--- | :--- | :--- |
| **Modelo de procesos** | Basado en procesos o hilos por conexión (`prefork`, `worker`, `event`). Consume más RAM bajo alta concurrencia. | Asíncrono y dirigido por eventos (*event-driven*). Pocos procesos *worker* atienden miles de conexiones simultáneas con muy poca RAM. |
| **`.htaccess`** | **Sí lo soporta.** Permite configurar reglas por directorio sin recargar el servicio, aunque penaliza el rendimiento al buscar el archivo en cada petición. | **No lo soporta.** Toda la configuración se carga en memoria al arrancar/recargar, lo que lo hace mucho más rápido. |
| **Contenido dinámico** | Puede ejecutar código dinámico (ej. PHP) embebido mediante módulos (`mod_php`) o delegarlo a `PHP-FPM`. | No interpreta código dinámico internamente; siempre lo delega mediante FastCGI (`PHP-FPM`) o proxy inverso. |
| **Uso típico** | Backends de aplicaciones web, entornos con `.htaccess` (WordPress, etc.) y alojamiento web clásico. | Proxy inverso, terminador TLS/HTTPS, balanceador de carga y servidor frontal de alto rendimiento para contenido estático. |

---

[⬅️ Guía Principiantes](./00-guia-principiantes.md) · [Índice Principal](../README.md) · [Siguiente: T2 Apache y Nginx ➡️](./02-T2-apache-nginx-vhosts.md)
