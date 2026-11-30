# Genera el ícono de la app (la luna del logo) a partir de assets/branding/logo_luna_spa.jpg.
# Usa solo .NET de Windows (System.Drawing), sin instalar nada.
#
# Uso (desde la carpeta del proyecto):
#   powershell -ExecutionPolicy Bypass -File tools\generar_icono.ps1 -Src assets\branding\logo_luna_spa.jpg -OutDir <carpeta>
# Luego copiar <carpeta>\app_icon.ico a windows\runner\resources\app_icon.ico
# y <carpeta>\icono_luna_1024.png a assets\branding\.
#
# El recorte (x0, y0, w, h) está medido para este logo: si cambia el logo, hay
# que volver a medirlo.
param([string]$Src, [string]$OutDir)
$Src = (Resolve-Path $Src).Path
$OutDir = (Resolve-Path $OutDir).Path
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$bmp = [System.Drawing.Bitmap]::FromFile($Src)
# Zona de la luna con margen (la luna termina en x~386, y~207).
$x0 = 180; $y0 = 0; $w = 212; $h = 213

# 1. Opacidad por "rosa" (distancia al blanco por el canal verde).
$alpha = New-Object 'double[,]' $w, $h
$sumR = 0; $sumG = 0; $sumB = 0; $nStrong = 0
for ($y = 0; $y -lt $h; $y++) {
  for ($x = 0; $x -lt $w; $x++) {
    $c = $bmp.GetPixel($x0 + $x, $y0 + $y)
    $a = (235 - $c.G) / (235 - 30)
    if ($a -lt 0) { $a = 0 } elseif ($a -gt 1) { $a = 1 }
    $alpha[$x, $y] = $a
    if ($a -ge 0.95) { $sumR += $c.R; $sumG += $c.G; $sumB += $c.B; $nStrong++ }
  }
}
$bmp.Dispose()
$pink = [System.Drawing.Color]::FromArgb(255, [int]($sumR / $nStrong), [int]($sumG / $nStrong), [int]($sumB / $nStrong))
"rosa de la marca: $($pink.R),$($pink.G),$($pink.B)"

# Restos muy tenues (bordes de letras, ruido del JPG) fuera.
for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { if ($alpha[$x, $y] -lt 0.12) { $alpha[$x, $y] = 0 } } }

# 2. Quitar las figuras que tocan el borde inferior o derecho (letras de "Luna" y la "S").
$seen = New-Object 'bool[,]' $w, $h
$queue = New-Object System.Collections.Generic.Queue[int]
function Push($x, $y) { if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h -and -not $seen[$x, $y] -and $alpha[$x, $y] -gt 0.08) { $seen[$x, $y] = $true; $queue.Enqueue($y * $w + $x) } }
for ($x = 0; $x -lt $w; $x++) { Push $x ($h - 1) }
for ($y = 0; $y -lt $h; $y++) { Push ($w - 1) $y }
$removed = 0
while ($queue.Count -gt 0) {
  $i = $queue.Dequeue(); $x = $i % $w; $y = [int][math]::Floor($i / $w)
  $alpha[$x, $y] = 0; $removed++
  Push ($x + 1) $y; Push ($x - 1) $y; Push $x ($y + 1); Push $x ($y - 1)
}
"pixeles de texto quitados: $removed"

# 2b. Estrellas dentro de la luna: huecos cerrados (no conectados con el fondo
#     de afuera). Se pintan blancas y opacas, como en el logo, para que no se
#     vean negras sobre la barra de tareas oscura.
$outside = New-Object 'bool[,]' $w, $h
$q2 = New-Object System.Collections.Generic.Queue[int]
function PushOut($x, $y) { if ($x -ge 0 -and $y -ge 0 -and $x -lt $w -and $y -lt $h -and -not $outside[$x, $y] -and $alpha[$x, $y] -lt 0.5) { $outside[$x, $y] = $true; $q2.Enqueue($y * $w + $x) } }
for ($x = 0; $x -lt $w; $x++) { PushOut $x 0; PushOut $x ($h - 1) }
for ($y = 0; $y -lt $h; $y++) { PushOut 0 $y; PushOut ($w - 1) $y }
while ($q2.Count -gt 0) {
  $i = $q2.Dequeue(); $x = $i % $w; $y = [int][math]::Floor($i / $w)
  PushOut ($x + 1) $y; PushOut ($x - 1) $y; PushOut $x ($y + 1); PushOut $x ($y - 1)
}
# Hueco = claro y sin salida al fondo; su orilla (1 px) también se vuelve opaca.
$solid = New-Object 'bool[,]' $w, $h
$holes = 0
for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) {
  if (-not $outside[$x, $y] -and $alpha[$x, $y] -lt 0.5) {
    $holes++
    for ($dy = -1; $dy -le 1; $dy++) { for ($dx = -1; $dx -le 1; $dx++) {
      $nx = $x + $dx; $ny = $y + $dy
      if ($nx -ge 0 -and $ny -ge 0 -and $nx -lt $w -and $ny -lt $h -and -not $outside[$nx, $ny]) { $solid[$nx, $ny] = $true }
    } }
  }
} }
"pixeles de estrellas rellenados: $holes"

# 3. Caja de la luna y lienzo cuadrado transparente con margen.
$minx = $w; $miny = $h; $maxx = -1; $maxy = -1
for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { if ($alpha[$x, $y] -gt 0.08) { if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }; if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y } } } }
$bw = $maxx - $minx + 1; $bh = $maxy - $miny + 1
$side = [int]([math]::Max($bw, $bh) * 1.08)
"luna: ${bw}x${bh}, lienzo ${side}"
$master = New-Object System.Drawing.Bitmap $side, $side, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$ox = [int](($side - $bw) / 2) - $minx; $oy = [int](($side - $bh) / 2) - $miny
for ($y = $miny; $y -le $maxy; $y++) {
  for ($x = $minx; $x -le $maxx; $x++) {
    $a = $alpha[$x, $y]
    if ($solid[$x, $y]) {
      # Opaco: mezcla de rosa y blanco según qué tan rosa era el pixel.
      $r = [int]($pink.R * $a + 255 * (1 - $a)); $gg = [int]($pink.G * $a + 255 * (1 - $a)); $b = [int]($pink.B * $a + 255 * (1 - $a))
      $master.SetPixel($x + $ox, $y + $oy, [System.Drawing.Color]::FromArgb(255, $r, $gg, $b))
    } elseif ($a -gt 0) { $master.SetPixel($x + $ox, $y + $oy, [System.Drawing.Color]::FromArgb([int]($a * 255), $pink.R, $pink.G, $pink.B)) }
  }
}

# 4. Escalar a cada tamaño y guardar PNG.
function Resize($img, $size) {
  $out = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.CompositingMode = 'SourceCopy'; $g.CompositingQuality = 'HighQuality'
  $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.SmoothingMode = 'HighQuality'
  $attr = New-Object System.Drawing.Imaging.ImageAttributes
  $attr.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
  $g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $size, $size), 0, 0, $img.Width, $img.Height, 'Pixel', $attr)
  $g.Dispose(); return $out
}
$big = Resize $master 1024
$big.Save((Join-Path $OutDir 'icono_luna_1024.png'), [System.Drawing.Imaging.ImageFormat]::Png)

# 5. .ico con todas las medidas (entradas PNG, válidas desde Windows Vista).
$sizes = 256, 128, 64, 48, 40, 32, 24, 20, 16
$pngs = @()
foreach ($s in $sizes) {
  $b = Resize $master $s
  $ms = New-Object System.IO.MemoryStream
  $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
  $pngs += , $ms.ToArray()
}
$ico = New-Object System.IO.MemoryStream
$bw2 = New-Object System.IO.BinaryWriter $ico
$bw2.Write([uint16]0); $bw2.Write([uint16]1); $bw2.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $s = $sizes[$i]; $d = if ($s -ge 256) { 0 } else { $s }
  $bw2.Write([byte]$d); $bw2.Write([byte]$d); $bw2.Write([byte]0); $bw2.Write([byte]0)
  $bw2.Write([uint16]1); $bw2.Write([uint16]32)
  $bw2.Write([uint32]$pngs[$i].Length); $bw2.Write([uint32]$offset)
  $offset += $pngs[$i].Length
}
foreach ($p in $pngs) { $bw2.Write($p) }
$bw2.Flush()
[System.IO.File]::WriteAllBytes((Join-Path $OutDir 'app_icon.ico'), $ico.ToArray())
$master.Dispose(); $big.Dispose()
"ico: $($ico.Length) bytes, tamaños: $($sizes -join ', ')"
