- Control: CAT-IDN-01
Condición a verificar: Solo root tiene UID 0
Verificación:
Tras crear un usuario intruso con ID=0 y correr `awk -F: '$3==0 {print $1}' /etc/passwd` tenemos de salida:
root
intruso 

Estado Actual: <span style="color: #ff0000;">FAIL</span>  - Se puede crear un acceso root oculto.
Observación: Se da el mensaje de warning 'intruso's uid 0 outside of the UID_MIN 1000 and UID_MAX 60000 range.' pero aún así se crea el usuario

- Control: CAT-IDN-02
Condición a verificar: Ninguna cuenta con capacidad de login tiene contraseña
vacía.
Verificación: Tras crear un usuario prueba con contraseña vacía el comando `awk -F: '$2=="" {print $1}' /etc/shadow` da como salida: prueba

Estado Actual: <span style="color: #ff0000;">FAIL</span>  - se puede crear una cuenta con capacidad de login con el campo de contraseña vacío


- Control: CAT-SSH-01
Condición a verificar: La configuración efectiva de SSH impide login directo de root.
Verificación: El comando `sshd -T | grep -i '^permitrootlogin`
retorna `PermitRootLogin no`
Además, al intentar iniciar sesión directamente al root por ssh no ingresa a pesar de poner las credenciales correctas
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

Observación: No hay ningún parámetro definido en `/etc/sysctl.d/` ni en `sysctl.conf`: el grupo no estableció configuración persistente. Los valores correctos son los por defecto del kernel.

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


Estado Actual:

- Control: CAT-LOG-02
Condición a verificar: Intentos de autenticación exitosos/fallidos quedan registrados con información suficiente.
Verificación:

Estado Actual: 
Observación:

- Control: CAT-LOG-03
Condición a verificar: Cambios en archivos críticos generan eventos mediante auditd u otro mecanismo justificado.
Verificación:

Estado Actual: 
Observación:

- Control: CAT-ACT-01
Condición a verificar: Versiones de kernel y componentes expuestos se contrastan con avisos de seguridad de LFS/BLFS.
Verificación:

Estado Actual: 
Observación: