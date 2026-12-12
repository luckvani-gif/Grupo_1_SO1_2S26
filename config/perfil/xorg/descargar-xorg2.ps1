# Descarga la tanda 2 de Xorg y verifica cada archivo. Se puede repetir.
$destino = "$HOME\Downloads\xorg2"
New-Item -ItemType Directory -Force $destino | Out-Null
$lista = @"
0e70607bb5c2f7ecbc411e6a2fab8b22 https://dri.freedesktop.org/libdrm/libdrm-2.4.134.tar.xz
9c09a897c23a34df7ba614ec2d7229e1 https://files.pythonhosted.org/packages/source/M/Mako/mako-1.4.1.tar.gz
dbc6f815cd75160ccf12e470be1c8d6e https://files.pythonhosted.org/packages/source/P/PyYAML/pyyaml-6.0.3.tar.gz
1a3ea044abc823e2db8c6041e5adcc4f https://mesa.freedesktop.org/archive/mesa-26.1.7.tar.xz
10c635557904aed5239a4885a7c4efb7 https://download.gnome.org/sources/libepoxy/1.5/libepoxy-1.5.10.tar.xz
74f97df306b8d6149d3d9898a1d44c6e https://downloads.sourceforge.net/libtirpc/libtirpc-1.3.7.tar.bz2
c08173c8e1d2cc79428d931c13ffda59 https://www.cairographics.org/releases/pixman-0.46.4.tar.gz
7fb9c51d33a680f724f34da41768b1d0 https://www.x.org/pub/individual/lib/libxcvt-0.1.3.tar.xz
42ea8cc91549e43e9251ccbd664e7864 https://www.x.org/pub/individual/font/font-util-1.4.2.tar.xz
19c2d104a6c9ba85b4896ef75b2d1084 https://www.x.org/pub/individual/xserver/xorg-server-21.1.24.tar.xz
b8128ff6816897bd385ca437cd2886ee https://www.x.org/pub/individual/app/xkbcomp-1.5.0.tar.xz
575106aff79b589abe4aff6c4bff4782 https://www.x.org/pub/individual/data/xkeyboard-config/xkeyboard-config-2.48.tar.xz
4202ff132e3efe95fe9ca2c4f8f119f7 https://www.freedesktop.org/software/libevdev/libevdev-1.13.6.tar.xz
483ed7fdf7c1e7b7375c05a62848cce7 https://bitmath.org/code/mtdev/mtdev-1.1.7.tar.bz2
022aa3838b0cf8b932c0e4a4dbeac150 https://gitlab.freedesktop.org/libinput/libinput/-/archive/1.31.3/libinput-1.31.3.tar.gz
f8d0fb6987d843e688d597c2b66ec824 https://www.x.org/pub/individual/driver/xf86-input-libinput-1.5.0.tar.xz
"@
$fallos = @()
foreach ($linea in ($lista -split "`n")) {
    $md5, $url = $linea.Trim() -split " "
    if (-not $url) { continue }
    $archivo = Join-Path $destino ($url -split "/")[-1]
    if ((Test-Path $archivo) -and (Get-FileHash $archivo -Algorithm MD5).Hash -eq $md5) { continue }
    Write-Host "Bajando $url"
    curl.exe -fL -C - --retry 20 --retry-delay 3 --retry-all-errors -o $archivo $url
    if (-not (Test-Path $archivo) -or (Get-FileHash $archivo -Algorithm MD5).Hash -ne $md5) {
        $fallos += $url
        Remove-Item $archivo -ErrorAction SilentlyContinue
    }
}
if ($fallos) { Write-Host "FALLARON:"; $fallos } else { Write-Host "TODO OK: archivos verificados" }
