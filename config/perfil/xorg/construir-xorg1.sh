#!/bin/bash
# Tanda 1 de Xorg (BLFS 13.1). Ejecutar como root. Se puede repetir: salta lo hecho.
set -e
cd /sources/xorg
source /etc/profile.d/xorg.sh
export MAKEFLAGS=-j4
mkdir -p hechos registros

meson_pkg() {
    mkdir build && cd build
    meson setup --prefix=$XORG_PREFIX --buildtype=release ..
    ninja && ninja install
}

construir() {
    local p=$1
    case $p in
        util-macros-*) ./configure $XORG_CONFIG && make install ;;
        xorgproto-*|libpciaccess-*|libxkbfile-*) meson_pkg ;;
        xcb-proto-*) PYTHON=python3 ./configure $XORG_CONFIG && make install ;;
        libxcb-*) ./configure $XORG_CONFIG --without-doxygen \
                      --docdir='${datadir}'/doc/$p && make && make install ;;
        freetype-*)
            sed -ri "s:.*(AUX_MODULES.*valid):\1:" modules.cfg
            sed -r "s:.*(#.*SUBPIXEL_RENDERING) .*:\1:" -i include/freetype/config/ftoption.h
            ./configure --prefix=/usr --enable-freetype-config --disable-static
            make && make install ;;
        fontconfig-*)
            ./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
                --disable-docs --docdir=/usr/share/doc/$p
            make && make install ;;
        *)
            local extra=""
            case $p in
                libXfont2-*) extra="--disable-devel-docs" ;;
                libXt-*) extra="--with-appdefaultdir=/etc/X11/app-defaults" ;;
                libXpm-*) extra="--disable-open-zfile" ;;
            esac
            ./configure $XORG_CONFIG --docdir=$XORG_PREFIX/share/doc/$p $extra
            make && make install ;;
    esac
    ldconfig
}

PAQUETES="util-macros-1.20.2 xorgproto-2025.1 libXau-1.0.12 libXdmcp-1.1.5
xcb-proto-1.17.0 libxcb-1.17.0 freetype-2.14.3 fontconfig-2.18.3
xtrans-1.6.0
libX11-1.8.13
libXext-1.3.7
libFS-1.0.10
libICE-1.1.2
libSM-1.2.6
libXScrnSaver-1.2.5
libXt-1.3.1
libXmu-1.3.1
libXpm-3.5.19
libXaw-1.0.16
libXfixes-6.0.2
libXcomposite-0.4.7
libXrender-0.9.12
libXcursor-1.2.3
libXdamage-1.1.7
libfontenc-1.1.9
libXfont2-2.0.9
libXft-2.3.9
libXi-1.8.3
libXinerama-1.1.6
libXrandr-1.5.5
libXres-1.2.3
libXtst-1.2.5
libXv-1.0.13
libXvMC-1.0.15
libXxf86dga-1.1.7
libXxf86vm-1.1.7
libpciaccess-0.19
libxkbfile-1.2.0
libxshmfence-1.3.3
libXpresent-1.0.2
"

for p in $PAQUETES; do
    [ -e hechos/$p ] && continue
    echo "== $p"
    rm -rf $p
    tar -xf $p.tar.xz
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
echo "--- TANDA 1 COMPLETA ---"
