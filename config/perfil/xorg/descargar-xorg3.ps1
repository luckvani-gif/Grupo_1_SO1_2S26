# Descarga la tanda 3 de Xorg y verifica cada archivo. Se puede repetir.
$destino = "$HOME\Downloads\xorg3"
New-Item -ItemType Directory -Force $destino | Out-Null
$lista = @"
793992635c45250028eaec226af416fc https://www.x.org/pub/individual/data/xbitmaps-1.1.4.tar.xz
9cfdec89ad7bd86bcdfda150ae995955 https://www.x.org/pub/individual/app/xauth-1.1.5.tar.xz
5a10223c3305f48bfb3b09e0a7a139d1 https://www.x.org/pub/individual/app/setxkbmap-1.3.5.tar.xz
44894ebd60a40c54ccc44c67ad3b7de8 https://www.x.org/pub/individual/app/xrdb-1.2.3.tar.xz
95fcb2ae70ee7e7ef7fe70b096b3d254 https://www.x.org/pub/individual/app/xset-1.2.6.tar.xz
33c80b7744f9a452bf9e39ea7303650e https://www.x.org/pub/individual/app/xsetroot-1.1.4.tar.xz
211abd989eef11708cc0a4978d101014 https://www.x.org/pub/individual/app/xrandr-1.5.4.tar.xz
700556957773d378fa16a65a4406be0a https://www.x.org/pub/individual/app/xdpyinfo-1.4.0.tar.xz
d03e636d2f919bb21e77aec16a53247d https://invisible-mirror.net/archives/luit/luit-20250912.tgz
e7430a710261c9129b1280f26cb159a5 https://www.x.org/pub/individual/app/xinit-1.4.4.tar.xz
08193f9b11db32c37aad00be4e386933 https://invisible-mirror.net/archives/xterm/xterm-411.tgz
- https://downloads.sourceforge.net/dejavu/dejavu-fonts-ttf-2.37.tar.bz2
c6c372a9d7754c66e0b77a8d34987a3b https://downloads.sourceforge.net/libpng/libpng-1.6.58.tar.xz
7f2b9e3482516d699a2683c4ec83f669 https://downloads.sourceforge.net/enlightenment/imlib2-1.13.0.tar.xz
b44afd10ee1e64624c23115aa51dcd55 https://downloads.sourceforge.net/fluxbox/fluxbox-1.3.7.tar.xz
91e378252cb4d7c7fb8c62d4b803bd46 https://feh.finalrewind.org/feh-3.13.1.tar.bz2
"@
$fallos = @()
foreach ($linea in ($lista -split "`n")) {
    $md5, $url = $linea.Trim() -split " "
    if (-not $url) { continue }
    $archivo = Join-Path $destino ($url -split "/")[-1]
    if ((Test-Path $archivo) -and ($md5 -eq "-" -or (Get-FileHash $archivo -Algorithm MD5).Hash -eq $md5)) { continue }
    Write-Host "Bajando $url"
    curl.exe -fL -C - --retry 20 --retry-delay 3 --retry-all-errors -o $archivo $url
    if (-not (Test-Path $archivo) -or ($md5 -ne "-" -and (Get-FileHash $archivo -Algorithm MD5).Hash -ne $md5)) {
        $fallos += $url
        Remove-Item $archivo -ErrorAction SilentlyContinue
    }
}
if ($fallos) { Write-Host "FALLARON:"; $fallos } else { Write-Host "TODO OK: archivos verificados" }
