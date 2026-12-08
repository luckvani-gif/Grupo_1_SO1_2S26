# Medidas de hardening de hachiOS

Cubre **los 20 controles del catálogo** (relevamiento en `evidencias/parte2/Controles-Auditoria-Hardening/Controles-del-catalogo.md`) y los 2 controles propios (`PROP-MON-01` y `PROP-MON-02`). La herramienta de auditoría automatiza 8 de ellos; el hardening se aplica a todos los que dieron FAIL o WARN. La auditoría **no modifica nada**: estas medidas se aplican aparte, a mano.

Auditoría inicial de los 8 controles (07/12/2026): PASS 3 | WARN 2 | FAIL 3 (`evidencias/auditoria-inicial/`).

## Resumen

| Control | Estado inicial | Medida | Archivo en el repo |
|---|---|---|---|
| CAT-IDN-01 | PASS (el FAIL del catálogo fue una prueba con un usuario `intruso`) | Borrar la cuenta de prueba | (comando) |
| CAT-IDN-02 | FAIL en la prueba (usuario `prueba` sin contraseña) | Borrar la cuenta de prueba + `PermitEmptyPasswords no` | (comando) |
| CAT-IDN-03 | PASS | Sin cambios | |
| CAT-IDN-04 | FAIL | `su` solo para el grupo `wheel` | (comandos) |
| CAT-SSH-01 | PASS | Sin cambios | |
| CAT-SSH-02 | FAIL | Solo clave pública | líneas en `sshd_config` |
| CAT-SSH-03 | FAIL | `AllowUsers` y límites | líneas en `sshd_config` |
| CAT-PER-01 | PASS | Sin cambios | |
| CAT-PER-02 | PASS | Sin cambios | |
| CAT-PER-03 | FAIL | Sacar SUID/SGID innecesarios | (comandos) |
| CAT-RED-01 | FAIL | Apagar LLMNR y mDNS | `resolved-hachios.conf` |
| CAT-RED-02 | FAIL | Parámetros sysctl persistentes | `90-hachios-red.conf` |
| CAT-RED-03 | FAIL | Firewall nftables | `nftables.conf`, `nftables.service` |
| CAT-ARR-01 | FAIL | Contraseña de GRUB | (líneas en `grub.cfg`) |
| CAT-KRN-01 | FAIL | Parámetros sysctl persistentes | `91-hachios-kernel.conf` |
| CAT-SRV-01 | FAIL | Enmascarar unidades sin justificación | (comandos) |
| CAT-LOG-01 | PASS | Hacer explícito `Storage=persistent` | `journald-hachios.conf` |
| CAT-LOG-02 | PASS | Sin cambios | |
| CAT-LOG-03 | FAIL | auditd con reglas | `hachios-audit.rules` |
| CAT-ACT-01 | FAIL | Actualizar el kernel | (procedimiento) |
| PROP-MON-01 | WARN | `monitor.service` con aislamiento | `monitor.service` |
| PROP-MON-02 | WARN | `/var/lib/monitor` en modo 755 | `monitor.service` |

## Antes de empezar

1. En VirtualBox, sacar un snapshot llamado `01-antes-hardening`. Es también el que se usa para el desafío en vivo.
2. Subir la versión nueva de `hachios_audit.py` (agrega la versión de la herramienta) y correr la auditoría inicial otra vez, antes de cambiar nada. Guardar esa salida como la inicial con versión.
3. Copiar a la VM, en `/home/admin/`, todos los archivos de `config/hardening/`.
4. Todos los comandos se corren como root.

Orden recomendado: servicios → red → monitor → sysctl → permisos e identidad → registros → SSH → firewall → auditd → kernel → GRUB. Las dos últimas tocan el arranque, por eso van al final. Después de cada bloque, probar y recién ahí seguir.

---

## 1. CAT-SRV-01: servicios sin justificación

- **Riesgo:** cada unidad activa o activable es superficie de ataque y gasta recursos sin aportar a un monitor.
- **Medida:** enmascarar las unidades sin justificación. `mask` las vuelve imposibles de arrancar aunque otra unidad las pida.

```
systemctl disable --now systemd-sysext.socket systemd-factory-reset.socket 2>/dev/null
systemctl mask --now systemd-sysext.service systemd-sysext.socket systemd-confext.service \
  systemd-factory-reset.socket systemd-userdb-load-credentials.service
systemctl mask machines.target remote-fs.target
```

- **Verificación:** `systemctl is-enabled systemd-sysext.service` muestra `masked`.
- **Reversión:** `systemctl unmask <unidad>` y luego `systemctl enable <unidad>`.
- **Adaptación desde Rocky:** en Rocky se deshabilitan servicios con `systemctl disable`. Acá, como systemd 261 trae muchas unidades nuevas habilitadas por defecto, se usa `mask`.

## 2. CAT-RED-01: puertos 5353 y 5355 abiertos

- **Riesgo:** LLMNR y mDNS (`systemd-resolved`) escuchan en todas las interfaces y permiten reconocimiento y suplantación de nombres en la red local.
- **Medida:** apagar ambos. El DNS normal sigue funcionando.

```
mkdir -p /etc/systemd/resolved.conf.d
install -m 644 /home/admin/resolved-hachios.conf /etc/systemd/resolved.conf.d/hachios.conf
systemctl restart systemd-resolved
ss -tulnpH | grep -E ':(5353|5355)' || echo "PUERTOS CERRADOS"
```

- **Reversión:** borrar `/etc/systemd/resolved.conf.d/hachios.conf` y reiniciar `systemd-resolved`.

## 3. PROP-MON-01 y PROP-MON-02: monitor.service

- **Riesgo (01):** corre sin privilegios, pero un proceso comprometido vería todo el sistema de archivos, la red y el kernel.
- **Riesgo (02):** `/var/lib/monitor` está en 750, así que quien consulta el historial (`admin`) no puede leerlo aunque el archivo sea 644.
- **Medida:** unidad con `NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`, sin capabilities y con `StateDirectoryMode=0755`. Solo puede escribir en `/var/lib/monitor`.

```
cp /etc/systemd/system/monitor.service /root/monitor.service.bak
install -m 644 /home/admin/monitor.service /etc/systemd/system/monitor.service
chmod 755 /var/lib/monitor
systemctl daemon-reload && systemctl restart monitor
sleep 5; systemctl is-active monitor; journalctl -u monitor -n 5 --no-pager
```

- **Verificación:** `active` y líneas `cpu=... mem=... disco=...`. `systemd-analyze security monitor.service` muestra menos exposición.
- **Reversión:** volver a copiar `/root/monitor.service.bak`, `daemon-reload` y `restart monitor`. `chmod 750 /var/lib/monitor` si se quiere el modo anterior.
- **Nota:** el monitor consulta servicios con `systemctl`, que usa un socket AF_UNIX. Por eso la unidad permite AF_UNIX. Si el estado de `sshd` pasara a `unknown`, revisar esa línea.

## 4. CAT-RED-02 y CAT-KRN-01: parámetros de red y de kernel

- **Riesgo:** sin `accept_redirects=0` y `rp_filter=1` es más fácil desviar tráfico y falsificar direcciones. Con `kptr_restrict=0` y `dmesg_restrict=0` un usuario común lee direcciones del kernel. `suid_dumpable=2` (lo deja `systemd-coredump`) permite volcados de procesos SUID.
- **Medida:** dos archivos en `/etc/sysctl.d/`. Cargan después de los de systemd (`50-*`), así que sus valores ganan.

```
install -m 644 /home/admin/90-hachios-red.conf    /etc/sysctl.d/90-hachios-red.conf
install -m 644 /home/admin/91-hachios-kernel.conf /etc/sysctl.d/91-hachios-kernel.conf
sysctl --system | tail -5
sysctl net.ipv4.conf.all.accept_redirects net.ipv4.conf.all.rp_filter net.ipv4.conf.eth0.accept_redirects \
  kernel.kptr_restrict kernel.dmesg_restrict fs.suid_dumpable
```

- **Verificación:** accept_redirects 0, rp_filter 1, kptr_restrict 2, dmesg_restrict 1, suid_dumpable 0. Tras reiniciar la VM deben seguir igual (persistencia).
- **Reversión:** borrar los dos archivos y `sysctl --system` (o reiniciar).
- **Adaptación desde Rocky:** en Rocky se usa `/etc/sysctl.d/*.conf` igual. Acá además se fijan los valores en `eth0` porque la interfaz ya existe cuando carga `systemd-sysctl`.

## 5. CAT-PER-03: binarios SUID/SGID

- **Riesgo:** cada binario SUID es un posible camino de escalada si tiene una vulnerabilidad.
- **Lista justificada que se conserva:** `su`, `passwd`, `ping`, `ping6` y `dbus-daemon-launch-helper`. El resto se usa para tareas que en este sistema hace root (montar, cambiar datos de usuario, contenedores, hostbased SSH).

```
for f in chage chfn chsh gpasswd mount umount newgidmap newgrp newuidmap traceroute; do chmod u-s /usr/bin/$f; done
chmod u-s /usr/libexec/ssh-keysign
chmod g-s /usr/bin/wall
find / -xdev -type f \( -perm -4000 -o -perm -2000 \) -exec stat -c '%n %U:%G %a' {} + 2>/dev/null | sort
```

- **Verificación:** la salida solo lista los 5 binarios autorizados.
- **Reversión:** `chmod u+s` en cada uno (`chmod g+s /usr/bin/wall`).
- **Adaptación desde Rocky:** en Rocky los permisos se restauran con `rpm --setperms`. En LFS no hay gestor de paquetes: si se reinstala un paquete, hay que repetir esto.

## 6. CAT-IDN-01, CAT-IDN-02 y CAT-IDN-04: identidad

**Limpieza de cuentas de prueba (IDN-01 e IDN-02).** Las pruebas del relevamiento crearon `intruso` (UID 0) y `prueba` (contraseña vacía). Hay que borrarlas.
```
userdel -r intruso 2>/dev/null; userdel -r prueba 2>/dev/null
awk -F: '$3==0 {print $1}' /etc/passwd      # solo debe aparecer root
awk -F: '$2=="" {print $1}' /etc/shadow     # no debe aparecer nadie
```
Contraseñas vacías por SSH quedan rechazadas con `PermitEmptyPasswords no` (sección 8).

**`su` solo para el grupo `wheel` (IDN-04).**
- **Riesgo:** una cuenta local comprometida puede probar contraseñas de root con `su`.
- **Adaptación desde Rocky:** en Rocky se usa `pam_wheel` en `/etc/pam.d/su`. En nuestro LFS el Shadow del libro se compila sin PAM, así que se restringe por permisos del archivo (verificar con `ls /etc/pam.d`).
```
usermod -aG wheel admin
chgrp wheel /usr/bin/su
chmod 4750 /usr/bin/su
stat -c '%n %U:%G %a' /usr/bin/su     # root:wheel 4750
```
Importante: agregar `admin` a `wheel` **antes** de cambiar los permisos, y volver a entrar por SSH para que tome el grupo. Prueba de rechazo: crear un usuario temporal sin `wheel`, correr `su -` y ver `Permission denied`; después `userdel -r`.
- **Reversión:** `chgrp root /usr/bin/su && chmod 4755 /usr/bin/su`.

## 7. CAT-LOG-01: journal persistente

El journal ya persiste (PASS). Se deja explícito para que no dependa del valor por defecto:
```
mkdir -p /etc/systemd/journald.conf.d
install -m 644 /home/admin/journald-hachios.conf /etc/systemd/journald.conf.d/hachios.conf
systemctl restart systemd-journald
journalctl --list-boots --no-pager | tail -3
```
- **Reversión:** borrar el archivo y reiniciar `systemd-journald`.

## 8. CAT-SSH-02 y CAT-SSH-03: SSH

- **Riesgo:** con contraseñas habilitadas, el único servicio expuesto acepta fuerza bruta; sin `AllowUsers`, cualquier cuenta local puede abrir sesión remota.
- **Medida:** solo clave pública, solo usuarios autorizados y límites de autenticación y sesión. Se aplican juntas para reiniciar `sshd` una sola vez. **Antes se prueba la clave.**

Paso 1, en Windows (PowerShell), una vez por persona (Mauricio hace lo mismo con su clave):
```
ssh-keygen -t ed25519
type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh admin@IP_DE_LA_VM "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
Paso 2: `ssh -i $env:USERPROFILE\.ssh\id_ed25519 -o PasswordAuthentication=no admin@IP_DE_LA_VM`. Si entra sin pedir contraseña, seguir. Si no, parar.

Paso 3, en la VM, **sin cerrar la sesión actual**:
```
cp -a /etc/ssh/sshd_config /etc/ssh/sshd_config.bak-antes-hardening
sed -i -E 's/^\s*(PasswordAuthentication|KbdInteractiveAuthentication|PubkeyAuthentication|PermitEmptyPasswords|HostbasedAuthentication|AllowUsers|MaxAuthTries|LoginGraceTime|MaxSessions|MaxStartups|ClientAliveInterval|ClientAliveCountMax)\b/#&/' /etc/ssh/sshd_config
cat >> /etc/ssh/sshd_config <<'CFG'

# hachiOS hardening (CAT-SSH-02 y CAT-SSH-03)
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
HostbasedAuthentication no
AllowUsers admin
MaxAuthTries 3
LoginGraceTime 30
MaxSessions 4
MaxStartups 10:30:60
ClientAliveInterval 300
ClientAliveCountMax 2
CFG
sshd -t && systemctl restart sshd
```
Si Mauricio entra con otra cuenta, agregarla en `AllowUsers` (por ejemplo `AllowUsers admin mauricio`).

Paso 4: abrir una **segunda** sesión nueva y confirmar que entra con clave. Recién ahí cerrar la primera.

- **Prueba de rechazo (SSH-03):** intentar entrar como `monitor` o como un usuario no listado y ver en la VM `journalctl -u sshd | grep "not allowed"`. También probar `ssh -o PubkeyAuthentication=no admin@IP` y ver `Permission denied`.
- **Verificación:** `sshd -T | grep -Ei '^(passwordauthentication|kbdinteractiveauthentication|allowusers|maxauthtries|logingracetime)'`.
- **Reversión:** `cp /etc/ssh/sshd_config.bak-antes-hardening /etc/ssh/sshd_config && systemctl restart sshd` (desde la consola de VirtualBox si ya no hay acceso por SSH).
- **Por qué se comentan las líneas viejas:** `sshd` usa el primer valor que lee; si quedara una línea anterior con `yes`, ganaría.

## 9. CAT-RED-03: firewall de host

- **Riesgo:** sin firewall, cualquier puerto que quede abierto es alcanzable desde la red (se comprobó con el 5355/tcp desde otro equipo).
- **Estado de partida:** el kernel ya tiene `nf_tables` (`CONFIG_NF_TABLES`, `NF_TABLES_INET`, `NFT_CT`, `NFT_REJECT`, `NF_CONNTRACK`), pero no hay herramienta ni reglas.
- **Medida:** instalar `nftables` desde BLFS 13.1 y cargar una política que descarta la entrada salvo SSH, DHCP, ICMP básico y tráfico de conexiones ya establecidas.

Instalación: seguir en BLFS 13.1 las páginas **libmnl**, **libnftnl** y **nftables**, en ese orden, con las versiones que indica el libro (ya están `gmp` y `readline`). Anotar versiones y problemas en el diario.

Carga y persistencia:
```
install -m 600 /home/admin/nftables.conf /etc/nftables.conf
install -m 644 /home/admin/nftables.service /etc/systemd/system/nftables.service
nft -c -f /etc/nftables.conf && echo SINTAXIS_OK
systemctl daemon-reload && systemctl enable --now nftables
nft list ruleset | head -20
```
Dejar abierta la sesión SSH actual mientras se prueba: las conexiones establecidas siguen pasando.

Prueba desde otro equipo: en la VM levantar un puerto de prueba (`python3 -m http.server 8080 &`) y en Windows correr `Test-NetConnection IP_DE_LA_VM -Port 8080` (debe dar `False`) y `-Port 22` (debe dar `True`). Después `kill %1` en la VM. Reiniciar la VM y comprobar que `nft list ruleset` sigue mostrando las reglas.

- **Reversión:** `systemctl disable --now nftables` y `nft flush ruleset`.
- **Adaptación desde Rocky:** Rocky trae `firewalld` (que usa nftables por debajo). En LFS no hay `firewalld`: se usa nftables directo con su propia unidad.

## 10. CAT-LOG-03: auditoría de cambios críticos (auditd)

- **Riesgo:** hoy un cambio en `/etc/passwd`, `/etc/shadow` o `sshd_config` no deja ningún evento.
- **Estado de partida:** el kernel tiene `CONFIG_AUDIT` y `CONFIG_AUDITSYSCALL`; falta el demonio y las reglas.
- **Medida:** instalar el paquete **audit** (BLFS 13.1, activar el soporte de systemd que indica la página) y cargar `hachios-audit.rules`.
```
install -d -m 750 /etc/audit/rules.d
install -m 640 /home/admin/hachios-audit.rules /etc/audit/rules.d/hachios.rules
systemctl enable --now auditd
augenrules --load
auditctl -l
```
- **Prueba:** `useradd pruebaaud; ausearch -k identidad --start recent | tail -5; userdel -r pruebaaud`. Debe aparecer el evento sobre `/etc/passwd`.
- **Reversión:** `systemctl disable --now auditd` y borrar `/etc/audit/rules.d/hachios.rules`.

## 11. CAT-ACT-01: kernel con aviso crítico

- **Riesgo:** el kernel 7.1.8 tiene el aviso sa-13.1-102 (crítico, use-after-free en TCP IPv4 explotable en remoto). La versión corregida es 7.2.10 o 7.3.
- **Medida:** compilar el kernel corregido con la misma configuración y dejar el anterior como alternativa de arranque. Con el snapshot sacado, es seguro.
```
cd /sources && tar xf linux-NUEVA_VERSION.tar.xz && cd linux-NUEVA_VERSION
cp /boot/config-7.1.8 .config
make olddefconfig
make -j4
make modules_install            # solo si el kernel tiene módulos
cp arch/x86/boot/bzImage /boot/vmlinuz-NUEVA_VERSION-lfs-13.1-systemd
cp System.map /boot/System.map-NUEVA_VERSION
cp .config /boot/config-NUEVA_VERSION
```
Agregar una segunda entrada en `/boot/grub/grub.cfg` (copiar la existente con el nombre del kernel nuevo) y dejar `set default=0` apuntando al nuevo. Reiniciar y comprobar `uname -r`.
- **Avisos no críticos** (OpenSSH 10.5p1 → 10.6p1; OpenSSL 4.0.1 → 4.0.3): se documentan como riesgo residual o se actualizan si hay tiempo. Actualizar OpenSSL obliga a recompilar `sshd`.
- **Reversión:** elegir la entrada vieja en GRUB.

## 12. CAT-ARR-01: GRUB protegido

- **Riesgo:** sin contraseña, desde la consola se puede pulsar `e`, agregar `init=/bin/bash` al kernel y obtener una shell de root.
- **Medida:** definir superusuario y contraseña (hash PBKDF2) y proteger el archivo. La entrada de arranque se marca `--unrestricted` para que la VM siga arrancando sola.
```
cp -a /boot/grub/grub.cfg /boot/grub/grub.cfg.bak-antes-hardening
grub-mkpasswd-pbkdf2           # pide la contraseña dos veces y muestra grub.pbkdf2.sha512...
```
Editar `/boot/grub/grub.cfg`: agregar arriba
```
set superusers="gadmin"
password_pbkdf2 gadmin grub.pbkdf2.sha512.10000.PEGAR_EL_HASH_COMPLETO
```
y cambiar cada línea `menuentry "..." {` por `menuentry "..." --unrestricted {`. Después:
```
chmod 600 /boot/grub/grub.cfg
```
- **Prueba:** reiniciar, pulsar `e` en el menú de GRUB: debe pedir usuario y contraseña. El arranque normal sigue sin pedirlos.
- **No subir** al repositorio el hash real ni la contraseña.
- **Reversión:** `cp /boot/grub/grub.cfg.bak-antes-hardening /boot/grub/grub.cfg`.
- **Adaptación desde Rocky:** Rocky genera `grub.cfg` con `grub2-mkconfig` y usa `grub2-setpassword`. En LFS `grub.cfg` se escribe a mano (está en `config/lfs/grub.cfg`), así que las líneas se agregan directamente.

---

## Verificación final

1. Reiniciar la VM y comprobar que el servicio principal, SSH con clave, el firewall y los sysctl siguen activos.
2. Correr `python3 /usr/local/lib/hachios/hachios_audit.py | tee /root/evidencias/auditoria-final/final.txt` y guardar los reportes JSON y MD en `evidencias/auditoria-final/`.
3. Resultado esperado: los 8 controles automatizados en PASS. Los controles restantes del catálogo se verifican a mano con los comandos de `Controles-del-catalogo.md`, repetidos después del hardening.
