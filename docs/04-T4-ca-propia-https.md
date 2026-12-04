# T4 · CA Propia, Certificados Digitales y HTTPS Endurecido (Criterios f, g)

[⬅️ T3 Autenticación y Acceso](./03-T3-autenticacion-acceso.md) · [Índice Principal](../README.md) · [Siguiente: T5 Proxy Inverso y Balanceo ➡️](./05-T5-proxy-balanceo-rendimiento.md)

---

## Parte A — Autoridad de Certificación Propia y SAN (Criterio f)

### ¿Por qué usar una CA propia y no Let's Encrypt en redes privadas?
- **Autofirmado sin CA:** provoca alertas rojas (`ERR_CERT_AUTHORITY_INVALID`) en todos los navegadores porque el servidor se avala a sí mismo.
- **Let's Encrypt (ACME público):** requiere validar el dominio desde Internet (puertos `80`/`443` públicos o DNS público); como `*.asir.lan` es un dominio privado de laboratorio/intranet, Let's Encrypt no puede validarlo.
- **Solución profesional (CA propia):** creamos una entidad raíz interna (**`ASIR Root CA`**) e instalamos su certificado público en los equipos clientes; a partir de ahí todos los certificados emitidos por ella obtienen el candado verde de confianza.

### 1. Creación de `ASIR Root CA` (RSA 4096 bits, 10 años, clave protegida)
```bash
mkdir -p ~/ca && cd ~/ca
openssl genrsa -out asir-ca.key 4096
chmod 600 asir-ca.key
openssl req -x509 -new -key asir-ca.key -sha256 -days 3650 \
  -subj "/C=ES/O=IES Rodrigo Caro/CN=ASIR Root CA" -out asir-ca.crt
```

![CA Raíz ASIR Root CA](../img/evidencias/t4_ca_raiz.png)

### 2 y 3. Generación de CSR, firma con SAN + `serverAuth` (397 días) y `openssl verify`
La clave privada del servidor (`.key`, `2048` bits) nunca viaja a la CA; únicamente se envía el `.csr` (solicitud con clave pública) y se firma adjuntando las extensiones **SAN (*Subject Alternative Name*)** obligatorias para los navegadores modernos:
```ini
basicConstraints = CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:web2.asir.lan, DNS:www.web2.asir.lan
```
Se emitieron y verificaron los 4 certificados (`web1`, `web2`, `intranet` y `www`) obteniendo `OK` en `openssl verify -CAfile asir-ca.crt`.

![Verificación certificados SAN](../img/evidencias/t4_certificados_verify.png)

### 4. Confianza en cliente (Debian / Chrome y Firefox)
- **Sistema Linux / Chrome:** `sudo cp ~/ca/asir-ca.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates`.
- **Firefox:** utiliza su almacén NSS propio, por lo que se importa `asir-ca.crt` en *Ajustes ➔ Privacidad y Seguridad ➔ Certificados ➔ Autoridades*.

---

## Parte B — SNI y Endurecimiento TLS (Criterio g)

### 6. Demostración de SNI (misma IP y puerto `443`, múltiples certificados)
- **En Apache (`172.31.23.225:443`):** `web1.asir.lan` y `web2.asir.lan` comparten IP:443. Con `openssl s_client -connect 172.31.23.225:443 -servername web2.asir.lan` Apache selecciona el certificado `CN=web2.asir.lan`.
- **En Nginx (`98.91.252.85:443`):** `intranet.asir.lan` (firmado por `ASIR Root CA`) y `eljoviz.servepics.com` (firmado por `Let's Encrypt`) comparten el mismo puerto 443 y responden cada uno con su certificado exacto según el SNI enviado.

### 7. Política de endurecimiento (CCN-CERT BP/07 y Mozilla Intermediate)

| Medida Aplicada | Directiva Apache / Nginx | Justificación según CCN-CERT BP/07 / Mozilla |
| :--- | :--- | :--- |
| **Solo TLS 1.2 y 1.3** | `SSLProtocol -all +TLSv1.2 +TLSv1.3` / `ssl_protocols TLSv1.2 TLSv1.3;` | SSLv3, TLS 1.0 y TLS 1.1 son vulnerables (POODLE, BEAST) y obsoletos (RFC 8996). TLS 1.2/1.3 imponen cifrado AEAD y PFS. |
| **Sin Tickets de Sesión** | `SSLSessionTickets off` / `ssl_session_tickets off;` | Evita que el robo de una clave de ticket comprometa el secreto perfecto hacia adelante (*Forward Secrecy*) de sesiones pasadas. |
| **Redirección 301 obligatoria** | `Redirect permanent / https://...` / `return 301 https://$host$request_uri;` | Impide que el usuario navegue en texto plano si olvida escribir `https://`. |
| **HSTS (2 años)** | `Header always set Strict-Transport-Security "max-age=63072000"` | Ordena al navegador forzar HTTPS internamente, neutralizando ataques activos de *SSL Stripping*. |
| **Cabeceras OWASP** | `X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy` | Mitiga ataques de *MIME-sniffing*, *Clickjacking* en iframes y fuga de URLs en *Referer*. |

### 8. Pruebas de verificación TLS (`-tls1_1` rechazado, `-tls1_3` aceptado, `301` y HSTS)
- `openssl s_client -tls1_1`: falla inmediatamente (`error:0A0000BF:SSL routines:tls_setup_handshake:no protocols available`).
- `openssl s_client -tls1_3`: conecta con `Cipher is TLS_AES_256_GCM_SHA384` y `Verify return code: 0 (ok)`.
- `curl -I http://eljoviz.servepics.com/` ➔ `301 Moved Permanently`.
- `curl -I https://eljoviz.servepics.com/` ➔ incluye `strict-transport-security: max-age=31536000; includeSubDomains; preload`.

### 9. Repetición de la captura de T3 sobre HTTPS (Wireshark)
Se repitió la petición autenticada `curl -u ana:asir1234` capturando el puerto `443` (`https_auth.pcap`):

![Captura Wireshark sobre HTTPS mostrando SNI y datos cifrados](../img/evidencias/t4_wireshark_https_sni.jpg)

- **¿Se ve la cabecera `Authorization`?** **No.** Toda la petición HTTP (incluido el usuario y la contraseña en Base64) viaja cifrada dentro de paquetes **`TLSv1.3 Application Data`** (paquetes `9`–`14`).
- **¿Qué sigue viéndose en claro?** En el paquete **`4` (`Client Hello`)** sigue visible en claro el nombre del dominio (**`SNI=web1.asir.lan`**), ya que el cliente debe indicarlo al servidor para elegir el certificado antes de iniciar el túnel cifrado.

---

[⬅️ T3 Autenticación y Acceso](./03-T3-autenticacion-acceso.md) · [Índice Principal](../README.md) · [Siguiente: T5 Proxy Inverso y Balanceo ➡️](./05-T5-proxy-balanceo-rendimiento.md)
