# T3 · Autenticación y Control de Acceso (Criterio e)

[⬅️ T2 Apache y Nginx](./02-T2-apache-nginx-vhosts.md) · [Índice Principal](../README.md) · [Siguiente: T4 CA Propia y HTTPS ➡️](./04-T4-ca-propia-https.md)

---

## 1. Zonas protegidas en Apache (`web1.asir.lan`)

Todas las directivas están recogidas en [`configs/apache/web1.conf`](../configs/apache/web1.conf):

### 1.1 `/privado/` — Basic Auth con `bcrypt` (`htpasswd -B`)
```bash
sudo htpasswd -cbB /etc/apache2/.htpasswd ana asir1234
sudo htpasswd -bB /etc/apache2/.htpasswd luis asir1234
```
- Sin credenciales devuelve `401 Unauthorized` con `WWW-Authenticate: Basic realm="Zona Privada"`; con `ana:asir1234` devuelve `200 OK`.

![Prueba Basic /privado](../img/evidencias/t3_basic_privado.png)

### 1.2 `/digest/` — Digest Auth y fallo intencionado de *realm*
Se genera `/etc/apache2/.htdigest` para `ana` bajo el realm `"Zona Digest"`.
- Con `AuthName "Zona Digest"` coincide el hash MD5 y concede acceso (`200 OK`).
- **Provocando el fallo de *realm*:** al cambiar `AuthName` a `"Otro Realm"`, el cliente falla con `401 Unauthorized` incluso con la contraseña correcta.
  - **Motivo:** en HTTP Digest el hash almacenado se calcula sobre la cadena `usuario:realm:contraseña`; si el `AuthName` del servidor no coincide exactamente con el *realm* de `.htdigest`, el servidor calcula un hash distinto y rechaza la autenticación.

| Digest correcto (`Zona Digest`) | Fallo de *realm* (`Otro Realm`) |
| :---: | :---: |
| ![Digest OK](../img/evidencias/t3_digest_ok.png) | ![Digest Error Realm](../img/evidencias/t3_digest_error_realm.png) |

### 1.3 `/lan/` — Control de acceso solo por IP (sin contraseña)
Configurado con `Require ip 127.0.0.1 172.31.0.0/16 192.168.10.0/24`. Las peticiones desde la subred autorizada acceden directamente (`200 OK`) sin pedir credenciales.

![Prueba LAN /lan](../img/evidencias/t3_lan_ip.png)

### 1.4 `/mixto/` (`<RequireAll>` vs `<RequireAny>`) y `/grupo/` (`AuthGroupFile`)
- **`/mixto/`:** Con `<RequireAll>` exige **IP interna Y usuario válido** a la vez (desde `172.31.40.241` sin usuario devuelve `401`; con `ana` devuelve `200`). Con `<RequireAny>` bastaría cumplir una sola condición (IP **O** usuario).
- **`/grupo/`:** Con `AuthGroupFile /etc/apache2/.htgroups` (`profes: ana`) y `Require group profes`: `luis` (que sí existe en `.htpasswd` pero no pertenece al grupo `profes`) recibe `401`, mientras `ana` entra con `200`.

![Prueba /grupo, /mixto y base64 -d](../img/evidencias/t3_grupo_mixto_base64.png)

---

## 2. Protección mediante `.htaccess` y coste de rendimiento

Para proteger `/var/www/web1/proyectos/` mediante un fichero `.htaccess` dentro del propio directorio, es imprescindible que el `<Directory>` padre tenga **`AllowOverride AuthConfig`** (o `All`).
- Con **`AllowOverride None`** (valor recomendado por defecto), Apache **ignora** el fichero `.htaccess` y deja el directorio accesible.
- **Coste de rendimiento:** Habilitar `AllowOverride` obliga a Apache a comprobar la existencia y leer ficheros `.htaccess` en **todos los niveles de carpetas** (`/` ➔ `/var/` ➔ `/var/www/` ➔ ...) en **cada petición HTTP**, añadiendo llamadas al sistema de archivos (`stat`/`open`) y latencia innecesaria frente a definir las reglas directamente en el `VirtualHost` en memoria.

---

## 3. Nginx: `intranet.asir.lan/admin/` (`satisfy any` vs `satisfy all`)

Implementado en [`configs/nginx/intranet.conf`](../configs/nginx/intranet.conf) combinando `allow 127.0.0.1; deny all;` con `auth_basic`:

| Modo | Origen | Sin credenciales | Con credenciales (`ana`) |
| :--- | :--- | :---: | :---: |
| **`satisfy any`** *(IP o usuario)* | IP permitida (`127.0.0.1`) | **`200 OK`** | **`200 OK`** |
| **`satisfy any`** *(IP o usuario)* | IP externa (`pc215`) | **`401 Unauthorized`** | **`200 OK`** |
| **`satisfy all`** *(IP y usuario)* | IP permitida (`127.0.0.1`) | **`401 Unauthorized`** | **`200 OK`** |
| **`satisfy all`** *(IP y usuario)* | IP externa (`pc215`) | **`403 Forbidden`** | **`403 Forbidden`** |

![Pruebas satisfy any vs satisfy all](../img/captura_t3_satisfy_any_all.png)

---

## 4. Captura Wireshark sobre HTTP Basic y decodificación Base64

Al capturar con `tcpdump` una autenticación Basic sobre HTTP sin cifrar (`http://172.31.23.225/privado/`) y abrirla en Wireshark, en el paquete `GET /privado/ HTTP/1.1` aparece en texto plano la cabecera:
```text
Authorization: Basic YW5hOmFzaXIxMjM0
```
Decodificando el token en la terminal:
```bash
echo "YW5hOmFzaXIxMjM0" | base64 -d
# Salida: ana:asir1234
```
![Captura Wireshark Basic Auth](../img/evidencias/t3_wireshark_basic_auth.jpg)

> **Conclusión de seguridad:** HTTP Basic **no cifra** las credenciales; únicamente las codifica en Base64 (formato reversible al instante por cualquier atacante que esnife la red). Por ello es obligatorio usarlo exclusivamente sobre **HTTPS (TLS)**, como se verifica en T4.

---

## 5. Verificación de códigos HTTP (`401` y `403`)

- **Sin credenciales:** `HTTP/1.1 401 Unauthorized` + `WWW-Authenticate: Basic realm="Zona Privada"`.
- **Credenciales incorrectas:** `HTTP/1.1 401 Unauthorized`.
- **IP denegada (`/restringido/` con `Require ip 127.0.0.1`):** `HTTP/1.1 403 Forbidden`.

![Verificación códigos 401 y 403](../img/evidencias/t3_codigos_401_403.png)

---

[⬅️ T2 Apache y Nginx](./02-T2-apache-nginx-vhosts.md) · [Índice Principal](../README.md) · [Siguiente: T4 CA Propia y HTTPS ➡️](./04-T4-ca-propia-https.md)
