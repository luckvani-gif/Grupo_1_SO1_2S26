
Comparación de la auditoría: antes y después del hardening
Herramienta: hachios_audit v1.0. Auditoría inicial: 07/12/2026. Auditoría final: 10/12/2026
Evidencias: evidencias/parte2/ (inicial-v1.txt y auditoria-final/).

| Control     | Inicial | Final | Medida aplicada                                                                                             |
| ----------- | ------- | ----- | ----------------------------------------------------------------------------------------------------------- |
| CAT-SSH-01  | PASS    | PASS  | Sin cambios (PermitRootLogin no ya estaba)                                                                  |
| CAT-SSH-02  | FAIL    | PASS  | PasswordAuthentication y KbdInteractiveAuthentication en no; solo clave pública                             |
| CAT-RED-01  | FAIL    | PASS  | LLMNR y mDNS apagados en systemd-resolved; puertos 5353 y 5355 cerrados                                     |
| CAT-IDN-01  | PASS    | PASS  | Sin cambios; se eliminaron las cuentas de prueba                                                            |
| CAT-SRV-01  | FAIL    | PASS  | Se enmascararon sysext, confext, userdb-load-credentials, factory-reset, machines.target y remote-fs.target |
| CAT-LOG-01  | PASS    | PASS  | Storage=persistent declarado de forma explícita                                                             |
| PROP-MON-01 | WARN    | PASS  | monitor.service con aislamiento (exposición de systemd-analyze: 9.0 UNSAFE a 3.5 OK)                        |
| PROP-MON-02 | WARN    | PASS  | /var/lib/monitor de modo 750 a 755 para que admin pueda leer el historial                                   |

Resumen: PASS 3 a 8, WARN 2 a 0, FAIL 3 a 0 (8 controles).