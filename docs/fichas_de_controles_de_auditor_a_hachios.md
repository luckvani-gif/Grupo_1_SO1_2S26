# Especificación de Controles para Herramienta de Auditoría — HachiOS

**Perfil evaluado:** `HachiOS` (sistema mínimo de monitoreo basado en LFS que mide CPU, memoria, disco y estado de servicios, guarda el historial en `/var/lib/monitor/estado.jsonl` y registra alertas en `systemd-journald` al superar umbrales; administrado exclusivamente por SSH y consultado en modo solo lectura por operadores).

Los siguientes **8 controles** (6 del catálogo base `CAT-*` + 2 propios del perfil `PROP-MON-*`) cubren los vectores críticos de seguridad y operación de `HachiOS` y sirven como especificación directa para la herramienta de auditoría automatizada.

## Resumen del estado inicial (Baseline observado)

| Control | Nombre resumido | Estado inicial | Observación principal |
| :--- | :--- | :---: | :--- |
| **`CAT-SSH-01`** | Bloqueo de login directo de `root` por SSH | **PASS** | `PermitRootLogin no` activo y verificado. |
| **`CAT-SSH-02`** | Métodos de autenticación seguros en SSH | **FAIL** | `PasswordAuthentication yes` y `KbdInteractiveAuthentication yes` habilitados. |
| **`CAT-RED-01`** | Puertos en escucha autorizados | **FAIL** | `systemd-resolved` expone puertos `5353/udp` y `5355/tcp-udp` (mDNS/LLMNR); solo `22/tcp` está autorizado. |
| **`CAT-IDN-01`** | Exclusividad de UID `0` | **FAIL** | El sistema permite crear cuentas adicionales con `UID 0`. |
| **`CAT-SRV-01`** | Minimización de servicios activos/habilitados | **FAIL** | Unidades habilitadas sin justificación (`systemd-sysext`, `systemd-confext`, `systemd-userdb-load-credentials`). |
| **`CAT-LOG-01`** | Persistencia del Journal | **PASS** | `/var/log/journal` existe y conserva historial entre reinicios. |
| **`PROP-MON-01`** | Mínimo privilegio y aislamiento de `monitor.service` | **WARN** | Corre como `User=monitor` (`999:998`), pero sin directivas de aislamiento (`NoNewPrivileges`, `ProtectSystem`, `ProtectHome`). |
| **`PROP-MON-02`** | Protección y lectura controlada de `/var/lib/monitor/estado.jsonl` | **WARN** | Escritura bloqueada a usuarios no privilegiados y 943 registros activos, pero `/var/lib/monitor` (`750`) impide la lectura al usuario consultor y muestra `UNKNOWN:UNKNOWN` en `stat`. |

## Ficha 1: `CAT-SSH-01` — Bloqueo de acceso directo de `root` por SSH

* **Identificador y nombre:** `CAT-SSH-01` — Bloqueo de login directo de `root` en la configuración efectiva de SSH.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Directa en `HachiOS`, ya que SSH (`22/tcp`) es el único servicio de red expuesto para administración.

  * **Riesgo:** **Alto / Crítico.** Permitir el acceso directo como `root` expone la cuenta de máximo privilegio a ataques de fuerza bruta o compromiso inmediato sin trazabilidad individual.

* **Justificación breve:** Dado que el administrador opera exclusivamente por SSH, exigir autenticación previa con un usuario nominal sin privilegios antes de escalar protege la integridad del nodo de monitoreo y asegura auditoría individual de sesiones.

* **Condición esperada:** El parámetro efectivo `permitrootlogin` de `sshd` debe estar configurado en `no`.

* **Verificación:**

  ```bash
  sshd -T 2>/dev/null | grep -i '^permitrootlogin '
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** La salida es exactamente `permitrootlogin no`.

  * **`WARN`:** La salida es `permitrootlogin prohibit-password` o `forced-commands-only` (mitiga fuerza bruta por contraseña, pero no bloquea completamente el login directo como exige el perfil).

  * **`FAIL`:** La salida es `permitrootlogin yes`, no existe `sshd` o el comando devuelve error/vacío.

## Ficha 2: `CAT-SSH-02` — Métodos de autenticación seguros en SSH

* **Identificador y nombre:** `CAT-SSH-02` — Restricción de mecanismos de autenticación SSH y rechazo de contraseñas vacías.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Directa en `HachiOS` por exponer el demonio `sshd` en la red para administración remota.

  * **Riesgo:** **Alto.** Mantener habilitada la autenticación por contraseña o teclado interactivo (`PasswordAuthentication` / `KbdInteractiveAuthentication`) deja el único servicio de red expuesto a ataques automatizados de diccionario y credenciales filtradas.

* **Justificación breve:** En un sistema mínimo administrado por SSH, exigir autenticación por clave pública (`PubkeyAuthentication yes`) y deshabilitar contraseñas reduce drásticamente el vector de intrusión remota.

* **Condición esperada:** `PubkeyAuthentication` en `yes`, `PermitEmptyPasswords` en `no`, y `PasswordAuthentication`, `KbdInteractiveAuthentication` y `HostbasedAuthentication` en `no`.

* **Verificación:**

  ```bash
  sshd -T 2>/dev/null | grep -Ei '^(permitemptypasswords|passwordauthentication|pubkeyauthentication|kbdinteractiveauthentication|hostbasedauthentication) '
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** `pubkeyauthentication yes`, `permitemptypasswords no`, `passwordauthentication no`, `kbdinteractiveauthentication no` y `hostbasedauthentication no`.

  * **`WARN`:** `pubkeyauthentication yes` y `permitemptypasswords no`, pero `kbdinteractiveauthentication yes` mientras `passwordauthentication no` (riesgo latente si se habilita PAM/challenge-response).

  * **`FAIL`:** `passwordauthentication yes`, `permitemptypasswords yes`, `hostbasedauthentication yes` o `pubkeyauthentication no`.

## Ficha 3: `CAT-RED-01` — Control de puertos en escucha y superficie de red expuesta

* **Identificador y nombre:** `CAT-RED-01` — Verificación de sockets TCP/UDP en escucha frente a servicios autorizados del perfil.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Crítica para `HachiOS`. Al no existir endpoint HTTP y almacenarse el historial localmente en `/var/lib/monitor/estado.jsonl`, `sshd` (`22/tcp`) es el único servicio autorizado a escuchar hacia la red.

  * **Riesgo:** **Alto.** Puertos adicionales en escucha en interfaces externas (como mDNS `5353/udp` o LLMNR `5355/tcp-udp` de `systemd-resolved`) amplían innecesariamente la superficie de ataque y permiten reconocimiento o suplantación en red local.

* **Justificación breve:** Un sistema minimalista basado en LFS debe exponer exclusivamente el puerto de administración (`22/tcp`); cualquier otro socket accesible desde interfaces externas rompe el principio de mínima exposición.

* **Condición esperada:** Solo debe existir el socket de `sshd` (`22/tcp`) escuchando en interfaces no-loopback (`0.0.0.0`, `*`, `::` o IP física), además de clientes DHCP necesarios (`68/udp` o `546/udp`). Servicios de resolución local (`systemd-resolved`) solo pueden escuchar en `127.0.0.53` / `127.0.0.54`.

* **Verificación:**

  ```bash
  ss -tlnpH
  ss -ulnpH
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** Únicamente `22/tcp` (`sshd`) escucha en interfaces externas (`0.0.0.0`/`::`/IP física) y todos los sockets están asociados a procesos conocidos.

  * **`WARN`:** Existen puertos no contemplados escuchando exclusivamente en interfaz local (`127.0.0.1` o `::1`) sin exposición a la red externa, o procesos sin PID visible por falta de privilegios al ejecutar la auditoría.

  * **`FAIL`:** Hay puertos no autorizados escuchando en `0.0.0.0`, `*`, `::` o en la IP de la interfaz de red (por ejemplo, `5353/udp` o `5355/tcp-udp`), o algún puerto carece de proceso conocido asociado.

## Ficha 4: `CAT-IDN-01` — Exclusividad de UID `0` e integridad de cuentas privilegiadas

* **Identificador y nombre:** `CAT-IDN-01` — Verificación de que `root` es la única cuenta con UID `0`.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Aplica a todo el sistema base de `HachiOS` para garantizar el control de identidad y la separación de privilegios respecto a la cuenta de servicio `monitor` (`UID 999`) y los usuarios consultores.

  * **Riesgo:** **Crítico.** La existencia de una segunda cuenta con UID `0` crea un superusuario encubierto con control total sobre el sistema, el historial de métricas y los registros de auditoría.

* **Justificación breve:** Dado que el recolector de métricas corre bajo una cuenta dedicada sin privilegios (`monitor`) y los operadores consultan el historial sin privilegios administrativos, mantener la unicidad de UID `0` asegura que ningún otro usuario posea capacidades equivalentes a `root`.

* **Condición esperada:** El archivo `/etc/passwd` contiene exactamente una entrada cuyo tercer campo (UID) es `0`, y dicha entrada corresponde al usuario `root`.

* **Verificación:**

  ```bash
  awk -F: '$3 == 0 {print $1}' /etc/passwd
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** La salida consta de una única línea y su valor es exactamente `root`.

  * **`WARN`:** Existen entradas malformadas en `/etc/passwd` que impiden validar correctamente los UID o requieren revisión manual.

  * **`FAIL`:** Aparece más de una cuenta con UID `0`, la única cuenta con UID `0` no se llama `root`, o no existe ninguna cuenta con UID `0`.

## Ficha 5: `CAT-SRV-01` — Minimización de servicios activos y habilitados

* **Identificador y nombre:** `CAT-SRV-01` — Correspondencia entre unidades `systemd` activas/habilitadas y el perfil funcional de `HachiOS`.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Esencial en `HachiOS`, diseñado bajo un enfoque de sistema mínimo para operar en 2 vCPU y 2 GB de RAM sin sobrecarga.

  * **Riesgo:** **Medio / Alto.** Demonios y unidades innecesarias habilitados por defecto (`systemd-sysext`, `systemd-confext`, `systemd-userdb-load-credentials`) consumen recursos y agregan vectores de ataque locales o IPC innecesarios.

* **Justificación breve:** En una distribución LFS construida a medida, cada unidad habilitada debe responder directamente al arranque, red, registro o al servicio `monitor.service`; eliminar unidades superfluas preserva recursos y reduce la superficie de ataque.

* **Condición esperada:** El target por defecto es `multi-user.target` (sin entorno gráfico) y todas las unidades `.service` en ejecución o habilitadas pertenecen a la lista blanca aprobada para el perfil (`monitor.service`, `sshd.service`, `systemd-journald`, `systemd-networkd`, `systemd-resolved`, `systemd-timesyncd`, `systemd-logind`, `systemd-udevd`, `systemd-oomd`, `dbus.service`, `getty@`).

* **Verificación:**

  ```bash
  systemctl get-default
  systemctl list-units --type=service --state=running --no-legend --no-pager
  systemctl list-unit-files --type=service --state=enabled --no-legend --no-pager
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** `multi-user.target` activo y el 100 % de los servicios corriendo y habilitados están dentro de la lista blanca del perfil (incluido `monitor.service` activo).

  * **`WARN`:** Todos los servicios en ejecución (`running`) están autorizados, pero existen unidades `enabled` auxiliares o `oneshot` no críticas fuera de la lista blanca sin llegar a correr como demonios residentes.

  * **`FAIL`:** El target por defecto es `graphical.target`, `monitor.service` no está activo/habilitado, o existen demonios activos/habilitados injustificados (como `systemd-sysext.service` o `systemd-confext.service`).

## Ficha 6: `CAT-LOG-01` — Persistencia del Journal y disponibilidad de alertas históricas

* **Identificador y nombre:** `CAT-LOG-01` — Verificación de almacenamiento persistente de `systemd-journald` entre reinicios.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Directamente vinculada al propósito funcional de `HachiOS`, que registra en el `journal` las alertas (`ALERTA`) cuando se supera un umbral de CPU, memoria, disco o estado de servicios.

  * **Riesgo:** **Medio / Alto.** Si el journal opera solo en memoria (`/run/log/journal`), cualquier reinicio o caída del servidor borra las alertas generadas y los registros de acceso SSH, impidiendo el análisis post-incidente.

* **Justificación breve:** Como `HachiOS` utiliza `journald` como mecanismo principal de registro de alertas de umbral y auditoría de acceso, garantizar su escritura persistente en disco es indispensable para la trazabilidad operativa.

* **Condición esperada:** Existe el directorio `/var/log/journal` con permisos/grupo `systemd-journal`, la configuración efectiva de `Storage` en `journald.conf` es `persistent` (o `auto` con `/var/log/journal` presente), y `journalctl --list-boots` conserva historial de arranques previos.

* **Verificación:**

  ```bash
  ls -ld /var/log/journal 2>/dev/null
  systemd-analyze cat-config systemd/journald.conf | grep -E '^\s*Storage='
  journalctl --list-boots --no-pager
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** Existe `/var/log/journal`, `Storage` efectivo es `persistent` (o `auto` con almacenamiento activo en `/var/log/journal`) y `journalctl` lee correctamente los registros persistentes sin errores de corrupción.

  * **`WARN`:** Existe `/var/log/journal` y funciona por defecto (`auto`), pero `Storage=persistent` no está explicitado en `/etc/systemd/journald.conf` (depende de que el directorio no sea borrado).

  * **`FAIL`:** No existe `/var/log/journal`, los logs residen únicamente en `/run/log/journal` (volátil), o `Storage` está configurado en `volatile` o `none`.

## Ficha 7: `PROP-MON-01` — Ejecución con mínimo privilegio y aislamiento de `monitor.service`

* **Identificador y nombre:** `PROP-MON-01` — Ejecución sin privilegios y endurecimiento de `monitor.service`.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Específico para `HachiOS` (unidad `/etc/systemd/system/monitor.service`, script `/usr/local/lib/monitor/monitor.py` y usuario de servicio `monitor`).

  * **Riesgo:** **Alto.** El servicio de monitoreo lee métricas del sistema y estado de unidades de `systemd`, escribe en `/var/lib/monitor/estado.jsonl` y emite alertas en el journal. Si corre como `root` o sin directivas de contención en `systemd`, cualquier fallo o manipulación en el script comprometería todo el sistema.

* **Justificación breve:** El núcleo funcional de `HachiOS` es un demonio continuo en Python (`monitor.service`) que recolecta métricas del host. Garantizar que corra bajo el usuario dedicado `monitor` (con shell `/usr/sbin/nologin` y contraseña bloqueada) y con directivas de aislamiento de `systemd` cumple el principio de mínimo privilegio.

* **Condición esperada:**
  1. `monitor.service` está activo (`active`) y habilitado (`enabled`).
  2. El proceso se ejecuta bajo `User=monitor` (nunca `root`) y el usuario/grupo `monitor` resuelve correctamente en NSS (`/etc/passwd` y `/etc/group`).
  3. La unidad define directivas de aislamiento (`NoNewPrivileges=yes`, `ProtectSystem=strict` o `full`, `ProtectHome=yes`) y su script/configuración (`monitor.py`, `/etc/monitor/config.json`) no son modificables por usuarios sin privilegios.

* **Verificación:**

  ```bash
  systemctl is-enabled monitor.service
  systemctl is-active monitor.service
  systemctl show monitor.service -p User -p Group -p MainPID -p NoNewPrivileges -p ProtectSystem -p ProtectHome
  ps -o user=,group=,pid=,comm= -p "$(systemctl show -p MainPID --value monitor.service)"
  stat -c '%n %U:%G %a' /usr/local/lib/monitor/monitor.py /etc/monitor/config.json /etc/systemd/system/monitor.service
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** `monitor.service` está `active` y `enabled`, corre bajo `User=monitor` (distinto de `root`, resolviendo por nombre y no como `UNKNOWN`), tiene `NoNewPrivileges=yes`, `ProtectSystem` (`full` o `strict`) y `ProtectHome=yes`, y sus archivos de código/configuración pertenecen a `root:root` sin escritura global.

  * **`WARN`:** `monitor.service` corre como usuario no privilegiado (`UID != 0`) y está activo, pero carece de directivas de aislamiento en la unidad (`NoNewPrivileges=no`, `ProtectSystem=no`, `ProtectHome=no`) o el UID/GID no resuelve a nombre de usuario.

  * **`FAIL`:** `monitor.service` corre como `root` (`User=root` o vacío), no está activo/habilitado, o su ejecutable/configuración tiene permisos de escritura para usuarios no privilegiados.

## Ficha 8: `PROP-MON-02` — Integridad y lectura controlada del archivo de historial de métricas

* **Identificador y nombre:** `PROP-MON-02` — Protección, integridad y acceso de solo lectura de `/var/lib/monitor/estado.jsonl`.

* **Aplicabilidad y riesgo:**

  * **Aplicabilidad:** Específico para `HachiOS` (archivo de historial `/var/lib/monitor/estado.jsonl` y directorio `/var/lib/monitor`).

  * **Riesgo:** **Medio / Alto.** La definición de `HachiOS` establece que el historial se guarda en un archivo y que lo consulta quien necesite leerlo, **sin permiso de modificarlo**. Si el archivo o su directorio permiten escritura a usuarios no autorizados (`666`/`777`), se compromete la integridad de las métricas; por el contrario, si el directorio bloquea la travesía (`750` sin pertenencia de grupo), los operadores autorizados no pueden consultarlo.

* **Justificación breve:** Este control verifica tanto la integridad (solo `monitor` o `root` pueden escribir/alterar el historial) como la disponibilidad operativa del perfil (un usuario consultor sin privilegios puede leer `/var/lib/monitor/estado.jsonl` pero tiene bloqueada la escritura).

* **Condición esperada:**
  1. `/var/lib/monitor/estado.jsonl` existe, contiene registros JSON válidos y recibe actualizaciones recientes mientras `monitor.service` está activo.
  2. El propietario y grupo del archivo y de `/var/lib/monitor` resuelven correctamente (`monitor:monitor` o `monitor:<grupo_lectores>`), sin permisos de escritura global (`find ... -perm -0002` vacío).
  3. Un usuario consultor autorizado tiene permiso efectivo de lectura (`test -r`) sobre `/var/lib/monitor/estado.jsonl`, pero tiene denegado el permiso de escritura (`! test -w`) tanto sobre el archivo como sobre `/var/lib/monitor`.

* **Verificación:**

  ```bash
  RUTA_HISTORIAL="/var/lib/monitor/estado.jsonl"
  stat -c '%n %U:%G %a' "$RUTA_HISTORIAL" "$(dirname "$RUTA_HISTORIAL")"
  find "$(dirname "$RUTA_HISTORIAL")" -maxdepth 1 -perm -0002
  wc -l "$RUTA_HISTORIAL"
  tail -n 3 "$RUTA_HISTORIAL"
  ```

* **Reglas de evaluación (`PASS` / `FAIL` / `WARN`):**

  * **`PASS`:** El archivo existe con registros activos, pertenece a `monitor` (con nombre resuelto), no existen archivos/directorios con `o+w`, el usuario consultor tiene acceso efectivo de lectura (`LECTURA: OK`) y tiene bloqueada la escritura (`ESCRITURA: BLOQUEADA`).

  * **`WARN`:** La escritura no autorizada está bloqueada (`ESCRITURA: BLOQUEADA` y sin `o+w`), pero el directorio `/var/lib/monitor` (`750`) impide la lectura al usuario consultor (`LECTURA: DENEGADA`), el propietario aparece como `UNKNOWN:UNKNOWN`, o el archivo está vacío/sin actualizaciones recientes.

  * **`FAIL`:** El archivo de historial no existe, el archivo o `/var/lib/monitor` tienen permisos de escritura para `otros` (`o+w`), o un usuario consultor sin privilegios posee permiso efectivo de escritura (`ESCRITURA: PERMITIDA`) sobre el historial o su directorio.