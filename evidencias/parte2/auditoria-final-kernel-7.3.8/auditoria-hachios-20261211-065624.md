# Informe de Auditoría de Seguridad — HachiOS

- **Versión de la herramienta:** 1.0
- **Fecha de ejecución:** 2026-12-11 06:56:24 UTC
- **Host:** hachios
- **Resumen:** 8 PASS | 0 WARN | 0 FAIL (Total: 8)

## Resumen de Resultados

| ID | Control | Estado | Detalle |
| :--- | :--- | :---: | :--- |
| **CAT-SSH-01** | Bloqueo de login directo de root por SSH | **PASS** | El inicio de sesión directo de root por SSH está deshabilitado. |
| **CAT-SSH-02** | Autenticación SSH basada exclusivamente en clave pública | **PASS** | Solo se permite autenticación mediante clave pública; contraseñas deshabilitadas. |
| **CAT-RED-01** | Puertos en escucha limitados a servicios autorizados | **PASS** | Todos los puertos expuestos en red coinciden con los autorizados ([22]). |
| **CAT-IDN-01** | Unicidad de cuenta con privilegios UID 0 (solo root) | **PASS** | Únicamente la cuenta 'root' posee UID 0. |
| **CAT-SRV-01** | Minimización de servicios activos y habilitados | **PASS** | Solo están activos y habilitados los servicios esenciales de HachiOS. |
| **CAT-LOG-01** | Persistencia de registros en systemd-journald | **PASS** | Journal persistente operativo con 11 arranques registrados. |
| **PROP-MON-01** | Ejecución sin privilegios y aislamiento de monitor.service | **PASS** | monitor.service corre como usuario sin privilegios y cuenta con directivas de aislamiento. |
| **PROP-MON-02** | Integridad y control de acceso de solo lectura del historial de métricas | **PASS** | El historial está protegido contra modificación, contiene registros válidos y respeta el acceso de lectura. |

## Evidencia Técnica por Control

### CAT-SSH-01 — Bloqueo de login directo de root por SSH (`PASS`)
- **Diagnóstico:** El inicio de sesión directo de root por SSH está deshabilitado.
- **Evidencia recolectada:** `sshd -T -> permitrootlogin = no`

### CAT-SSH-02 — Autenticación SSH basada exclusivamente en clave pública (`PASS`)
- **Diagnóstico:** Solo se permite autenticación mediante clave pública; contraseñas deshabilitadas.
- **Evidencia recolectada:** `PubkeyAuthentication=yes, PasswordAuthentication=no, KbdInteractiveAuthentication=no, PermitEmptyPasswords=no, HostbasedAuthentication=no`

### CAT-RED-01 — Puertos en escucha limitados a servicios autorizados (`PASS`)
- **Diagnóstico:** Todos los puertos expuestos en red coinciden con los autorizados ([22]).
- **Evidencia recolectada:** `tcp/53 (127.0.0.53:53) -> users:(("systemd-resolve",pid=157,fd=17)); tcp/22 (0.0.0.0:22) -> users:(("sshd",pid=268,fd=6)); tcp/53 (127.0.0.54:53) -> users:(("systemd-resolve",pid=157,fd=19)); tcp/22 (*:22) -> users:(("sshd",pid=268,fd=7)); udp/53 (127.0.0.54:53) -> users:(("systemd-resolve",pid=157,fd=18)); udp/53 (127.0.0.53:53) -> users:(("systemd-resolve",pid=157,fd=16)); udp/546 ([fe80::a00:27ff:febf:ff6f]:546) -> users:(("systemd-network",pid=265,fd=26))`

### CAT-IDN-01 — Unicidad de cuenta con privilegios UID 0 (solo root) (`PASS`)
- **Diagnóstico:** Únicamente la cuenta 'root' posee UID 0.
- **Evidencia recolectada:** `Cuentas con UID 0 en /etc/passwd: root`

### CAT-SRV-01 — Minimización de servicios activos y habilitados (`PASS`)
- **Diagnóstico:** Solo están activos y habilitados los servicios esenciales de HachiOS.
- **Evidencia recolectada:** `Activos (14): auditd.service, dbus.service, getty@tty1.service, monitor.service, sshd.service, systemd-journald.service, systemd-logind.service, systemd-networkd.service, systemd-nsresourced.service, systemd-oomd.service, systemd-resolved.service, systemd-timesyncd.service, systemd-udevd.service, systemd-userdbd.service | Unidades innecesarias detectadas: ninguna`

### CAT-LOG-01 — Persistencia de registros en systemd-journald (`PASS`)
- **Diagnóstico:** Journal persistente operativo con 11 arranques registrados.
- **Evidencia recolectada:** `/var/log/journal existe=True, arranques_registrados=11, consulta_arranque_anterior=OK`

### PROP-MON-01 — Ejecución sin privilegios y aislamiento de monitor.service (`PASS`)
- **Diagnóstico:** monitor.service corre como usuario sin privilegios y cuenta con directivas de aislamiento.
- **Evidencia recolectada:** `active=active, enabled=enabled, User=monitor, MainPID=270, NoNewPrivileges=yes, ProtectSystem=strict, ProtectHome=yes, script(uid=0 modo=0o755)`

### PROP-MON-02 — Integridad y control de acceso de solo lectura del historial de métricas (`PASS`)
- **Diagnóstico:** El historial está protegido contra modificación, contiene registros válidos y respeta el acceso de lectura.
- **Evidencia recolectada:** `archivo=/var/lib/monitor/estado.jsonl (uid=999, gid=998, modo=0o644, lineas=3378, formato_jsonl=OK), dir=/var/lib/monitor (modo=0o755), usuario='admin' (uid=1000): lectura=OK, escritura=BLOQUEADA`
