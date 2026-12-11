
Registro de uso de Inteligencia Artificial
Fecha: 19/11/2026

- Herramienta: ChatGPT.
- Tarea: Diagnóstico y resolución de problemas de sincronización horaria y certificados SSL durante la descarga de paquetes de Linux From Scratch.
- Propósito: Identificar por qué `wget` rechazaba los certificados SSL de servidores como kernel.org, pypi.org y python.org, impidiendo descargar algunos paquetes necesarios para LFS.
- Verificaciones realizadas:
  1. Se activó el servicio `chronyd` y se ejecutó `chronyc makestep`.
  2. Se verificó la sincronización mediante `chronyc tracking`, obteniendo `Leap status: Normal`.
  3. Se probó la conexión HTTPS con `wget --spider https://www.kernel.org`, obteniendo una respuesta HTTP 200 OK sin errores de certificado.
  4. Se descargaron los 17 paquetes que faltaban.
  5. Se ejecutó `md5sum -c md5sums` para comprobar la integridad de los paquetes y parches. Todos presentaron coincidencias con los valores esperados.

- Modificaciones realizadas por el grupo: Sincronización del reloj del sistema mediante NTP, descarga de los paquetes faltantes y verificación de sus checksums MD5.

Fecha: 19/11/2026

- Herramienta: Claude.
- Tarea: Verificación de la correcta finalización del Capítulo 6 de Linux From Scratch (herramientas temporales mediante compilación cruzada)
- Propósito: Obtener evidencia de que los paquetes del capítulo 6 se configuraron, compilaron e instalaron correctamente en $LFS, y no en el sistema host.
- Modificaciones realizadas por el grupo: Ninguna sobre el sistema LFS; solo se ejecutaron comandos de lectura para recopilar la evidencia y se registraron sus salidas.

Fecha: 28/11/2026

Herramienta: Claude.
Tarea: Verificación del entorno chroot y de la correcta finalización del Capítulo 7 de Linux From Scratch (entrada al chroot y herramientas temporales adicionales).
Propósito: Confirmar que el trabajo se realiza dentro del entorno chroot, como usuario root y con los sistemas de archivos virtuales montados, y obtener evidencia de que todas las secciones del capítulo 7 se completaron antes de iniciar el capítulo 8.
- Verificaciones realizadas:
  1. Se extrajo de cada config.log el comando configure utilizado en los 15 paquetes (m4, ncurses, bash, coreutils, diffutils, file, findutils, gawk, grep, gzip, make, patch, sed, tar, xz). Todos usan --prefix=/usr --host=x86_64-lfs-linux-gnu y las opciones indicadas por el libro.
  Se generó un bloque de comandos de verificación del capítulo 7, que solo muestra la salida en pantalla, y se obtuvo:
7.2: /, /etc, /usr, /usr/bin, /usr/lib y /var pertenecen a root.
7.3: montados /dev, /dev/pts (gid=5, mode=620), /proc, /sys, /run y /dev/shm (nosuid, nodev).
7.5: jerarquía completa de directorios y enlaces bin, lib y sbin hacia usr.
7.6: existencia de /etc/passwd, /etc/group, /etc/hosts, /etc/mtab -> /proc/self/mounts, el usuario tester y los archivos de /var/log con los permisos indicados por el libro.
7.7 a 7.12: gettext 1.0, bison 3.8.2, perl 5.44.0, Python 3.14.7, texinfo 7.3 y util-linux 2.42.2 instalados como ejecutables ELF de 64 bits enlazados con la glibc de LFS.
7.15.1: /tools eliminado, 0 archivos .la, documentación temporal borrada y /sources solo con los tarballs.
Modificaciones realizadas por el grupo: Remontaje de los sistemas de archivos virtuales de la sección 7.3, incluido /dev/shm, y registro de las salidas de verificación del capítulo 7.

Fecha: 03/12/2026

Herramienta: Claude.
- Tarea: Diagnóstico de error desconocido de Systemd y verificación automatizada de los paquetes instalados en el Capítulo 8 de Linux From Scratch.
- Propósito: Verificar si se puede continuar tras haber identificado un fail no documentado en la instalación de systemd, y contar con un script que compruebe que todos los paquetes del capítulo 8 quedaron instalados con la versión esperada, dejando evidencia en el repositorio.
- Verificaciones realizadas:
  1.  Determiné que el fallo SIGABRT en systemd:test-hostname-setup se debe a una aserción o condición de entorno en chroot y no impide continuar con la instalación de systemd 261.2.
  2. Se generó con IA un script (verificar-herramientas-lfs.sh) que compara la versión de cada paquete del capítulo 8 con la esperada. Solo lee el sistema y se ejecuta dentro del chroot.
  3. Al ejecutarlo se comprobó que se quedaba detenido en el paquete Bzip2, porque bzip2 --version esperaba datos por la entrada estándar. Se corrigió ejecutando cada comando con timeout 10 y </dev/null, y usando bzip2 --help.
  4. Se eliminó del script la comprobación del locale es_PY, que marcaba fallo, por no ser un paquete del capítulo 8.
  5. Se ejecutó el script corregido dentro del chroot: todas las comprobaciones resultaron correctas.
Modificaciones realizadas por el grupo: Corrección del script (tiempo límite por comando, uso de bzip2 --help y eliminación de la comprobación del locale), ejecución en el entorno chroot de LFS y registro de la evidencia en el repositorio.

Fecha: 05/12/2026

- Herramienta: Claude
- Tarea: Ayuda para instalación de X y Fluxbox sobre el LFS (BLFS).
- Propósito: Generar scripts para agilizar la descarga por tandas y obtener una sesión gráfica ligera funcionando.
- Verificaciones realizadas: Se comprobó con `startx` que el servidor X inicia, que Fluxbox y xterm se ejecutan, y se midió el consumo de memoria con y sin sesión gráfica.
- Modificaciones realizadas por el grupo: Se personalizó el escritorio con un tema de colores y un fondo de pantalla.

Fecha: 07/12/2026

- Herramienta: Gemini.
- Tarea: Definición de identidad de la distribución HachiOS, selección de controles del catálogo, diseño de controles propios y verificación manual del estado inicial.
- Propósito: Estructurar la especificación técnica del perfil de monitoreo de HachiOS (sin endpoint HTTP, con historial en `/var/lib/monitor/estado.jsonl` y alertas en `journald`), seleccionar 6 controles aplicables del catálogo y crear 2 controles propios (`PROP-MON-01` y `PROP-MON-02`) documentados en fichas técnicas en formato Markdown.
- Verificaciones realizadas:
  1. Se contrastaron los hallazgos reales de `Controles-del-catalogo.md` (`CAT-SSH-01`, `CAT-SSH-02`, `CAT-RED-01`, `CAT-IDN-01`, `CAT-SRV-01` y `CAT-LOG-01`) con el perfil operativo de HachiOS para determinar el baseline inicial (2 `PASS` y 4 `FAIL`).
  2. Se verificó manualmente el estado de `PROP-MON-01` mediante `systemctl show` y `ps`, confirmando que `monitor.service` corre activo bajo el usuario `monitor` (UID `999`), pero sin directivas de aislamiento (`NoNewPrivileges=no`, `ProtectSystem=no`, `ProtectHome=no`), arrojando estado `WARN`.
  3. Se verificó manualmente el estado de `PROP-MON-02` sobre `/var/lib/monitor/estado.jsonl` (modo `644`, 943 registros JSONL válidos) y `/var/lib/monitor` (modo `750`), comprobando que la escritura externa está bloqueada pero la lectura para usuarios fuera del grupo del servicio requiere ajustar permisos de travesía (`WARN`).

Modificaciones realizadas por el grupo: Redacción y actualización del documento de fichas técnicas (`fichas-auditoria-lfs-monitor.md`) con los 8 controles (`CAT-*` y `PROP-MON-*`), y ejecución de comprobaciones manuales de diagnóstico sobre `monitor.service` y `/var/lib/monitor/estado.jsonl`.

- Herramienta: Claude.
- Tarea: Herramienta de auditoría de hachiOS (`auditoria/hachios_audit.py`) y análisis de hardening.
- Propósito: Contar con una herramienta que automatice los 8 controles seleccionados (`CAT-SSH-01`, `CAT-SSH-02`, `CAT-RED-01`, `CAT-IDN-01`, `CAT-SRV-01`, `CAT-LOG-01`, `PROP-MON-01` y `PROP-MON-02`) según las reglas PASS/WARN/FAIL de las fichas, y proponer medidas de hardening para cada hallazgo de la auditoría inicial.
- Verificaciones realizadas:
  1. Se revisó el script enviado por los estudiantes: tenía errores de sintaxis y no contemplaba versiones de OpenSSH sin `kbdinteractiveauthentication`; se corrigieron.
  2. Se probó la lógica de evaluación con casos simulados (16 casos, uno por cada regla de PASS/WARN/FAIL).
  3. Se ejecutó en la VM como root: `python3 hachios_audit.py`. Resultado: PASS 3, WARN 2, FAIL 3; la evidencia está en `evidencias/auditoria-inicial/`.
  4. Se contrastaron los resultados con las verificaciones manuales de `Controles-del-catalogo.md` y de las fichas.
  5. Las medidas de hardening (`config/hardening/medidas-hardening.md`) se aplicarán en la VM por el grupo, tras un snapshot, y se volverá a auditar.
- Modificaciones realizadas por el grupo: Instalación del script en la VM, corrección del usuario de servicio `monitor` y ejecución de la auditoría inicial.

Fecha: 09/12/2026

- Herramienta: Claude.
- Tarea: Ayuda para aplicar el hardening de `config/hardening/` sobre hachiOS y compilar auditd 4.2.1.
- Propósito: Interpretar errores (permisos tras endurecer SSH, cambios de IP, falta de PAM) y resolver la compilación de auditd, que no está en BLFS.
- Verificaciones realizadas:
  1. Cada medida se aplicó con un comando propio y se comprobó con una prueba antes y después (is-enabled, ss, sysctl, nft list ruleset, auditctl -l, sshd -T, intentos de login rechazados).
  2. Se reinició la VM y se confirmó que todo persistía.
  3. Se repitió la auditoría con la herramienta y se comparó con la inicial.
  4. Se creó un usuario temporal para probar los rechazos (su y AllowUsers) y luego se eliminó.
- Modificaciones realizadas por el grupo: Se descartó dejar usuarios de prueba y se corrigieron errores que la IA no había previsto, como el comportamiento de SSH tras el hardening.

Fecha: 10/12/2026

- Herramienta: Claude.
- Tarea: Revisión de las fichas del catálogo.
- Propósito: Detectar inconsistencias entre las fichas y las salidas reales.
- Verificaciones realizadas: Se corrigieron observaciones en las fichas (por ejemplo, RED-02 y KRN-01) y se agregaron las salidas que faltaban.
- Modificaciones realizadas por el grupo: Se redactó y se completó el contenido de las fichas en GitHub con las salidas reales de la VM.



