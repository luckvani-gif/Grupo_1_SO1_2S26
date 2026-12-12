# Sistemas Operativos
## Trabajo Práctico - LFS
### Grupo 1 
**Integrantes:** Mauricio Pecci, Vanessa Ricciardi 
**Libro utilizado:** Linux From Scratch,Version 13.1-systemd, Publicado el 1° de Septiembre de 2026

hachiOS es una distribución mínima de monitoreo construida desde el código fuente con LFS. Un servicio propio (`monitor.service`) mide CPU, memoria, disco y estado de servicios cada 30 segundos, guarda el historial en `/var/lib/monitor/estado.jsonl` y registra alertas en el journal de systemd. Se administra por SSH y tiene una sesión gráfica ligera (X y Fluxbox) para uso local.

Resultado: Sistema LFS que arranca de forma independiente del anfitrión, con systemd como PID 1, SSH como servicio en red y sesión gráfica ligera. Herramienta propia de auditoría (`auditoria/hachios_audit.py`) que automatiza 8 controles (6 del catálogo y 2 propios). Auditoría inicial: 3 PASS, 3 FAIL y 2 WARN. Después del hardening: 8 PASS, 0 FAIL y 0 WARN (también con el kernel actualizado a 7.3.8).

## Estructura del repositorio

| Carpeta o archivo | Contenido |
|---|---|
| `docs/` | Informe técnico y manual técnico (PDF) |
| `diario.md` | Diario de construcción |
| `ia/` | Registro de uso de inteligencia artificial |
| `config/lfs/` | Archivos para el arranque: `.config` del kernel, `grub.cfg`, `fstab`, red y `sshd.service` |
| `config/perfil/` | Diseño de la distribución y componentes principales |
| `config/hardening/` | Medidas de hardening, sus archivos de configuración y la forma de revertirlas |
| `auditoria/` | Código fuente de la herramienta de auditoría |
| `controles/` | Fichas de los 8 controles |
| `informes/` | Comparación de la auditoría inicial y final |
| `pruebas/` | Plan de pruebas, resultados y capturas |
| `evidencias/parte1/` | Evidencias de la construcción de LFS, systemd, SSH, sesión gráfica y recorrido técnico |
| `evidencias/parte2/` y `evidencias/auditoria-inicial/` | Postura inicial, relevamiento del catálogo, especialización y salidas de las auditorías |

## Ejecutar la auditoría

Como root, en hachiOS:

```
python3 /usr/local/lib/hachios/hachios_audit.py --reader-user admin
```

Los informes se guardan en `/var/log/hachios-audit/` (Markdown y JSON). Las instrucciones completas están en el manual técnico.
