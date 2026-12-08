# Medidas de hardening de hachiOS (según la auditoría inicial)

Auditoría inicial (07/12/2026): PASS 3 | WARN 2 | FAIL 3. Evidencia: `evidencias/auditoria-inicial/`.

| Control | Estado inicial | Medida | Archivo del repo |
|---|---|---|---|
| CAT-SRV-01 | FAIL | Enmascarar las unidades sin justificación | (comandos `systemctl mask`) |
| CAT-RED-01 | FAIL | Apagar LLMNR y mDNS en systemd-resolved | `config/hardening/resolved-hachios.conf` |
| CAT-SSH-02 | FAIL | Solo clave pública en SSH | (líneas en `/etc/ssh/sshd_config`) |
| PROP-MON-01 | WARN | Unidad `monitor.service` con aislamiento | `config/hardening/monitor.service` |
| PROP-MON-02 | WARN | Directorio `/var/lib/monitor` en modo 755 | incluido en `monitor.service` (`StateDirectoryMode=0755`) |

Orden recomendado: snapshot de la VM → CAT-SRV-01 → CAT-RED-01 → PROP-MON-01/02 → CAT-SSH-02 (al final, porque puede dejarnos sin acceso si falla).

## CAT-SRV-01: servicios sin justificación

- **Riesgo:** cada unidad activa o activable es superficie de ataque y gasta recursos sin aportar a un monitor.
- **Medida:** se enmascaran (`mask` las deja imposibles de arrancar, aunque otra unidad las pida):
  `machines.target`, `remote-fs.target`, `systemd-confext.service`, `systemd-sysext.service`, `systemd-sysext.socket`, `systemd-factory-reset.socket`, `systemd-userdb-load-credentials.service`.

```
systemctl disable --now systemd-sysext.socket systemd-factory-reset.socket 2>/dev/null
systemctl mask --now systemd-sysext.service systemd-sysext.socket systemd-confext.service \
  systemd-factory-reset.socket systemd-userdb-load-credentials.service
systemctl mask machines.target remote-fs.target
```

- **Verificación:** `systemctl is-enabled systemd-sysext.service` → `masked`; la auditoría pasa CAT-SRV-01 a PASS.
- **Reversión:** `systemctl unmask <unidad>` y luego `systemctl enable <unidad>`.
- **Riesgo de la medida:** bajo. El sistema no usa extensiones de sistema, contenedores ni montajes de red.

## CAT-RED-01: puertos 5353/udp y 5355/tcp+udp abiertos

- **Riesgo:** LLMNR y mDNS, que usa `systemd-resolved`, escuchan en todas las interfaces y permiten reconocimiento y suplantación de nombres en la red local. Se comprobó desde otro equipo que 5355/tcp era alcanzable.
- **Medida:** apagar ambos protocolos (el DNS normal sigue funcionando).

```
mkdir -p /etc/systemd/resolved.conf.d
install -m 644 resolved-hachios.conf /etc/systemd/resolved.conf.d/hachios.conf
systemctl restart systemd-resolved
```

- **Verificación:** `ss -tulnpH | grep -E ':(5353|5355)'` no muestra nada; la auditoría pasa CAT-RED-01 a PASS (quedan 22/tcp, 53 en 127.0.0.53/54 y DHCP).
- **Reversión:** borrar `/etc/systemd/resolved.conf.d/hachios.conf` y reiniciar `systemd-resolved`.

## CAT-SSH-02: contraseñas habilitadas en SSH

- **Riesgo:** con `PasswordAuthentication yes` y `KbdInteractiveAuthentication yes`, el único servicio expuesto acepta fuerza bruta y contraseñas filtradas.
- **Medida:** solo clave pública. **Antes** hay que probar que la clave funciona.

Paso 1, en Windows (PowerShell), crear la clave y copiarla (una vez por persona; Mauricio hace lo mismo con la suya):
```
ssh-keygen -t ed25519
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh admin@IP_DE_LA_VM "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
Paso 2: probar `ssh -i $env:USERPROFILE\.ssh\id_ed25519 -o PasswordAuthentication=no admin@IP_DE_LA_VM`. Si entra sin pedir contraseña, seguir. Si no, parar.

Paso 3, en la VM como root, **sin cerrar la sesión actual**:
```
cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.bak-antes-hardening
sed -i -E 's/^\s*(PasswordAuthentication|KbdInteractiveAuthentication|PubkeyAuthentication|PermitEmptyPasswords|HostbasedAuthentication)\b/#&/' /etc/ssh/sshd_config
cat >> /etc/ssh/sshd_config <<'CFG'

# hachiOS hardening (CAT-SSH-02)
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
HostbasedAuthentication no
CFG
sshd -t && systemctl restart sshd
```
Paso 4: abrir una **segunda** sesión nueva para confirmar que entra con clave. Solo entonces cerrar la primera.

- **Verificación:** `sshd -T | grep -Ei '^(passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication)'`; la auditoría pasa CAT-SSH-02 a PASS.
- **Reversión:** `cp /etc/ssh/sshd_config.bak-antes-hardening /etc/ssh/sshd_config && systemctl restart sshd` (desde la consola de VirtualBox si ya no hay acceso por SSH).
- **Por qué se comentan las líneas viejas:** sshd usa el primer valor que lee; si quedara una línea anterior con `yes`, ganaría.

## PROP-MON-01: monitor.service sin aislamiento

- **Riesgo:** corre sin privilegios (bien), pero si alguien explotara el script tendría acceso a todo el sistema de archivos, red y kernel.
- **Medida:** unidad nueva con `NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`, sin capabilities, solo sockets AF_UNIX (journald), etc. Solo puede escribir en `/var/lib/monitor`.

```
cp /etc/systemd/system/monitor.service /root/monitor.service.bak
install -m 644 monitor.service /etc/systemd/system/monitor.service
systemctl daemon-reload && systemctl restart monitor
systemctl is-active monitor && journalctl -u monitor -n 5 --no-pager
```

- **Verificación:** `systemd-analyze security monitor.service` baja el puntaje de exposición; la auditoría pasa PROP-MON-01 a PASS.
- **Reversión:** volver a copiar `/root/monitor.service.bak` y `daemon-reload`.
- **Nota:** el monitor consulta servicios con `systemctl`, que usa el socket AF_UNIX de systemd; por eso AF_UNIX está permitido. Si el estado de `sshd` pasara a `unknown`, revisar esta línea.

## PROP-MON-02: usuario lector no puede leer el historial

- **Riesgo:** el directorio `/var/lib/monitor` está en 750, así que quien consulta el historial (usuario `admin`) no puede entrar aunque el archivo sea 644.
- **Medida:** directorio en 755 (solo `monitor` escribe). Con la unidad nueva queda persistente por `StateDirectoryMode=0755`. Para aplicarlo ya mismo: `chmod 755 /var/lib/monitor`.
- **Verificación:** `sudo -u admin test -r /var/lib/monitor/estado.jsonl && echo LEE`; la auditoría pasa PROP-MON-02 a PASS.
- **Reversión:** `chmod 750 /var/lib/monitor`.

## Verificación final

Correr de nuevo `python3 /usr/local/lib/hachios/hachios_audit.py` y guardar la salida en `evidencias/auditoria-final/`. Resultado esperado: 8 PASS.
