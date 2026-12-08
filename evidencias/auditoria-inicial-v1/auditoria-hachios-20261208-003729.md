# Informe de Auditoría de Seguridad — HachiOS

- **Versión de la herramienta:** 1.0
- **Fecha de ejecución:** 2026-12-08 00:37:29 UTC
- **Host:** hachios
- **Resumen:** 3 PASS | 2 WARN | 3 FAIL (Total: 8)

## Resumen de Resultados

| ID | Control | Estado | Detalle |
| :--- | :--- | :---: | :--- |
| **CAT-SSH-01** | Bloqueo de login directo de root por SSH | **PASS** | El inicio de sesión directo de root por SSH está deshabilitado. |
| **CAT-SSH-02** | Autenticación SSH basada exclusivamente en clave pública | **FAIL** | PasswordAuthentication está habilitado ('yes'), exponiendo SSH a fuerza bruta. |
| **CAT-RED-01** | Puertos en escucha limitados a servicios autorizados | **FAIL** | Puertos no autorizados expuestos: tcp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=14)), tcp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=16)), udp/5353 (0.0.0.0:5353) -> users:(("systemd-resolve",pid=155,fd=17)), udp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=13)), udp/5353 (*:5353) -> users:(("systemd-resolve",pid=155,fd=18)), udp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=15)) |
| **CAT-IDN-01** | Unicidad de cuenta con privilegios UID 0 (solo root) | **PASS** | Únicamente la cuenta 'root' posee UID 0. |
| **CAT-SRV-01** | Minimización de servicios activos y habilitados | **FAIL** | Existen unidades habilitadas/activas sin justificación para HachiOS: machines.target, remote-fs.target, systemd-confext.service, systemd-factory-reset.socket, systemd-sysext.service, systemd-sysext.socket, systemd-userdb-load-credentials.service. |
| **CAT-LOG-01** | Persistencia de registros en systemd-journald | **PASS** | Journal persistente operativo con 7 arranques registrados. |
| **PROP-MON-01** | Ejecución sin privilegios y aislamiento de monitor.service | **WARN** | monitor.service corre como usuario no privilegiado ('monitor'), pero carece de directivas de aislamiento en systemd (o no está habilitado). |
| **PROP-MON-02** | Integridad y control de acceso de solo lectura del historial de métricas | **WARN** | La escritura está bloqueada, pero el usuario lector 'admin' no puede leer el archivo debido a los permisos del directorio contenedor (0o750). |

## Evidencia Técnica por Control

### CAT-SSH-01 — Bloqueo de login directo de root por SSH (`PASS`)
- **Diagnóstico:** El inicio de sesión directo de root por SSH está deshabilitado.
- **Evidencia recolectada:** `sshd -T -> permitrootlogin = no`

### CAT-SSH-02 — Autenticación SSH basada exclusivamente en clave pública (`FAIL`)
- **Diagnóstico:** PasswordAuthentication está habilitado ('yes'), exponiendo SSH a fuerza bruta.
- **Evidencia recolectada:** `PubkeyAuthentication=yes, PasswordAuthentication=yes, KbdInteractiveAuthentication=yes, PermitEmptyPasswords=no, HostbasedAuthentication=no`

### CAT-RED-01 — Puertos en escucha limitados a servicios autorizados (`FAIL`)
- **Diagnóstico:** Puertos no autorizados expuestos: tcp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=14)), tcp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=16)), udp/5353 (0.0.0.0:5353) -> users:(("systemd-resolve",pid=155,fd=17)), udp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=13)), udp/5353 (*:5353) -> users:(("systemd-resolve",pid=155,fd=18)), udp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=15))
- **Evidencia recolectada:** `tcp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=14)); tcp/22 (0.0.0.0:22) -> users:(("sshd",pid=235,fd=6)); tcp/53 (127.0.0.54:53) -> users:(("systemd-resolve",pid=155,fd=25)); tcp/53 (127.0.0.53:53) -> users:(("systemd-resolve",pid=155,fd=23)); tcp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=16)); tcp/22 (*:22) -> users:(("sshd",pid=235,fd=7)); udp/5353 (0.0.0.0:5353) -> users:(("systemd-resolve",pid=155,fd=17)); udp/5355 (0.0.0.0:5355) -> users:(("systemd-resolve",pid=155,fd=13)); udp/53 (127.0.0.54:53) -> users:(("systemd-resolve",pid=155,fd=24)); udp/53 (127.0.0.53:53) -> users:(("systemd-resolve",pid=155,fd=22)); udp/5353 (*:5353) -> users:(("systemd-resolve",pid=155,fd=18)); udp/5355 (*:5355) -> users:(("systemd-resolve",pid=155,fd=15)); udp/546 ([fe80::a00:27ff:febf:ff6f]:546) -> users:(("systemd-network",pid=195,fd=27))`

### CAT-IDN-01 — Unicidad de cuenta con privilegios UID 0 (solo root) (`PASS`)
- **Diagnóstico:** Únicamente la cuenta 'root' posee UID 0.
- **Evidencia recolectada:** `Cuentas con UID 0 en /etc/passwd: root`

### CAT-SRV-01 — Minimización de servicios activos y habilitados (`FAIL`)
- **Diagnóstico:** Existen unidades habilitadas/activas sin justificación para HachiOS: machines.target, remote-fs.target, systemd-confext.service, systemd-factory-reset.socket, systemd-sysext.service, systemd-sysext.socket, systemd-userdb-load-credentials.service.
- **Evidencia recolectada:** `Activos (13): dbus.service, getty@tty1.service, monitor.service, sshd.service, systemd-journald.service, systemd-logind.service, systemd-networkd.service, systemd-nsresourced.service, systemd-oomd.service, systemd-resolved.service, systemd-timesyncd.service, systemd-udevd.service, systemd-userdbd.service | Unidades innecesarias detectadas: machines.target, remote-fs.target, systemd-confext.service, systemd-factory-reset.socket, systemd-sysext.service, systemd-sysext.socket, systemd-userdb-load-credentials.service`

### CAT-LOG-01 — Persistencia de registros en systemd-journald (`PASS`)
- **Diagnóstico:** Journal persistente operativo con 7 arranques registrados.
- **Evidencia recolectada:** `/var/log/journal existe=True, arranques_registrados=7, consulta_arranque_anterior=OK`

### PROP-MON-01 — Ejecución sin privilegios y aislamiento de monitor.service (`WARN`)
- **Diagnóstico:** monitor.service corre como usuario no privilegiado ('monitor'), pero carece de directivas de aislamiento en systemd (o no está habilitado).
- **Evidencia recolectada:** `active=active, enabled=enabled, User=monitor, MainPID=1499, NoNewPrivileges=no, ProtectSystem=no, ProtectHome=no, script(uid=0 modo=0o755)`

### PROP-MON-02 — Integridad y control de acceso de solo lectura del historial de métricas (`WARN`)
- **Diagnóstico:** La escritura está bloqueada, pero el usuario lector 'admin' no puede leer el archivo debido a los permisos del directorio contenedor (0o750).
- **Evidencia recolectada:** `archivo=/var/lib/monitor/estado.jsonl (uid=999, gid=998, modo=0o644, lineas=1240, formato_jsonl=OK), dir=/var/lib/monitor (modo=0o750), usuario='admin' (uid=1000): lectura=DENEGADA, escritura=BLOQUEADA`
