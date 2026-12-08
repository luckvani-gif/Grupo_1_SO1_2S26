#!/usr/bin/env python3
"""
Herramienta de Auditoría de Seguridad y Cumplimiento - HachiOS
Evalúa los 8 controles definidos (6 del catálogo + 2 propios del perfil monitor)
y genera reportes en consola, JSON y Markdown.
"""

import argparse
import datetime
import json
import os
import pwd
import shlex
import stat
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Tuple

TOOL_VERSION = "1.0"


def run_cmd(cmd: List[str]) -> Tuple[int, str, str]:
    """Ejecuta un comando del sistema de forma segura sin shell."""
    try:
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            timeout=10,
        )
        return proc.returncode, proc.stdout.strip(), proc.stderr.strip()
    except FileNotFoundError:
        return 127, "", f"Comando no encontrado: {cmd[0]}"
    except subprocess.TimeoutExpired:
        return 124, "", f"Timeout ejecutando: {' '.join(cmd)}"
    except Exception as exc:
        return 1, "", str(exc)


def parse_sshd_config() -> Tuple[bool, Dict[str, str], str]:
    """Obtiene la configuración efectiva de sshd mediante sshd -T."""
    rc, out, err = run_cmd(["sshd", "-T"])
    if rc == 127:
        rc, out, err = run_cmd(["/usr/sbin/sshd", "-T"])
    if rc != 0:
        return False, {}, err or "Error ejecutando sshd -T"
    cfg = {}
    for line in out.splitlines():
        parts = line.strip().split(None, 1)
        if len(parts) == 2:
            cfg[parts[0].lower()] = parts[1].strip()
    return True, cfg, ""


# ---------------------------------------------------------------------------
# Controles del Catálogo (CAT-*)
# ---------------------------------------------------------------------------

def check_cat_ssh_01() -> Dict:
    """CAT-SSH-01: La configuración efectiva de SSH impide login directo de root."""
    ctrl_id = "CAT-SSH-01"
    name = "Bloqueo de login directo de root por SSH"
    ok, cfg, err = parse_sshd_config()
    if not ok:
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"No se pudo evaluar sshd -T: {err}",
            "detalle": "Verifique que el binario sshd esté instalado y que el script se ejecute como root.",
        }

    val = cfg.get("permitrootlogin", "desconocido").lower()
    evidencia = f"sshd -T -> permitrootlogin = {val}"
    if val == "no":
        estado = "PASS"
        detalle = "El inicio de sesión directo de root por SSH está deshabilitado."
    elif val in ("prohibit-password", "without-password", "forced-commands-only"):
        estado = "WARN"
        detalle = f"PermitRootLogin está en '{val}'; se recomienda 'no' estricto."
    else:
        estado = "FAIL"
        detalle = f"PermitRootLogin está en '{val}', permitiendo acceso directo de root."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_cat_ssh_02() -> Dict:
    """CAT-SSH-02: SSH usa mecanismos autorizados (solo clave pública) y rechaza contraseñas."""
    ctrl_id = "CAT-SSH-02"
    name = "Autenticación SSH basada exclusivamente en clave pública"
    ok, cfg, err = parse_sshd_config()
    if not ok:
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"No se pudo evaluar sshd -T: {err}",
            "detalle": "No fue posible obtener la configuración efectiva de SSH.",
        }

    pubkey = cfg.get("pubkeyauthentication", "").lower()
    passwd = cfg.get("passwordauthentication", "").lower()
    kbd = cfg.get("kbdinteractiveauthentication", cfg.get("challengeresponseauthentication", "")).lower()
    empty = cfg.get("permitemptypasswords", "").lower()
    hostbased = cfg.get("hostbasedauthentication", "").lower()

    evidencia = (
        f"PubkeyAuthentication={pubkey}, PasswordAuthentication={passwd}, "
        f"KbdInteractiveAuthentication={kbd}, PermitEmptyPasswords={empty}, "
        f"HostbasedAuthentication={hostbased}"
    )

    if empty == "yes" or hostbased == "yes" or pubkey != "yes":
        estado = "FAIL"
        detalle = "Configuración insegura en métodos de autenticación SSH."
    elif passwd == "no" and kbd == "no":
        estado = "PASS"
        detalle = "Solo se permite autenticación mediante clave pública; contraseñas deshabilitadas."
    elif passwd == "no" and kbd == "yes":
        estado = "WARN"
        detalle = "PasswordAuthentication está en 'no', pero KbdInteractiveAuthentication sigue en 'yes'."
    else:
        estado = "FAIL"
        detalle = "PasswordAuthentication está habilitado ('yes'), exponiendo SSH a fuerza bruta."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_cat_red_01(allowed_ports: List[int]) -> Dict:
    """CAT-RED-01: Puertos en escucha coinciden con servicios autorizados."""
    ctrl_id = "CAT-RED-01"
    name = "Puertos en escucha limitados a servicios autorizados"
    listeners = []
    unauthorized = []

    for proto, flag in [("tcp", "-tlnpH"), ("udp", "-ulnpH")]:
        rc, out, err = run_cmd(["ss", flag])
        if rc != 0:
            return {
                "id": ctrl_id,
                "nombre": name,
                "estado": "WARN",
                "evidencia": f"Error ejecutando ss {flag}: {err}",
                "detalle": "No se pudieron listar los sockets en escucha.",
            }
        for line in out.splitlines():
            cols = line.split()
            if len(cols) < 4:
                continue
            local_addr = cols[3]
            proc_info = cols[5] if len(cols) >= 6 else "desconocido"
            # Extraer puerto tras el último ':'
            port_str = local_addr.rsplit(":", 1)[-1]
            try:
                port = int(port_str)
            except ValueError:
                continue

            entry = f"{proto}/{port} ({local_addr}) -> {proc_info}"
            listeners.append(entry)

            # Ignorar loopback estricto 127.0.0.53 / 127.0.0.54 / 127.0.0.1 si no es exposición externa,
            # pero reportar cualquier puerto no autorizado en interfaces de red o wildcard
            is_loopback = local_addr.startswith("127.") or local_addr.startswith("[::1]")
            # Clientes DHCP salientes (udp/68 o udp/546) suelen aparecer en ss -ulnp
            is_dhcp_client = proto == "udp" and port in (68, 546) and "systemd-network" in proc_info

            if port not in allowed_ports and not is_loopback and not is_dhcp_client:
                unauthorized.append(entry)

    evidencia = "; ".join(listeners) if listeners else "Sin sockets detectados"
    if not unauthorized:
        estado = "PASS"
        detalle = f"Todos los puertos expuestos en red coinciden con los autorizados ({allowed_ports})."
    else:
        estado = "FAIL"
        detalle = f"Puertos no autorizados expuestos: {', '.join(unauthorized)}"

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_cat_idn_01() -> Dict:
    """CAT-IDN-01: Solo root tiene UID 0."""
    ctrl_id = "CAT-IDN-01"
    name = "Unicidad de cuenta con privilegios UID 0 (solo root)"
    uid0_users = []
    try:
        with open("/etc/passwd", "r", encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#"):
                    continue
                parts = line.split(":")
                if len(parts) >= 3 and parts[2] == "0":
                    uid0_users.append(parts[0])
    except Exception as exc:
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"Error leyendo /etc/passwd: {exc}",
            "detalle": "No se pudo verificar el archivo /etc/passwd.",
        }

    evidencia = f"Cuentas con UID 0 en /etc/passwd: {', '.join(uid0_users)}"
    if uid0_users == ["root"]:
        estado = "PASS"
        detalle = "Únicamente la cuenta 'root' posee UID 0."
    else:
        estado = "FAIL"
        detalle = f"Se detectaron múltiples cuentas con UID 0: {', '.join(uid0_users)}."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_cat_srv_01() -> Dict:
    """CAT-SRV-01: Unidades activas/habilitadas coinciden con los servicios necesarios."""
    ctrl_id = "CAT-SRV-01"
    name = "Minimización de servicios activos y habilitados"
    unnecessary_patterns = (
        "systemd-sysext",
        "systemd-confext",
        "systemd-userdb-load-credentials",
        "systemd-factory-reset",
        "machines.target",
        "remote-fs.target",
        "cups",
        "avahi",
        "bluetooth",
        "rpcbind",
    )

    rc_run, out_run, err_run = run_cmd(
        ["systemctl", "list-units", "--type=service", "--state=running", "--no-legend", "--no-pager"]
    )
    rc_enb, out_enb, err_enb = run_cmd(
        ["systemctl", "list-unit-files", "--state=enabled", "--no-legend", "--no-pager"]
    )

    if rc_run != 0 or rc_enb != 0:
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"Error consultando systemctl: {err_run or err_enb}",
            "detalle": "No se pudo consultar el estado de las unidades de systemd.",
        }

    running_units = [line.split()[0] for line in out_run.splitlines() if line.strip()]
    enabled_units = [line.split()[0] for line in out_enb.splitlines() if line.strip()]

    flagged = []
    for unit in sorted(set(running_units + enabled_units)):
        if any(unit.startswith(pat) for pat in unnecessary_patterns):
            flagged.append(unit)

    monitor_running = "monitor.service" in running_units
    sshd_running = "sshd.service" in running_units

    evidencia = (
        f"Activos ({len(running_units)}): {', '.join(running_units)} | "
        f"Unidades innecesarias detectadas: {', '.join(flagged) if flagged else 'ninguna'}"
    )

    if not monitor_running or not sshd_running:
        estado = "FAIL"
        detalle = "Falta un servicio esencial del perfil (monitor.service o sshd.service no están en ejecución)."
    elif flagged:
        estado = "FAIL"
        detalle = f"Existen unidades habilitadas/activas sin justificación para HachiOS: {', '.join(flagged)}."
    else:
        estado = "PASS"
        detalle = "Solo están activos y habilitados los servicios esenciales de HachiOS."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_cat_log_01() -> Dict:
    """CAT-LOG-01: Los eventos de journald persisten entre reinicios."""
    ctrl_id = "CAT-LOG-01"
    name = "Persistencia de registros en systemd-journald"
    journal_dir = Path("/var/log/journal")
    dir_exists = journal_dir.is_dir()

    rc_boots, out_boots, err_boots = run_cmd(["journalctl", "--list-boots", "--no-pager"])
    rc_prev, out_prev, _ = run_cmd(["journalctl", "-b", "-1", "-n", "1", "--no-pager"])

    boot_lines = [l for l in out_boots.splitlines() if l.strip()] if rc_boots == 0 else []
    evidencia = (
        f"/var/log/journal existe={dir_exists}, arranques_registrados={len(boot_lines)}, "
        f"consulta_arranque_anterior={'OK' if rc_prev == 0 and out_prev else 'SIN_DATOS'}"
    )

    if not dir_exists or rc_boots != 0 or len(boot_lines) == 0:
        estado = "FAIL"
        detalle = "El almacenamiento persistente de journald no está configurado o no conserva arranques."
    elif len(boot_lines) == 1 or rc_prev != 0:
        estado = "WARN"
        detalle = "Existe /var/log/journal, pero aún no hay registros de un arranque previo para validar persistencia tras reinicio."
    else:
        estado = "PASS"
        detalle = f"Journal persistente operativo con {len(boot_lines)} arranques registrados."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


# ---------------------------------------------------------------------------
# Controles Propios de HachiOS (PROP-MON-*)
# ---------------------------------------------------------------------------

def check_prop_mon_01() -> Dict:
    """PROP-MON-01: Ejecución con mínimo privilegio y aislamiento de monitor.service."""
    ctrl_id = "PROP-MON-01"
    name = "Ejecución sin privilegios y aislamiento de monitor.service"

    rc_act, active_state, _ = run_cmd(["systemctl", "is-active", "monitor.service"])
    rc_enb, enabled_state, _ = run_cmd(["systemctl", "is-enabled", "monitor.service"])
    rc_show, show_out, err_show = run_cmd(
        [
            "systemctl",
            "show",
            "monitor.service",
            "-p", "User",
            "-p", "Group",
            "-p", "MainPID",
            "-p", "NoNewPrivileges",
            "-p", "ProtectSystem",
            "-p", "ProtectHome",
        ]
    )

    if rc_show != 0:
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"Error consultando monitor.service: {err_show}",
            "detalle": "No se pudo inspeccionar la unidad monitor.service.",
        }

    props = {}
    for line in show_out.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            props[k] = v.strip()

    user = props.get("User", "")
    no_new_priv = props.get("NoNewPrivileges", "no")
    protect_sys = props.get("ProtectSystem", "no")
    protect_home = props.get("ProtectHome", "no")
    main_pid = props.get("MainPID", "0")

    # Verificar permisos del script del monitor
    script_path = Path("/usr/local/lib/monitor/monitor.py")
    script_unsafe = False
    script_info = "no encontrado"
    if script_path.exists():
        st = script_path.stat()
        mode = stat.S_IMODE(st.st_mode)
        script_unsafe = bool(mode & (stat.S_IWGRP | stat.S_IWOTH)) or st.st_uid != 0
        script_info = f"uid={st.st_uid} modo={oct(mode)}"

    evidencia = (
        f"active={active_state}, enabled={enabled_state}, User={user or 'root(default)'}, "
        f"MainPID={main_pid}, NoNewPrivileges={no_new_priv}, ProtectSystem={protect_sys}, "
        f"ProtectHome={protect_home}, script({script_info})"
    )

    if active_state != "active" or user in ("", "root", "0") or script_unsafe:
        estado = "FAIL"
        detalle = "monitor.service está inactivo, corre como root, o su ejecutable no es de root / es escribible por grupo u otros."
    elif (
        no_new_priv == "yes"
        and protect_sys in ("yes", "full", "strict")
        and protect_home in ("yes", "read-only", "tmpfs")
        and enabled_state == "enabled"
    ):
        estado = "PASS"
        detalle = "monitor.service corre como usuario sin privilegios y cuenta con directivas de aislamiento."
    else:
        estado = "WARN"
        detalle = f"monitor.service corre como usuario no privilegiado ('{user}'), pero carece de directivas de aislamiento en systemd (o no está habilitado)."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


def check_prop_mon_02(history_path_str: str, reader_user: str = "") -> Dict:
    """PROP-MON-02: Protección e integridad del archivo de historial de métricas."""
    ctrl_id = "PROP-MON-02"
    name = "Integridad y control de acceso de solo lectura del historial de métricas"

    hist_path = Path(history_path_str)
    parent_dir = hist_path.parent

    if not hist_path.exists() or not parent_dir.exists():
        return {
            "id": ctrl_id,
            "nombre": name,
            "estado": "WARN",
            "evidencia": f"Ruta no encontrada: {hist_path}",
            "detalle": "El archivo de historial de métricas o su directorio contenedor no existen.",
        }

    st_file = hist_path.stat()
    st_dir = parent_dir.stat()
    mode_file = stat.S_IMODE(st_file.st_mode)
    mode_dir = stat.S_IMODE(st_dir.st_mode)

    world_writable = bool(mode_file & (stat.S_IWGRP | stat.S_IWOTH)) or bool(mode_dir & (stat.S_IWGRP | stat.S_IWOTH))
    size_bytes = st_file.st_size

    # Validar contenido JSONL en la última línea
    last_line_valid = False
    line_count = 0
    try:
        with open(hist_path, "r", encoding="utf-8") as fh:
            last_line = ""
            for line in fh:
                if line.strip():
                    line_count += 1
                    last_line = line.strip()
            if last_line:
                data = json.loads(last_line)
                required_keys = {"fecha", "cpu", "memoria", "disco", "servicios"}
                last_line_valid = required_keys.issubset(set(data.keys()))
    except Exception:
        last_line_valid = False

    # Evaluar acceso de lectura/escritura si se indicó usuario lector o si hay usuario estándar
    reader_note = "no evaluado (sin usuario lector especificado)"
    reader_can_write = False
    reader_can_read = True

    if reader_user and os.geteuid() != 0:
        reader_note = "no evaluado (se requiere root para probar acceso como otro usuario)"
    elif reader_user:
        try:
            pw = pwd.getpwnam(reader_user)
            rc_r, _, _ = run_cmd(["su", "-s", "/bin/sh", "-c", f"test -r {shlex.quote(str(hist_path))}", reader_user])
            rc_w, _, _ = run_cmd(["su", "-s", "/bin/sh", "-c", f"test -w {shlex.quote(str(hist_path))}", reader_user])
            reader_can_read = rc_r == 0
            reader_can_write = rc_w == 0
            reader_note = f"usuario='{reader_user}' (uid={pw.pw_uid}): lectura={'OK' if reader_can_read else 'DENEGADA'}, escritura={'PERMITIDA' if reader_can_write else 'BLOQUEADA'}"
        except KeyError:
            reader_note = f"usuario lector '{reader_user}' no existe en el sistema"

    evidencia = (
        f"archivo={hist_path} (uid={st_file.st_uid}, gid={st_file.st_gid}, modo={oct(mode_file)}, "
        f"lineas={line_count}, formato_jsonl={'OK' if last_line_valid else 'INVALIDO'}), "
        f"dir={parent_dir} (modo={oct(mode_dir)}), {reader_note}"
    )

    if world_writable or reader_can_write:
        estado = "FAIL"
        detalle = "El archivo de historial o su directorio permiten escritura no autorizada."
    elif line_count == 0 or not last_line_valid:
        estado = "WARN"
        detalle = "Los permisos bloquean escritura externa, pero el archivo está vacío o no tiene registros JSONL válidos."
    elif reader_user and not reader_can_read:
        estado = "WARN"
        detalle = (
            f"La escritura está bloqueada, pero el usuario lector '{reader_user}' no puede leer el archivo "
            f"debido a los permisos del directorio contenedor ({oct(mode_dir)})."
        )
    else:
        estado = "PASS"
        detalle = "El historial está protegido contra modificación, contiene registros válidos y respeta el acceso de lectura."

    return {
        "id": ctrl_id,
        "nombre": name,
        "estado": estado,
        "evidencia": evidencia,
        "detalle": detalle,
    }


# ---------------------------------------------------------------------------
# Ejecución y Generación de Reportes
# ---------------------------------------------------------------------------

def detect_non_root_user() -> str:
    """Intenta detectar automáticamente un usuario humano (UID >= 1000) si existe."""
    for entry in pwd.getpwall():
        if 1000 <= entry.pw_uid < 60000 and not entry.pw_shell.endswith(("nologin", "false")):
            return entry.pw_name
    return ""


def render_markdown(report: Dict) -> str:
    lines = [
        "# Informe de Auditoría de Seguridad — HachiOS",
        "",
        f"- **Versión de la herramienta:** {report['version_herramienta']}",
        f"- **Fecha de ejecución:** {report['timestamp']}",
        f"- **Host:** {report['hostname']}",
        f"- **Resumen:** {report['resumen']['PASS']} PASS | {report['resumen']['WARN']} WARN | {report['resumen']['FAIL']} FAIL (Total: {report['resumen']['TOTAL']})",
        "",
        "## Resumen de Resultados",
        "",
        "| ID | Control | Estado | Detalle |",
        "| :--- | :--- | :---: | :--- |",
    ]
    for r in report["resultados"]:
        detalle = r['detalle'].replace("|", "\\|")
        lines.append(f"| **{r['id']}** | {r['nombre']} | **{r['estado']}** | {detalle} |")

    lines.extend(["", "## Evidencia Técnica por Control", ""])
    for r in report["resultados"]:
        lines.extend([
            f"### {r['id']} — {r['nombre']} (`{r['estado']}`)",
            f"- **Diagnóstico:** {r['detalle']}",
            f"- **Evidencia recolectada:** `{r['evidencia']}`",
            "",
        ])
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(
        description="Herramienta de auditoría de seguridad para HachiOS (8 controles)."
    )
    parser.add_argument(
        "--history-file",
        default="/var/lib/monitor/estado.jsonl",
        help="Ruta al archivo de historial de métricas (por defecto: /var/lib/monitor/estado.jsonl)",
    )
    parser.add_argument(
        "--reader-user",
        default="",
        help="Usuario no-root para validar acceso de solo lectura al historial (opcional; si se omite, intenta detectar UID >= 1000)",
    )
    parser.add_argument(
        "--allowed-ports",
        default="22",
        help="Puertos autorizados separados por coma (por defecto: 22)",
    )
    parser.add_argument(
        "--output-dir",
        default="/var/log/hachios-audit",
        help="Directorio donde guardar los reportes JSON y Markdown",
    )
    args = parser.parse_args()

    if os.geteuid() != 0:
        print("[AVISO] Ejecute como root: sin root sshd -T, ss -p y la prueba del usuario lector fallan o dan datos incompletos.", file=sys.stderr)

    allowed_ports = [int(p.strip()) for p in args.allowed_ports.split(",") if p.strip().isdigit()]
    reader_user = args.reader_user or detect_non_root_user()

    resultados = [
        check_cat_ssh_01(),
        check_cat_ssh_02(),
        check_cat_red_01(allowed_ports),
        check_cat_idn_01(),
        check_cat_srv_01(),
        check_cat_log_01(),
        check_prop_mon_01(),
        check_prop_mon_02(args.history_file, reader_user),
    ]

    summary = {"PASS": 0, "WARN": 0, "FAIL": 0, "TOTAL": len(resultados)}
    for item in resultados:
        summary[item["estado"]] = summary.get(item["estado"], 0) + 1

    now_utc = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    hostname = os.uname().nodename

    report = {
        "sistema": "HachiOS",
        "version_herramienta": TOOL_VERSION,
        "hostname": hostname,
        "timestamp": now_utc,
        "resumen": summary,
        "resultados": resultados,
    }

    # Salida en consola
    print("=" * 72)
    print(f" AUDITORÍA DE SEGURIDAD - HachiOS ({hostname}) - {now_utc} - hachios_audit v{TOOL_VERSION}")
    print("=" * 72)
    for r in resultados:
        print(f"[{r['estado']:4}] {r['id']:11} | {r['nombre']}")
        print(f"       Detalle  : {r['detalle']}")
        print(f"       Evidencia: {r['evidencia']}")
        print("-" * 72)
    print(
        f"RESUMEN FINAL -> PASS: {summary['PASS']} | WARN: {summary['WARN']} | "
        f"FAIL: {summary['FAIL']} | TOTAL: {summary['TOTAL']}"
    )
    print("=" * 72)

    # Guardar reportes en disco
    out_dir = Path(args.output_dir)
    try:
        out_dir.mkdir(parents=True, exist_ok=True)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%d-%H%M%S")
        json_path = out_dir / f"auditoria-hachios-{stamp}.json"
        md_path = out_dir / f"auditoria-hachios-{stamp}.md"

        json_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
        md_path.write_text(render_markdown(report), encoding="utf-8")
        print(f"Reportes guardados en:\n  - {json_path}\n  - {md_path}")
    except Exception as exc:
        print(f"[AVISO] No se pudieron guardar los archivos de reporte en {out_dir}: {exc}", file=sys.stderr)

    # Código de salida: 0 si no hay FAIL, 2 si existe al menos un FAIL
    sys.exit(2 if summary["FAIL"] > 0 else 0)


if __name__ == "__main__":
    main()
