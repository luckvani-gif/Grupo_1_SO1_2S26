cat > /root/verificar-herramientas-lfs.sh <<'FIN_SCRIPT'
#!/bin/bash
# verificar-herramientas-lfs.sh
# Verifica que los paquetes del capitulo 8 de LFS (systemd) esten instalados
# con la version esperada. Ejecutar DENTRO del chroot, como root.
# Solo lee: no modifica el sistema (usa un directorio temporal en /tmp).

VERDE=$'\e[32m'; ROJO=$'\e[31m'; FIN=$'\e[0m'
TOTAL=0; OK=0; FALLAS=()

# chk "Nombre" "texto esperado en la salida" "comando"
# Cada comando corre sin entrada estandar y con limite de 10 s para no colgarse.
chk() {
    local nombre="$1" esperado="$2" cmd="$3" salida
    TOTAL=$((TOTAL+1))
    salida=$(timeout 10 bash -c "$cmd" </dev/null 2>&1 | head -n 6)
    if grep -qiF -- "$esperado" <<< "$salida"; then
        OK=$((OK+1))
        printf '%s[ OK ]%s %-24s %s\n' "$VERDE" "$FIN" "$nombre" "$esperado"
    else
        FALLAS+=("$nombre")
        printf '%s[FALLA]%s %-24s esperado "%s" | obtenido: %s\n' \
            "$ROJO" "$FIN" "$nombre" "$esperado" "$(head -n1 <<< "$salida")"
    fi
}

# chk_arch "Nombre" archivo1 archivo2 ...   (solo comprueba que existan)
chk_arch() {
    local nombre="$1" f; shift
    local faltan=()
    TOTAL=$((TOTAL+1))
    for f in "$@"; do [ -e "$f" ] || faltan+=("$f"); done
    if [ ${#faltan[@]} -eq 0 ]; then
        OK=$((OK+1))
        printf '%s[ OK ]%s %-24s archivos presentes\n' "$VERDE" "$FIN" "$nombre"
    else
        FALLAS+=("$nombre")
        printf '%s[FALLA]%s %-24s faltan: %s\n' "$ROJO" "$FIN" "$nombre" "${faltan[*]}"
    fi
}

# chk_pip "modulo_pip" "version"
chk_pip() {
    chk "$1" "$1==$2" "pip3 list --format=freeze 2>/dev/null | grep -i '^$1=='"
}

echo "== Verificacion de paquetes del capitulo 8 =="
[ "$(id -u)" -eq 0 ] || echo "Aviso: se recomienda ejecutar como root."

# Directorio temporal para pruebas de compilacion
T=$(mktemp -d /tmp/verif-lfs.XXXXXX)
trap 'rm -rf "$T"' EXIT

# Programa de prueba para GMP, MPFR y MPC
cat > "$T/v.c" <<'EOF'
#include <stdio.h>
#include <gmp.h>
#include <mpfr.h>
#include <mpc.h>
int main(void) {
    printf("GMP %s\nMPFR %s\nMPC %s\n", gmp_version, mpfr_get_version(), mpc_get_version());
    return 0;
}
EOF
gcc "$T/v.c" -o "$T/v" -lmpc -lmpfr -lgmp 2>/dev/null
echo 'int main(){}' > "$T/dummy.c"
cc "$T/dummy.c" -o "$T/a.out" 2>/dev/null

echo; echo "-- Bibliotecas y compresion --"
chk_arch "Man-pages 6.18"   /usr/share/man/man2/open.2 /usr/share/man/man3/printf.3
chk_arch "Iana-Etc 20260805" /etc/protocols /etc/services
chk "Glibc 2.44"       "2.44"        "ldd --version"
chk "Zlib 1.3.2"       "1.3.2"       "pkgconf --modversion zlib"
chk "Bzip2 1.0.8"      "1.0.8"       "bzip2 --help"
chk "Xz 5.8.3"         "5.8.3"       "xz --version"
chk "Lz4 1.10.0"       "1.10.0"      "lz4 --version"
chk "Zstd 1.5.7"       "1.5.7"       "zstd --version"
chk "File 5.48"        "5.48"        "file --version"
chk "Readline 8.3"     "8.3"         "pkgconf --modversion readline"
chk "Pcre2 10.47"      "10.47"       "pcre2-config --version"
chk "M4 1.4.21"        "1.4.21"      "m4 --version"
chk "Bc 7.0.3"         "7.0.3"       "bc --version"
chk "Flex 2.6.4"       "2.6.4"       "flex --version"
chk "Tcl 8.6.18"       "8.6.18"      "echo 'puts [info patchlevel]' | tclsh"
chk "Expect 5.45.4"    "5.45.4"      "expect -v"
chk "DejaGNU 1.6.3"    "1.6.3"       "runtest --version"
chk "Ninja 1.13.2"     "1.13.2"      "ninja --version"
chk "Pkgconf 3.0.5"    "3.0.5"       "pkgconf --version"

echo; echo "-- Toolchain y herramientas base --"
chk "Binutils 2.47"    "2.47"        "ld --version"
chk "GMP 6.3.0"        "GMP 6.3.0"   "$T/v"
chk "MPFR 4.2.2"       "MPFR 4.2.2"  "$T/v"
chk "MPC 1.4.1"        "MPC 1.4.1"   "$T/v"
chk "Attr 2.6.0"       "2.6.0"       "getfattr --version"
chk "Acl 2.4.0"        "2.4.0"       "getfacl --version"
chk "Libcap 2.78"      "2.78"        "pkgconf --modversion libcap"
chk "Libxcrypt 4.5.2"  "4.5.2"       "pkgconf --modversion libxcrypt"
chk_arch "Shadow 4.20.2" /usr/bin/passwd /usr/sbin/useradd /usr/sbin/groupadd /etc/login.defs
chk "Gawk 5.4.1"       "5.4.1"       "gawk --version"
chk "GCC 16.2.0"       "16.2.0"      "gcc --version"
chk "G++ 16.2.0"       "16.2.0"      "g++ --version"
chk "GCC: enlazador dinamico" "/lib64/ld-linux-x86-64.so.2" "readelf -l $T/a.out | grep 'program interpreter'"
chk "Ncurses 6.6"      "6.6"         "ncursesw6-config --version"
chk "Sed 4.10"         "4.10"        "sed --version"
chk "Psmisc 23.7"      "23.7"        "killall --version"
chk "Gettext 1.0"      "1.0"         "gettext --version"
chk "Bison 3.8.2"      "3.8.2"       "bison --version"
chk "Grep 3.12"        "3.12"        "grep --version"
chk "Bash 5.3"         "5.3"         "bash --version"
chk "Libtool 2.6.2"    "2.6.2"       "libtool --version"
chk "GDBM 1.26"        "1.26"        "gdbmtool --version"
chk "Gperf 3.3"        "3.3"         "gperf --version"
chk "Expat 2.8.3"      "2.8.3"       "pkgconf --modversion expat"
chk "Inetutils 2.8"    "2.8"         "hostname --version"
chk "Less 704"         "less 704"    "less --version"
chk "Perl 5.44.0"      "v5.44.0"     "perl -v"
chk "Autoconf 2.73"    "2.73"        "autoconf --version"
chk "Automake 1.18.1"  "1.18.1"      "automake --version"
chk "OpenSSL 4.0.1"    "4.0.1"       "openssl version"
chk "Libelf 0.195"     "0.195"       "pkgconf --modversion libelf"
chk "Libffi 3.8.0"     "3.8.0"       "pkgconf --modversion libffi"
chk "Sqlite 3.53.4"    "3.53.4"      "pkgconf --modversion sqlite3"
chk "mpdecimal 4.0.1"  "4.0.1"       "pkgconf --modversion libmpdec"

echo; echo "-- Python y modulos --"
chk "Python 3.14.7"    "3.14.7"      "python3 --version"
chk_pip flit_core 4.0.2
chk_pip packaging 26.3
chk_pip wheel 0.48.0
chk_pip setuptools 84.0.0
chk "Meson 1.12.0"     "1.12.0"      "meson --version"
chk_pip MarkupSafe 3.0.3
chk_pip Jinja2 3.1.6

echo; echo "-- Sistema final --"
chk "Kmod 34.2"        "34.2"        "kmod --version"
chk "Coreutils 9.11"   "9.11"        "ls --version"
chk "Diffutils 3.12"   "3.12"        "diff --version"
chk "Findutils 4.11.0" "4.11.0"      "find --version"
chk "Groff 1.24.1"     "1.24.1"      "groff --version"
chk "GRUB 2.14"        "2.14"        "grub-install --version"
chk "Gzip 1.14"        "1.14"        "gzip --version"
chk "IPRoute2 7.1.0"   "7.1.0"       "ip -V"
chk "Kbd 2.10.0"       "2.10.0"      "loadkeys --version"
chk "Libpipeline 1.5.8" "1.5.8"      "pkgconf --modversion libpipeline"
chk "Make 4.4.1"       "4.4.1"       "make --version"
chk "Patch 2.8"        "2.8"         "patch --version"
chk "Tar 1.35"         "1.35"        "tar --version"
chk "Texinfo 7.3"      "7.3"         "makeinfo --version"
chk "Vim 9.2.1025"     "1-1025"      "vim --version"
chk "Systemd 261.2"    "261"         "systemctl --version"
chk "D-Bus 1.16.2"     "1.16.2"      "dbus-daemon --version"
chk "Man-DB 2.13.1"    "2.13.1"      "man --version"
chk "Procps-ng 4.0.7"  "4.0.7"       "ps --version"
chk "Util-linux 2.42.2" "2.42.2"     "mount --version"
chk "E2fsprogs 1.47.4" "1.47.4"      "mke2fs -V"

echo
echo "== Resumen: $OK de $TOTAL comprobaciones correctas =="
if [ ${#FALLAS[@]} -gt 0 ]; then
    echo "${ROJO}Con problemas (${#FALLAS[@]}):${FIN} ${FALLAS[*]}"
    exit 1
fi
echo "${VERDE}Todo correcto.${FIN}"
FIN_SCRIPT