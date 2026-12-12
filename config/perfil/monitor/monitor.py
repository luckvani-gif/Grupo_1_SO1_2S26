#!/usr/bin/env python3
"""Monitor de hachiOS: mide CPU, memoria, disco y servicios y guarda cada
medicion como una linea JSON (JSONL). Solo usa la biblioteca estandar.

Uso: monitor.py [/etc/monitor/config.json]
"""
import json
import os
import shutil
import signal
import subprocess
import sys
import time

CONFIG = sys.argv[1] if len(sys.argv) > 1 else "/etc/monitor/config.json"

# Valores por defecto: si falta una clave en config.json se usa esta.
DEFECTOS = {
    "intervalo": 30,                          # segundos entre mediciones
    "salida": "/var/lib/monitor/estado.jsonl",
    "servicios": ["sshd"],
    "umbrales": {"cpu": 90, "memoria": 90, "disco": 85},
    "disco_ruta": "/",
    "max_bytes": 5 * 1024 * 1024,             # rota el historial al pasar de 5 MiB
}


def cargar_config(ruta):
    """Lee config.json, completa con los valores por defecto y valida tipos."""
    try:
        with open(ruta, encoding="utf-8") as f:
            usuario = json.load(f)
    except (OSError, ValueError) as exc:
        sys.exit(f"monitor: no se pudo leer la configuracion {ruta}: {exc}")
    if not isinstance(usuario, dict):
        sys.exit(f"monitor: {ruta} debe contener un objeto JSON")

    cfg = dict(DEFECTOS)
    cfg.update(usuario)
    cfg["umbrales"] = {**DEFECTOS["umbrales"], **usuario.get("umbrales", {})}

    if not isinstance(cfg["intervalo"], (int, float)) or cfg["intervalo"] < 1:
        sys.exit("monitor: 'intervalo' debe ser un numero >= 1")
    if not isinstance(cfg["servicios"], list):
        sys.exit("monitor: 'servicios' debe ser una lista")
    if not isinstance(cfg["max_bytes"], int) or cfg["max_bytes"] < 1024:
        sys.exit("monitor: 'max_bytes' debe ser un entero >= 1024")
    return cfg


def leer_cpu():
    """Devuelve (tiempo_total, tiempo_inactivo) de /proc/stat."""
    with open("/proc/stat", encoding="utf-8") as f:
        v = [int(x) for x in f.readline().split()[1:9]]
    return sum(v), v[3] + v[4]  # idle + iowait


def uso_cpu(segundos=1):
    t1, i1 = leer_cpu()
    time.sleep(segundos)
    t2, i2 = leer_cpu()
    return round(100 * (1 - (i2 - i1) / max(t2 - t1, 1)), 1)


def uso_memoria():
    datos = {}
    with open("/proc/meminfo", encoding="utf-8") as f:
        for linea in f:
            if ":" not in linea:
                continue
            clave, valor = linea.split(":", 1)
            partes = valor.split()
            if partes:
                datos[clave] = int(partes[0])
    return round(100 * (1 - datos["MemAvailable"] / datos["MemTotal"]), 1)


def uso_disco(ruta="/"):
    d = shutil.disk_usage(ruta)
    return round(100 * d.used / d.total, 1)


def estado_servicio(nombre):
    """Estado de systemd de una unidad; 'desconocido' si no se puede consultar."""
    try:
        r = subprocess.run(["systemctl", "is-active", nombre],
                           capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        return "desconocido"
    return r.stdout.strip() or "desconocido"


def medir(cfg):
    m = {
        "fecha": time.strftime("%Y-%m-%d %H:%M:%S %Z"),
        "cpu": uso_cpu(),
        "memoria": uso_memoria(),
        "disco": uso_disco(cfg["disco_ruta"]),
        "servicios": {s: estado_servicio(s) for s in cfg["servicios"]},
    }
    alertas = [f"{k} en {m[k]}%" for k in ("cpu", "memoria", "disco")
               if m[k] >= cfg["umbrales"][k]]
    alertas += [f"servicio {s}: {e}" for s, e in m["servicios"].items()
                if e != "active"]
    m["alertas"] = alertas
    return m


def rotar(ruta, max_bytes):
    """Si el historial supera max_bytes lo mueve a <ruta>.1 (guarda 1 copia)."""
    try:
        if os.path.getsize(ruta) > max_bytes:
            os.replace(ruta, ruta + ".1")
    except FileNotFoundError:
        pass


def guardar(m, cfg):
    rotar(cfg["salida"], cfg["max_bytes"])
    with open(cfg["salida"], "a", encoding="utf-8") as f:
        f.write(json.dumps(m) + "\n")


def main():
    # Con SIGTERM (systemctl stop) termina limpio, sin traza de error.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    cfg = cargar_config(CONFIG)
    while True:
        try:
            m = medir(cfg)
            guardar(m, cfg)
            print(f"cpu={m['cpu']}% mem={m['memoria']}% disco={m['disco']}%", flush=True)
            for a in m["alertas"]:
                print(f"ALERTA: {a}", flush=True)
        except Exception as exc:  # un fallo puntual no debe matar el servicio
            print(f"ERROR en la medicion: {exc!r}", file=sys.stderr, flush=True)
        time.sleep(cfg["intervalo"])


if __name__ == "__main__":
    main()
