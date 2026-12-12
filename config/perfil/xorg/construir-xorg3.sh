#!/bin/bash
# Tanda 3: utilidades X, xinit, xterm, fuente, Fluxbox y feh.
# Ejecutar como root. Se puede repetir: salta lo hecho.
set -e
cd /sources/xorg
source /etc/profile.d/xorg.sh
export MAKEFLAGS=-j4
mkdir -p hechos registros

auto() {
    ./configure "$@"
    make
    make install
}

construir() {
    case $1 in
        xbitmaps-*)
            ./configure $XORG_CONFIG
            make install ;;
        xauth-*|setxkbmap-*|xrdb-*|xset-*|xsetroot-*|xrandr-*|xdpyinfo-*) auto $XORG_CONFIG ;;
        luit-*)  auto --prefix=/usr --sysconfdir=/etc --localstatedir=/var --disable-static ;;
        xinit-*) auto $XORG_CONFIG --with-xinitdir=/etc/X11/app-defaults ;;
        xterm-*)
            sed -i '/v0/{n;s/new:/new:kb=^?:/}' termcap
            printf '\tkbs=\\177,\n' >> terminfo
            TERMINFO=/usr/share/terminfo ./configure $XORG_CONFIG \
                --with-app-defaults=/etc/X11/app-defaults
            make
            make install
            mkdir -pv /usr/share/applications
            cp -v *.desktop /usr/share/applications/ ;;
        dejavu-*)
            install -v -d -m755 /usr/share/fonts/dejavu
            install -v -m644 ttf/*.ttf /usr/share/fonts/dejavu
            fc-cache -v /usr/share/fonts/dejavu ;;
        libpng-*|imlib2-*) auto --prefix=/usr --disable-static ;;
        fluxbox-*)
            sed -i '/text_prop.value > 0/s/>/!=/' util/fluxbox-remote.cc
            auto --prefix=/usr ;;
        feh-*)
            make PREFIX=/usr curl=0
            make PREFIX=/usr curl=0 install ;;
    esac
    ldconfig
}

PAQUETES="
xbitmaps-1.1.4.tar.xz
xauth-1.1.5.tar.xz
setxkbmap-1.3.5.tar.xz
xrdb-1.2.3.tar.xz
xset-1.2.6.tar.xz
xsetroot-1.1.4.tar.xz
xrandr-1.5.4.tar.xz
xdpyinfo-1.4.0.tar.xz
luit-20250912.tgz
xinit-1.4.4.tar.xz
xterm-411.tgz
dejavu-fonts-ttf-2.37.tar.bz2
libpng-1.6.58.tar.xz
imlib2-1.13.0.tar.xz
fluxbox-1.3.7.tar.xz
feh-3.13.1.tar.bz2
"

for archivo in $PAQUETES; do
    p=${archivo%.tar.*}
    p=${p%.tgz}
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
echo "--- TANDA 3 COMPLETA ---"
