- Control: CAT-IDN-01
Condición a verificar: Solo root tiene UID 0

Verificación:
Tras crear un usuario intruso con ID=0 y correr `awk -F: '$3==0 {print $1}' /etc/passwd` tenemos de salida:
root
intruso 

Estado Actual: <span style="color: #ff0000;">FAIL</span>  - Se puede crear un acceso root oculto.

Observación: Se da el mensaje de warning 'intruso's uid 0 outside of the UID_MIN 1000 and UID_MAX 60000 range.' pero aún así se crea el usuario

Aclaración (08/12/2026): el FAIL corresponde a una prueba controlada, en la que se creó a propósito el usuario `intruso` con UID 0 para comprobar que el comando lo detecta. En el estado real del sistema, sin la cuenta de prueba, solo `root` tiene UID 0, y la auditoría automática de la herramienta (v1.0) lo confirma con PASS (`evidencias/auditoria-inicial/`). La cuenta `intruso` se elimina al terminar la prueba.

- Control: CAT-IDN-02
Condición a verificar: Ninguna cuenta con capacidad de login tiene contraseña
vacía.

Verificación: Tras crear un usuario prueba con contraseña vacía el comando `awk -F: '$2=="" {print $1}' /etc/shadow` da como salida: prueba

Estado Actual: <span style="color: #ff0000;">FAIL</span>  - se puede crear una cuenta con capacidad de login con el campo de contraseña vacío


- Control: CAT-SSH-01
Condición a verificar: La configuración efectiva de SSH impide login directo de root.

Verificación: El comando `sshd -T | grep -i '^permitrootlogin`
retorna `PermitRootLogin no`
Además, al intentar iniciar sesión directamente al root por ssh no ingresa a pesar de poner las credenciales correctas.

Estado Actual:  <span style="color: #15ff00;">PASS</span> - La configuración efectiva de SSH no permite el login directo de root.

Observación: Esta vulnerabilidad ya fue tratada al momento de instalar herramienta OpenSSH por recomendación del libro BLFS.

- Control: CAT-PER-01
Condición a verificar: passwd, group, shadow y gshadow tienen propietario, grupo y permisos acordes.

Verificación: El comando `stat -c '%n %U:%G %a' /etc/passwd /etc/group /etc/shadow /etc/gshadow` retorna: 
/etc/passwd root:root 644
/etc/group root:root 644
/etc/shadow root:root 400
/etc/gshadow root:root 400

Estado Actual: <span style="color: #15ff00;">PASS</span> - passwd, group, shadow y gshadow tienen dueño root y permisos acordes. 

Observación: Solo el usuario root puede cambiar los permisos de de estos archivos

- Control: CAT-IDN-03
Condición a verificar: Cuentas de sistema/servicio no tienen shell de login ni contraseña utilizable.

Verificación: Ejecutamos el algoritmo en hash:
while IFS=: read -r u x uid gid c h shell; do
  [ "$uid" -ge 1 ] && [ "$uid" -lt 1000 ] || continue
  hash=$(awk -F: -v u="$u" '$1==u {print $2}' /etc/shadow)
  echo "$u shell=$shell hash=${hash:0:1}"
done < /etc/passwd
tenemos de salida:
bin shell=/usr/bin/false hash=x
daemon shell=/usr/bin/false hash=x
messagebus shell=/usr/bin/false hash=x
systemd-journal-gateway shell=/usr/bin/false hash=x
systemd-journal-remote shell=/usr/bin/false hash=x
systemd-journal-upload shell=/usr/bin/false hash=x
systemd-network shell=/usr/bin/false hash=x
systemd-resolve shell=/usr/bin/false hash=x
systemd-timesync shell=/usr/bin/false hash=x
systemd-coredump shell=/usr/bin/false hash=x
uuidd shell=/usr/bin/false hash=x
systemd-oom shell=/usr/bin/false hash=x
sshd shell=/bin/false hash=!
monitor shell=/usr/sbin/nologin hash=!

Estado Actual: <span style="color: #15ff00;">PASS</span> - ninguna cuenta tiene un shell de login. Todas usan /usr/bin/false, /bin/false o nologin.

- Control: CAT-IDN-04
Condición a verificar: Solo usuarios o grupos autorizados pueden obtener privilegios de root.

Verificación: `stat -c '%n %U:%G %a' /usr/bin/su` retorna:
/usr/bin/su root:root 4755
`getent group wheel` retorna:
wheel:x:97:

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - una cuenta local comprometida puede intentar autenticarse como root con `su` (fuerza bruta o contraseña filtrada).

Observación: `su` es del grupo `root` y tiene permiso de ejecución para "otros", por lo que cualquier usuario local puede invocarlo. El grupo `wheel` no está asociado a `su` y no tiene miembros autorizados.


- Control: CAT-SSH-02
Condición a verificar: SSH usa mecanismos autorizados y rechaza contraseñas vacías; si se exige clave pública, se valida la configuración efectiva.

Verificación: El comando `sshd -T | grep -Ei '^(permitemptypasswords|passwordauthentication|pubkeyauthentication|kbdinteractiveauthentication|hostbasedauthentication) '` retorna:
HostbasedAuthentication no
PubkeyAuthentication yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
PermitEmptyPasswords no

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - `PasswordAuthentication yes`, aceptar contraseñas, el único servicio expuesto del sistema queda sujeto a ataques de fuerza bruta y a credenciales filtradas.

Observación: `KbdInteractiveAuthentication yes` Implica que el servidor ofrece un segundo método de autenticación interactiva por teclado, además de la contraseña. Si ese método tiene algo detrás, puede ser otra vía para entrar con contraseña.

- Control: CAT-RED-01
Condición a verificar: Puertos en escucha coinciden con servicios autorizados y se asocian a procesos conocidos.

Verificación: ss -tlnpH
ss -ulnpH
LISTEN    0         0                 0.0.0.0:22           0.0.0.0:*     users:(("sshd",pid=233,fd=6))
LISTEN    0         0              127.0.0.54:53           0.0.0.0:*     users:(("systemd-resolve",pid=152,fd=25))
LISTEN    0         0              127.0.0.53:53           0.0.0.0:*     users:(("systemd-resolve",pid=152,fd=23))
LISTEN    0         0                 0.0.0.0:5355         0.0.0.0:*     users:(("systemd-resolve",pid=152,fd=14))
LISTEN    0         0                       *:22                 *:*     users:(("sshd",pid=233,fd=7))
LISTEN    0         0                       *:5355               *:*     users:(("systemd-resolve",pid=152,fd=16))
UNCONN  0       0                           0.0.0.0:5353     0.0.0.0:*   users:(("systemd-resolve",pid=152,fd=17))
UNCONN  0       0                           0.0.0.0:5355     0.0.0.0:*   users:(("systemd-resolve",pid=152,fd=13))
UNCONN  0       0                        127.0.0.54:53       0.0.0.0:*   users:(("systemd-resolve",pid=152,fd=24))
UNCONN  0       0                        127.0.0.53:53       0.0.0.0:*   users:(("systemd-resolve",pid=152,fd=22))
UNCONN  0       0                      192.168.0.17:68       0.0.0.0:*   users:(("systemd-network",pid=205,fd=28))
UNCONN  0       0        [fe80::a00:27ff:febf:ff6f]:546            *:*   users:(("systemd-network",pid=205,fd=29))
UNCONN  0       0                                 *:5353           *:*   users:(("systemd-resolve",pid=152,fd=18))
UNCONN  0       0                                 *:5355           *:*   users:(("systemd-resolve",pid=152,fd=15))

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - exposición innecesaria de servicios de resolución multicast, que amplía la superficie de ataque. `systemd-resolved` también escucha en todas las interfaces en tcp/5355, udp/5355 y udp/5353 (LLMNR y mDNS). El servicio está autorizado, pero esos puertos no forman parte del propósito del perfil.

- Control: CAT-RED-02
Condición a verificar: Parámetros de forwarding, redirects, source routing, rp_filter y SYN cookies son acordes al perfil y persistentes.

Verificación:
 `sysctl net.ipv4.ip_forward net.ipv4.conf.all.accept_redirects net.ipv4.conf.all.send_redirects net.ipv4.conf.all.accept_source_route net.ipv4.conf.all.rp_filter net.ipv4.tcp_syncookies`
  `sysctl -a 2>/dev/null | grep -E '^net\.ipv4\.conf\.[^.]+\.(accept_redirects|send_redirects|accept_source_route|rp_filter) '`

Estado actual:  <span style="color: #ff0000;">FAIL</span> -

  | Parámetro | all | default | eth0 | Perfil |
  |---|---|---|---|---|
  | `net.ipv4.ip_forward` | 0 | - | - | 0 |
  | `accept_redirects` | 1 | 1 | 1 | 0 |
  | `send_redirects` | 1 | 1 | 1 | 0 |
  | `accept_source_route` | 0 | 0 | 0 | 0 |
  | `rp_filter` | 0 | 2 | 2 | 1 |
  | `net.ipv4.tcp_syncookies` | 1 | - | - | 1 |
El riesgo es que sin validación estricta del origen ni rechazo de redirecciones, se facilita el desvío de tráfico y la falsificación de direcciones.

Observación: Observación: No hay ningún parámetro definido en /etc/sysctl.d/ ni en sysctl.conf: el grupo no estableció configuración persistente. Los valores actuales son los por defecto del kernel y de systemd, que no cumplen el perfil.

- Control: CAT-PER-02
Condición a verificar: No hay archivos/directorios world-writable injustificados; /tmp y /var/tmp tienen sticky bit cuando corresponda.

Verificación: `find / -xdev -type d -perm -0002 ! -perm -1000 2>/dev/null` (Sin Salida)
`find / -xdev -type f -perm -0002 2>/dev/null` (Sin Salida)
`stat -c '%n %a' /tmp /var/tmp`
/tmp 1777
/var/tmp 1777

Estado Actual: <span style="color: #15ff00;">PASS</span> - /tmp y /var/tmp tienen modo 1777 (escritura para todos, con sticky bit). Eso significa que no hay directorios escribibles por todos sin sticky ni archivos regulares escribibles por todos en la partición raíz.

Observación: El sistema no tiene directorios ni archivos con escritura global injustificados, por lo que no hay hallazgo y no se aplica hardening. El estado inicial ya cumple.

- Control: CAT-PER-03
Condición a verificar: Binarios SUID/SGID coinciden con una lista justificable.
Verificación:  `find / -xdev -type f \( -perm -4000 -o -perm -2000 \) -exec stat -c '%n %U:%G %a' {} + 2>/dev/null | sort` tiene salida:
/usr/bin/chage root:root 4755
/usr/bin/chfn root:root 4755
/usr/bin/chsh root:root 4755
/usr/bin/gpasswd root:root 4755
/usr/bin/mount root:root 4755
/usr/bin/newgidmap root:root 4755
/usr/bin/newgrp root:root 4755
/usr/bin/newuidmap root:root 4755
/usr/bin/passwd root:root 4755
/usr/bin/ping6 root:root 4755
/usr/bin/ping root:root 4755
/usr/bin/su root:root 4755
/usr/bin/traceroute root:root 4755
/usr/bin/umount root:root 4755
/usr/bin/wall root:tty 2755
/usr/libexec/dbus-daemon-launch-helper root:messagebus 4110
/usr/libexec/ssh-keysign root:root 4711

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - Demasiados binarios innecesarios,  cada binario SUID es un posible camino de escalada si tiene una vulnerabilidad; conviene tener solo los necesarios. 

Observación: Una lista razonable de binarios autorizados podría ser  `su`, `passwd`, `dbus-daemon-launch-helper`, `ping`, `ping6`.

- Control: CAT-ARR-01
Condición a verificar: GRUB limita cambios no autorizados y su configuración está protegida.

Verificación:
 `grep -nE '^\s*(set superusers|password_pbkdf2|password )' /boot/grub/grub.cfg`
Sin coincidencias.

`stat -c '%n %U:%G %a' /boot/grub/grub.cfg /boot/grub /boot`
/boot/grub/grub.cfg root:root 644
/boot/grub root:root 755
/boot root:root 755

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - GRUB no define ningún superusuario ni contraseña: desde la consola se puede pulsar `e` en el menú, modificar la línea del kernel (por ejemplo, agregar `init=/bin/bash`) y obtener una shell de root. `grub.cfg` es legible por todos los usuarios.
  
- Control: CAT-KRN-01
Condición a verificar: Protecciones seleccionadas (ASLR, punteros, dmesg, enlaces, volcados) están activas y persistentes según el perfil.

Verificación:
 `sysctl kernel.randomize_va_space kernel.kptr_restrict kernel.dmesg_restrict fs.protected_symlinks fs.protected_hardlinks fs.suid_dumpable`
  `grep -rHE 'randomize_va_space|kptr_restrict|dmesg_restrict|protected_symlinks|protected_hardlinks|suid_dumpable' /etc/sysctl.d /run/sysctl.d /usr/local/lib/sysctl.d /usr/lib/sysctl.d /etc/sysctl.conf`
kernel.randomize_va_space = 2
kernel.kptr_restrict = 0
kernel.dmesg_restrict = 0
fs.protected_symlinks = 1
fs.protected_hardlinks = 1
fs.suid_dumpable = 2

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - `kptr_restrict=0`, `dmesg_restrict=0`, `suid_dumpable=2` no cumplen
Un usuario sin privilegios puede leer `dmesg` y las direcciones del kernel, lo que facilita aprovechar otras vulnerabilidades.
`suid_dumpable=2` lo establece `systemd-coredump` (`50-coredump.conf`); el perfil pide 0.
`protected_symlinks` y `protected_hardlinks` los define systemd.
`randomize_va_space=2` es el valor por defecto del kernel y no está definido en ningún archivo, por lo que no es persistente.
  

- Control: CAT-SRV-01
Condición a verificar: Unidades activas/habilitadas coinciden con los servicios necesarios.

Verificación:
`systemctl get-default`
`systemctl list-units --type=service --state=running --no-legend --no-pager`
`systemctl list-unit-files --state=enabled --no-legend --no-pager`
SALIDA:
multi-user.target
  dbus.service            loaded active running D-Bus System Message Bus
  getty@tty1.service      loaded active running Getty on tty1
  monitor.service         loaded active running Monitor de hachiOS (CPU…
  sshd.service            loaded active running OpenSSH Daemon
  systemd-journald.servi… loaded active running Journal Service
  systemd-logind.service  loaded active running User Login Management
  systemd-networkd.servi… loaded active running Network Management
  systemd-nsresourced.se… loaded active running Namespace Resource Mana…
  systemd-oomd.service    loaded active running Userspace Out-Of-Memory…
  systemd-resolved.servi… loaded active running Network Name Resolution
  systemd-timesyncd.serv… loaded active running Network Time Synchroniz…
  systemd-udevd.service   loaded active running Rule-based Manager for …
  systemd-userdbd.service loaded active running User Database Manager
getty@.service                          enabled enabled
monitor.service                         enabled enabled
sshd.service                            enabled enabled
systemd-confext.service                 enabled enabled
systemd-network-generator.service       enabled enabled
systemd-networkd-wait-online.service    enabled enabled
systemd-networkd.service                enabled enabled
systemd-oomd.service                    enabled enabled
systemd-pstore.service                  enabled enabled
systemd-resolved.service                enabled enabled
systemd-sysext.service                  enabled enabled
systemd-timesyncd.service               enabled enabled
systemd-udev-load-credentials.service   enabled enabled
systemd-userdb-load-credentials.service enabled enabled
systemd-factory-reset.socket            enabled enabled
systemd-journald-audit.socket           enabled enabled
systemd-mountfsd.socket                 enabled enabled
systemd-networkd-resolve-hook.socket    enabled enabled
systemd-networkd-varlink-metrics.socket enabled enabled
systemd-networkd-varlink.socket         enabled enabled
systemd-networkd.socket                 enabled enabled
systemd-nsresourced.socket              enabled enabled
systemd-oomd.socket                     enabled enabled
systemd-report-basic.socket             enabled enabled
systemd-report-cgroup.socket            enabled enabled
systemd-resolved-monitor.socket         enabled enabled
systemd-resolved-varlink.socket         enabled enabled
systemd-storage-block.socket            enabled enabled
systemd-storage-fs.socket               enabled enabled
systemd-sysext.socket                   enabled enabled
systemd-userdbd.socket                  enabled enabled
machines.target                         enabled enabled
reboot.target                           enabled enabled
remote-fs.target                        enabled enabled

Estado Actual:  <span style="color: #ff0000;">FAIL</span> - Servicios habilitados sin justificación: `systemd-sysext`, `systemd-confext`, `systemd-userdb-load-credentials`.  Cada servicio activo o activable es superficie de ataque y consume recursos sin aportar al propósito del perfil.
Observación:

- Control: CAT-LOG-01
Condición a verificar: Los eventos de journald persisten entre reinicios y puede consultarse un arranque anterior.

Verificación:
 `ls -ld /var/log/journal /run/log/journal`
 `journalctl --list-boots --no-pager`
 `journalctl --disk-usage`
 `systemd-analyze cat-config systemd/journald.conf | grep -i Storage`
 `journalctl -b -1 -n 3 --no-pager`

Estado Actual: <span style="color: #15ff00;">PASS</span> -
  - `/var/log/journal` existe (grupo `systemd-journal`).
  - `--list-boots` lista 5 arranques; el journal ocupa 47 MB.
  - `Storage` no está definido por el grupo (`#Storage=persistent`, valor por defecto).

- Control: CAT-SSH-03
Condición a verificar: SSH restringe usuarios/grupos y aplica límites razonables de autenticación/sesión; se realiza una prueba de rechazo.
Verificación:
`sshd -T | grep -Ei '^(allowusers|allowgroups|denyusers|denygroups|maxauthtries|logingracetime|maxsessions|maxstartups|clientaliveinterval|clientalivecountmax) '`
LoginGraceTime 120
MaxAuthTries 6
MaxSessions 10
ClientAliveInterval 0
ClientAliveCountMax 3
MaxStartups 10:30:100

Estado Actual:   <span style="color: #ff0000;">FAIL</span> - Cualquier cuenta local con credenciales válidas puede abrir una sesión remota. Los límites de autenticación y sesión están en los valores por defecto de OpenSSH.

- Control: CAT-RED-03
Condición a verificar: Firewall activo y persistente con política restrictiva; solo permite servicios autorizados y se prueba desde otro equipo.
Verificación:
command -v nft iptables ip6tables
Sin salida
systemctl status nftables
Unit nftables.service could not be found.
grep -E "^CONFIG_(NETFILTER|NF_TABLES|NFT_CT|IP_NF_IPTABLES)=" /boot/config-7.1.8
CONFIG_NETFILTER=y
CONFIG_NF_TABLES=y
CONFIG_NFT_CT=y
CONFIG_IP_NF_IPTABLES=y

Prueba desde otro equipo de la red (192.168.0.14):
Test-NetConnection 192.168.0.17 -Port 5355
ComputerName     : 192.168.0.17
RemotePort       : 5355
InterfaceAlias   : Wi-Fi
SourceAddress    : 192.168.0.14
TcpTestSucceeded : True


Estado Actual: <span style="color: #ff0000;">FAIL</span> - No hay herramienta de firewall instalada (nft, iptables ni ip6tables), no hay reglas cargadas y no existe el servicio nftables, por lo que no hay firewall activo ni persistente. El kernel tiene netfilter y nf_tables compilados (=y), pero sin herramienta ni política. Desde otro equipo de la red (192.168.0.14), el puerto 5355/tcp, que no forma parte del propósito del sistema, es alcanzable (TcpTestSucceeded: True).

- Control: CAT-LOG-02
Condición a verificar: Intentos de autenticación exitosos/fallidos quedan registrados con información suficiente.

Verificación:
sshd -T | grep -i loglevel
LogLevel INFO
journalctl -u sshd --no-pager | grep -E "Accepted|Failed password|Invalid user" | tail -n 8
Dec 07 03:02:56 hachios sshd-session[42569]: Accepted password for admin from 192.168.0.14 port 64344 ssh2
Dec 07 03:44:07 hachios sshd-session[42819]: Accepted password for admin from 192.168.0.14 port 58662 ssh2
Dec 07 04:15:10 hachios sshd-session[42977]: Accepted password for admin from 192.168.0.14 port 63167 ssh2
Dec 07 06:05:51 hachios sshd-session[43502]: Accepted password for admin from 192.168.0.14 port 55136 ssh2
Dec 07 06:07:31 hachios sshd-session[43515]: Invalid user usuariofalso from 192.168.0.14 port 65153
Dec 07 06:07:37 hachios sshd-session[43515]: Failed password for invalid user usuariofalso from 192.168.0.14 port 65153 ssh2
Dec 07 06:07:49 hachios sshd-session[43515]: Failed password for invalid user usuariofalso from 192.168.0.14 port 65153 ssh2
Dec 07 06:08:15 hachios sshd-session[43515]: Failed password for invalid user usuariofalso from 192.168.0.14 port 65153 ssh2
ls -ld /var/log/journal; journalctl --list-boots | head
drwxr-sr-x+ 3 root systemd-journal 4096 Dec  5 00:28 /var/log/journal
IDX BOOT ID                          FIRST ENTRY                 LAST ENTRY
 -4 b283571b1d7a405ab6a8f7b5810a90f4 Sat 2026-12-05 00:28:46 UTC Sat 2026-12-05 01:01:10 UTC
 -3 f27c0f69bb9c45edb0c9a3db60570813 Sat 2026-12-05 01:13:30 UTC Sat 2026-12-05 01:48:07 UTC
 -2 00cfdb209e504a74936854bc3d766e26 Sat 2026-12-05 02:38:54 UTC Sat 2026-12-05 04:40:47 UTC
 -1 20e29c48f9ac4ef38ba44e315d3f505e Sat 2026-12-05 06:43:57 UTC Sat 2026-12-05 05:26:14 UTC
  0 2193b5beba774d16935ad1b4f4838d1e Sat 2026-12-05 08:15:21 UTC Mon 2026-12-07 06:45:03 UTC
  
Estado Actual: <span style="color: #15ff00;">PASS</span> - sshd tiene LogLevel INFO y el journal de systemd registra tanto los accesos exitosos como los fallidos. Cada evento incluye resultado (Accepted, Failed password, Invalid user), usuario, IP de origen (192.168.0.14), puerto, método (password) y hora. Se verificó con accesos reales del usuario admin y con intentos fallidos provocados con un usuario inexistente (usuariofalso).
El journal es persistente (existe /var/log/journal y conserva 5 arranques), por lo que los eventos de autenticación sobreviven a los reinicios.

- Control: CAT-LOG-03
Condición a verificar: Cambios en archivos críticos generan eventos mediante auditd u otro mecanismo justificado.

Verificación:
command -v auditctl auditd; echo "auditctl/auditd: $?"
auditctl/auditd: 1
systemctl is-active auditd
inactive
grep -E "^CONFIG_(AUDIT|AUDITSYSCALL)=" /boot/config-7.1.8
CONFIG_AUDIT=y
CONFIG_AUDITSYSCALL=y
ls -ld /var/log/audit
ls: cannot access '/var/log/audit': No such file or directory

Estado Actual: <span style="color: #ff0000;">FAIL</span> - No hay mecanismo de auditoría activo: auditctl y auditd no están instalados, el servicio auditd está inactivo y no existe /var/log/audit. El kernel sí tiene soporte de auditoría (CONFIG_AUDIT y CONFIG_AUDITSYSCALL en y), pero sin daemon ni reglas, por lo que los cambios en archivos críticos (/etc/passwd, /etc/shadow, /etc/ssh/sshd_config) no generan eventos.

- Control: CAT-ACT-01
Condición a verificar: Versiones de kernel y componentes expuestos se contrastan con avisos de seguridad de LFS/BLFS.

Verificación:
uname -r
7.1.8
ssh -V
OpenSSH_10.5p1, OpenSSL 4.0.1 9 Jun 2026
openssl version
OpenSSL 4.0.1 9 Jun 2026 (Library: OpenSSL 4.0.1 9 Jun 2026)
systemctl --version
systemd 261 (261.2)

Contraste con los avisos de LFS/BLFS 13.1 (https://www.linuxfromscratch.org/lfs/advisories/), consultados el 07/12/2026 y buscando por linux, openssh, openssl y systemd.

Estado Actual: <span style="color: #ff0000;">FAIL</span> - Hay 1 aviso crítico pendiente: kernel 7.1.8, sa-13.1-102 (2026-11-08, Crítico, CVE-2026-98432), use-after-free en TCP IPv4 explotable en remoto. Corregido en 7.2.10 y 7.3; la 7.1.8 no figura entre las versiones corregidas.
Avisos no críticos pendientes (no cambian el estado):
- OpenSSH 10.5p1: sa-13.1-057 (2026-10-07, Medio), corregido en 10.6p1.
- OpenSSL 4.0.1: sa-13.1-021 (2026-09-14, Medio, 4.0.2) y 4.0.3 (CVE-2026-84782, Alta).
systemd 261.2: sin avisos aplicables (el último, sa-13.0-008, se corrigió en 259.5).
