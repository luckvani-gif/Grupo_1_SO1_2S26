# Descarga la tanda 1 de Xorg y verifica cada archivo. Se puede repetir.
$destino = "$HOME\Downloads\xorg"
New-Item -ItemType Directory -Force $destino | Out-Null
$lista = @"
5f683a1966834b0a6ae07b3680bcb863 https://www.x.org/pub/individual/util/util-macros-1.20.2.tar.xz
15534fa6fb13a6a70afe7561c1424f3c https://xorg.freedesktop.org/archive/individual/proto/xorgproto-2025.1.tar.xz
4c9f81acf00b62e5de56a912691bd737 https://www.x.org/pub/individual/lib/libXau-1.0.12.tar.xz
ce0af51de211e4c99a111e64ae1df290 https://www.x.org/pub/individual/lib/libXdmcp-1.1.5.tar.xz
c415553d2ee1a8cea43c3234a079b53f https://xorg.freedesktop.org/archive/individual/proto/xcb-proto-1.17.0.tar.xz
96565523e9f9b701fcb35d31f1d4086e https://xorg.freedesktop.org/archive/individual/lib/libxcb-1.17.0.tar.xz
5e78e6fdce5a61d3075e4c25e9852f84 https://downloads.sourceforge.net/freetype/freetype-2.14.3.tar.xz
ce819e229ca6fb7d1be47a192d6681a3 https://gitlab.freedesktop.org/api/v4/projects/890/packages/generic/fontconfig/2.18.3/fontconfig-2.18.3.tar.xz
6ad67d4858814ac24e618b8072900664 https://www.x.org/pub/individual/lib/xtrans-1.6.0.tar.xz
b617a053d2003cc81309f4e13d01379c https://www.x.org/pub/individual/lib/libX11-1.8.13.tar.xz
ea8149187a26e9df6dbd94a60b3d8da0 https://www.x.org/pub/individual/lib/libXext-1.3.7.tar.xz
c5cc0942ed39c49b8fcd47a427bd4305 https://www.x.org/pub/individual/lib/libFS-1.0.10.tar.xz
d1ffde0a07709654b20bada3f9abdd16 https://www.x.org/pub/individual/lib/libICE-1.1.2.tar.xz
3aeeea05091db1c69e6f768e0950a431 https://www.x.org/pub/individual/lib/libSM-1.2.6.tar.xz
ec09c90a1cfd2c0630321d366a5e7203 https://www.x.org/pub/individual/lib/libXScrnSaver-1.2.5.tar.xz
9acd189c68750b5028cf120e53c68009 https://www.x.org/pub/individual/lib/libXt-1.3.1.tar.xz
1ef8065f0284e76c2238770365012ab2 https://www.x.org/pub/individual/lib/libXmu-1.3.1.tar.xz
cdc7a83243dba674b1ea3c365a1deab1 https://www.x.org/pub/individual/lib/libXpm-3.5.19.tar.xz
2a9793533224f92ddad256492265dd82 https://www.x.org/pub/individual/lib/libXaw-1.0.16.tar.xz
baa39ada682dd524491a165bb0dfc708 https://www.x.org/pub/individual/lib/libXfixes-6.0.2.tar.xz
132816d5efccb883bbc2bf45eb905770 https://www.x.org/pub/individual/lib/libXcomposite-0.4.7.tar.xz
4c54dce455d96e3bdee90823b0869f89 https://www.x.org/pub/individual/lib/libXrender-0.9.12.tar.xz
5ce55e952ec2d84d9817169d5fdb7865 https://www.x.org/pub/individual/lib/libXcursor-1.2.3.tar.xz
72bb73f2a07f81784ad69a39d7df1da2 https://www.x.org/pub/individual/lib/libXdamage-1.1.7.tar.xz
3cba344d6b351cf308114865afa0d91e https://www.x.org/pub/individual/lib/libfontenc-1.1.9.tar.xz
134b3f673f6ecd3e67c0e892dd1a89e8 https://www.x.org/pub/individual/lib/libXfont2-2.0.9.tar.xz
d378be0fcbd1f689f9a132e0d642bc4b https://www.x.org/pub/individual/lib/libXft-2.3.9.tar.xz
2b1cde310bc361464df43276fb969adf https://www.x.org/pub/individual/lib/libXi-1.8.3.tar.xz
5f3f5754a40730d1518233a60ba5c48e https://www.x.org/pub/individual/lib/libXinerama-1.1.6.tar.xz
b550dfa388292a821aecdd52acecc94c https://www.x.org/pub/individual/lib/libXrandr-1.5.5.tar.xz
5014282a08b54ec0edfa73c5cf9ae2c1 https://www.x.org/pub/individual/lib/libXres-1.2.3.tar.xz
b62dc44d8e63a67bb10230d54c44dcb7 https://www.x.org/pub/individual/lib/libXtst-1.2.5.tar.xz
8a26503185afcb1bbd2c65e43f775a67 https://www.x.org/pub/individual/lib/libXv-1.0.13.tar.xz
de4227c5722a8f5ca5748f3ef524aeee https://www.x.org/pub/individual/lib/libXvMC-1.0.15.tar.xz
543164f1239fbe92cc0a9128d8da88e9 https://www.x.org/pub/individual/lib/libXxf86dga-1.1.7.tar.xz
bea9e3707fae6c3275769e771006fa0f https://www.x.org/pub/individual/lib/libXxf86vm-1.1.7.tar.xz
0c11ea502b531e59563a9aa7979146fc https://www.x.org/pub/individual/lib/libpciaccess-0.19.tar.xz
fa0faa5b6a8e726186c535d73712ccea https://www.x.org/pub/individual/lib/libxkbfile-1.2.0.tar.xz
9805be7e18f858bed9938542ed2905dc https://www.x.org/pub/individual/lib/libxshmfence-1.3.3.tar.xz
53b72ce969745f8d3e41175d6549ce0b https://www.x.org/pub/individual/lib/libXpresent-1.0.2.tar.xz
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
