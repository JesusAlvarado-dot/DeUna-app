# Despliegue en un VPS

DEUNA corre en un solo servidor con Docker: PostgreSQL, la API, la web (Caddy, con HTTPS
automático) y un respaldo diario de la base. Todo está en `deploy/`.

```
Internet ──443──▶ Caddy (web + certificado) ──/api──▶ API (Spring Boot) ──▶ PostgreSQL
                                                                         ▲
                                                       respaldo diario ──┘
```

## 1. Lo que necesitás tener antes

| Qué | Dónde | Costo aproximado |
|---|---|---|
| VPS Ubuntu 24.04, 2 vCPU / 4 GB (o 2 GB si las imágenes se construyen en GitHub) | Hetzner CX22, DigitalOcean Basic | US$5–24/mes |
| Dominio (p. ej. `deuna.cr` o `.com`) | NIC Costa Rica (`.cr`) u otro registrador | US$15–60/año |
| Cuenta de Brevo con remitente verificado | brevo.com | Gratis hasta 300 correos/día |
| Cuenta de Cloudinary | cloudinary.com | Gratis (25 créditos/mes) |

## 2. DNS

En tu registrador, creá dos registros apuntando a la IP pública del VPS:

```
A    deuna.cr        →  203.0.113.10
A    www.deuna.cr    →  203.0.113.10
```

Para que los correos no caigan en spam, agregá en el DNS los registros SPF, DKIM y DMARC que
Brevo te muestra al verificar el dominio (*Senders, Domains & Dedicated IPs > Domains*).

## 3. Preparar el servidor (una vez)

```bash
ssh root@IP_DEL_VPS
apt update && apt upgrade -y
adduser deuna && usermod -aG sudo deuna
# Docker oficial
curl -fsSL https://get.docker.com | sh
usermod -aG docker deuna
# Cortafuegos: solo SSH y web
ufw allow OpenSSH && ufw allow 80 && ufw allow 443 && ufw enable
```

Recomendado: entrar solo con llave SSH (`PasswordAuthentication no` en `/etc/ssh/sshd_config`).

Si administrás desde una IP fija, ponela en `DEUNA_TRUSTED_IPS` (`deploy/.env`) para que la defensa
activa nunca te bloquee por error. Qué hace la defensa y qué hacer si te bloquea:
[seguridad.md](seguridad.md).

## 4. Instalar DEUNA

```bash
su - deuna
git clone https://github.com/JesusAlvarado-dot/DeUna-app.git deuna && cd deuna/deploy
cp .env.example .env
nano .env        # completar cada valor (las instrucciones están en el archivo)
```

Generar secretos:

```bash
openssl rand -base64 32   # DEUNA_DB_PASSWORD
openssl rand -base64 48   # DEUNA_JWT_SECRET
```

Arrancar:

```bash
./deploy.sh              # construye en el servidor (necesita ≥ 4 GB de RAM la primera vez)
# o, si las imágenes se construyen en GitHub Actions (ver 6):
./deploy.sh --pull
```

En 1–2 minutos `https://tu-dominio/actuator/health` responde `{"status":"UP"}` y Caddy ya
obtuvo el certificado.

## 5. Primer administrador

Con `DEUNA_BOOTSTRAP_ADMIN_EMAIL` definido, al arrancar se crea esa cuenta y le llega un correo
para crear su contraseña. Desde **/admin**:

1. **Barberías → Registrar barbería**: el dueño recibe un enlace para crear su clave y cargar
   servicios, barberos, horario y fotos. La barbería queda *pendiente*.
2. Cuando esté lista: **Aprobar y publicar**.
3. **Promoción**: fijar fechas, marcar las 5 fundadoras y activarla.

## 6. Imágenes desde GitHub (recomendado con VPS de 2 GB)

Compilar Flutter web consume mucha memoria. Con el repositorio en GitHub, el flujo
`.github/workflows/images.yml` construye y publica las imágenes en cada push a `main`.
En `deploy/.env`:

```
DEUNA_IMAGE_PREFIX=ghcr.io/jesusalvarado-dot/deuna
```

Si el repositorio es privado: `docker login ghcr.io` en el VPS con un token de GitHub con
permiso `read:packages`. Luego `./deploy.sh --pull`.

## 7. Operación diaria

| Tarea | Comando (en `deploy/`) |
|---|---|
| Ver estado | `docker compose ps` |
| Logs de la API | `docker compose logs -f api` |
| Actualizar a la última versión | `./deploy.sh` (o `--pull`) |
| Listar respaldos | `docker compose exec backup ls -lh /backups` |
| Copiar respaldos a tu compu | `docker compose cp backup:/backups ./respaldos` y luego `scp` |
| Restaurar un respaldo | `./restore.sh deuna-AAAAMMDD-HHMM.sql.gz` |

**Respaldos fuera del servidor:** los del volumen se pierden si se pierde el VPS. Activá los
*snapshots* semanales del proveedor (≈ 20 % del costo) o copiá `/backups` a otro lugar.

**Monitoreo:** configurá un chequeo gratuito (UptimeRobot, Better Stack) a
`https://tu-dominio/actuator/health` para enterarte si se cae.

## 8. Apps de Android e iOS

La web queda publicada con el despliegue. Para las tiendas, ver `docs/lanzamiento.md`
(secciones Google Play y App Store). Las apps móviles se compilan apuntando al dominio:

```powershell
flutter build appbundle --release --dart-define=DEUNA_API_URL=https://deuna.cr
```
