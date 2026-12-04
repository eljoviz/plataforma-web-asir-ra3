# 00 · Guía Completa para Principiantes (Instalación y Uso desde Cero)

[⬅️ Volver al Índice Principal](../README.md) · [Siguiente: T1 Anatomía de HTTP ➡️](./01-T1-anatomia-http.md)

---

Esta guía está pensada para **cualquier persona que no tenga conocimientos avanzados de informática** y quiera entender qué hace todo el sistema, cómo montar las máquinas virtuales desde cero y cómo dejarlo funcionando con **un solo comando**.

---

## 1. ¿Qué hace cada pieza? (Explicado sin tecnicismos)

Imagina que montamos un **restaurante / tienda online profesional**:

1. **Apache (`apache2`):** Es la **cocina y almacén**. Ahí están guardadas las páginas web reales (`web1`, `web2`, `panel interno`) y las zonas privadas que piden usuario y contraseña. Por seguridad, no dejamos que nadie de la calle entre directo en la cocina.
2. **Nginx (`nginx`):** Es el **recepcionista en la puerta principal**.
   - Se encarga del **candado verde HTTPS** (cifrado TLS 1.3 para que nadie espíe tus contraseñas).
   - Si alguien intenta entrar sin candado (`http://`), lo redirige automáticamente a `https://`.
   - **Balancea** (reparte por turnos) a los clientes entre varios servidores para que ninguno se ahogue.
   - Si un robot malicioso intenta probar 100 direcciones inventadas por segundo (`/.env`, `/wp-login.php`), le corta el paso al instante con un error **`429`**.
3. **Varnish Cache (`varnish`):** Es la **barra rápida de pedidos listos**. Guarda una copia exacta de la página en la **memoria RAM** (que es miles de veces más rápida que el disco duro) para responder en menos de 1 milisegundo (`0,001 s`). Aunque Apache falle un momento, Varnish sigue atendiendo clientes durante 1 hora (*Grace Mode*).
4. **OpenSSL (`ASIR Root CA`):** Es nuestra **fábrica propia de DNIs / Certificados**. En redes privadas de empresa o clase (`*.asir.lan`), empresas públicas como Let's Encrypt no pueden emitir certificados porque esos nombres no existen en Internet. Creando nuestra propia CA raíz e instalándola en el PC cliente, el navegador confía al 100% sin sacar pantallas rojas de peligro.
5. **GoAccess:** Es el **panel de control visual** con gráficos de cuánta gente entra, desde qué IPs y qué páginas fallan (protegido con usuario y contraseña).
6. **nftables:** Es el **portero de seguridad** (cortafuegos) que cierra todas las puertas (puertos) salvo las estrictamente necesarias (`22` para administración SSH, `80` y `443` para la web).
7. **check_web.sh + Cron:** Es el **vigilante automático**. Cada 5 minutos comprueba que todas las webs responden bien y apunta los tiempos en `/var/log/check_web.log`.

---

## 2. Prerrequisitos antes de empezar (Máquina Virtual o AWS)

Puedes instalar todo en **un único ordenador/VM limpia** (todo-en-uno) o en **dos máquinas** (Frontend + Backend):

### Opción recomendada para pruebas rápidas: 1 VM limpia (VirtualBox / Proxmox / AWS)
- **Sistema Operativo:** Debian 13 (Trixie), Debian 12 (Bookworm) o Ubuntu 22.04 / 24.04 LTS.
- **Recursos mínimos:**
  - CPU: 1 núcleo (vCPU)
  - Memoria RAM: 1 GB (recomendado 2 GB si usas escritorio)
  - Disco duro: 8 GB libres
- **Red y Puertos:**
  - Conexión a Internet para descargar los paquetes (`apt`).
  - Si estás en **AWS EC2**, abre en el **Security Group** (reglas de entrada) los puertos TCP:
    - `22` (SSH)
    - `80` (HTTP)
    - `443` (HTTPS)
  - En **VirtualBox/Proxmox**, usa red en **Modo Puente (Bridged)** o **NAT con redirección de puertos**.

---

## 3. Instalación en 1 Clic (Copiar y pegar)

Abre la terminal de tu Linux y pega estas líneas una a una (te pedirá tu contraseña de administrador al poner `sudo`):

```bash
# 1. Descargar todo el proyecto de GitHub
git clone https://github.com/eljoviz/plataforma-web-asir-ra3.git

# 2. Entrar dentro de la carpeta descargada
cd plataforma-web-asir-ra3

# 3. Ejecutar el instalador automático (tarda ~1 minuto)
sudo ./instalar_todo.sh
```

El instalador irá mostrando `[PASO 1/8]` hasta `[PASO 8/8]` en verde y lo dejará todo configurado sin que tengas que editar ningún archivo a mano.

---

## 4. Comprobar que todo funciona

Nada más terminar, ejecuta el comprobador automático:

```bash
sudo ./verificar_todo.sh
```

Verás una lista con **`[OK]`** en verde para las 16 pruebas:
- Servicios activos (`nginx`, `apache2`, `varnish`).
- Sintaxis válida sin errores (`nginx -t`, `apache2ctl -t`).
- HTTPS funcionando con tu propia CA (sin avisos ni `-k`).
- Redirecciones `301`, bloqueo de `TLS 1.1` inseguro y aceptación de `TLS 1.3`.
- Balanceador, estadísticas y GoAccess protegido (`401` sin contraseña / `200` con `ana:asir1234`).

---

## 5. Cómo ver las webs en tu navegador con Candado Verde (Chrome / Firefox)

Una vez instalado, abre el navegador en esa máquina:
- **Balanceador HTTPS:** `https://www.asir.lan/`
- **Estadísticas GoAccess:** `http://intranet.asir.lan/stats/` *(usuario: **`ana`**, contraseña: **`asir1234`**)*
- **Documentación Alias:** `http://intranet.asir.lan/docs/`

### Si abres los sitios en **Firefox**:
Chrome lee automáticamente el almacén de certificados de Linux (donde ya instalamos tu CA), pero **Firefox tiene su propio almacén privado**. Si Firefox te muestra *"Cuidado. Parece que algo no está bien"*:
1. Escribe en la barra de Firefox: `about:preferences#privacy`
2. Baja hasta **Certificados** ➔ pulsa **Ver certificados...**
3. Ve a la pestaña **Autoridades** ➔ pulsa **Importar...**
4. Selecciona `/root/ca-asir/asir-ca.crt` (o copia primero `sudo cp /root/ca-asir/asir-ca.crt ~/asir-ca.crt` para verlo fácil en tu carpeta personal).
5. Marca ☑ **Confiar en esta CA para identificar sitios web** y pulsa **Aceptar**.
6. Recarga con **F5** y ¡candado seguro listo!

---

[⬅️ Volver al Índice Principal](../README.md) · [Siguiente: T1 Anatomía de HTTP ➡️](./01-T1-anatomia-http.md)
