#!/bin/bash
# Tanda 2 de Xorg (BLFS 13.1): Mesa, servidor X y drivers de entrada.
# Ejecutar como root. Se puede repetir: salta lo hecho.
set -e
cd /sources/xorg
source /etc/profile.d/xorg.sh
export MAKEFLAGS=-j4
mkdir -p hechos registros

meson_pkg() {
    mkdir build
    cd build
    meson setup .. --prefix=$XORG_PREFIX --buildtype=release "$@"
    ninja
    ninja install
}

modulo_python() {
    pip3 wheel -w dist --no-build-isolation --no-deps --no-cache-dir $PWD
    pip3 install --no-index --find-links dist --no-user $1
}

construir() {
    case $1 in
        mako-*)    modulo_python Mako ;;
        pyyaml-*)  modulo_python PyYAML ;;
        libdrm-*)  meson_pkg -D udev=true -D valgrind=disabled ;;
        mesa-*)
            # Reducido para VM: solo drivers svga/softpipe, sin LLVM, Vulkan ni Wayland
            meson_pkg -D platforms=x11 -D gallium-drivers=svga,softpipe \
                -D vulkan-drivers= -D llvm=disabled \
                -D valgrind=disabled -D libunwind=disabled ;;
        libepoxy-*|pixman-*|libxcvt-*|xkeyboard-config-*) meson_pkg ;;
        libtirpc-*)
            ./configure --prefix=/usr --sysconfdir=/etc --disable-static --disable-gssapi
            make
            make install ;;
        xorg-server-*)
            meson_pkg --localstatedir=/var -D glamor=true -D xkb_output_dir=/var/lib/xkb
            mkdir -pv /etc/X11/xorg.conf.d ;;
        mtdev-*)   ./configure --prefix=/usr --disable-static
            make
            make install ;;
        libevdev-*) meson_pkg -D documentation=disabled -D tests=disabled ;;
        libinput-*) meson_pkg -D debug-gui=false -D tests=false -D libwacom=false \
                        -D udev-dir=/usr/lib/udev ;;
        font-util-*|xkbcomp-*|xf86-input-libinput-*)
            ./configure $XORG_CONFIG
            make
            make install ;;
    esac
    ldconfig
}

PAQUETES="
libdrm-2.4.134.tar.xz
mako-1.4.1.tar.gz
pyyaml-6.0.3.tar.gz
mesa-26.1.7.tar.xz
libepoxy-1.5.10.tar.xz
libtirpc-1.3.7.tar.bz2
pixman-0.46.4.tar.gz
libxcvt-0.1.3.tar.xz
font-util-1.4.2.tar.xz
xorg-server-21.1.24.tar.xz
xkbcomp-1.5.0.tar.xz
xkeyboard-config-2.48.tar.xz
libevdev-1.13.6.tar.xz
mtdev-1.1.7.tar.bz2
libinput-1.31.3.tar.gz
xf86-input-libinput-1.5.0.tar.xz
"

for archivo in $PAQUETES; do
    p=${archivo%.tar.*}
    [ -e hechos/$p ] && continue
    echo "== $p ($(date +%H:%M))"
    rm -rf $p
    tar -xf $archivo
    set +e
    ( set -e; cd $p; construir $p ) > registros/$p.log 2>&1
    estado=$?
    set -e
    if [ $estado -ne 0 ]; then
        echo "ERROR en $p. Ver /sources/xorg/registros/$p.log"
        exit 1
    fi
    touch hechos/$p
    rm -rf $p
done
echo "--- TANDA 2 COMPLETA ---"
