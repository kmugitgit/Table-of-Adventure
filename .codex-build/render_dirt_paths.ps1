Add-Type -AssemblyName System.Drawing
function Read-Yy($p) { (Get-Content -LiteralPath $p -Raw) -replace ',\s*([}\]])','$1' | ConvertFrom-Json }
$room=Read-Yy 'rooms/rm_main/rm_main.yy'
$data=$room.layers[1].tiles.TileCompressedData
$cells=[System.Collections.Generic.List[int]]::new()
for($i=0;$i -lt $data.Count;) { $n=$data[$i++]; if($n -lt 0) { $v=$data[$i++]; for($j=0;$j -lt -$n;$j++){$cells.Add($v)} } else {for($j=0;$j -lt $n;$j++){$cells.Add($data[$i++])}} }
$sheet=[System.Drawing.Bitmap]::FromFile((Join-Path $PWD 'sprites/spr_tiles/a3625d9f-d9b2-484f-b2f5-2710fcf21b4d.png'))
$bitmap=[System.Drawing.Bitmap]::new(864,768)
$g=[System.Drawing.Graphics]::FromImage($bitmap)
$g.Clear([System.Drawing.Color]::FromArgb(53,102,54))
for($y=0;$y -lt 48;$y++) {for($x=0;$x -lt 54;$x++) { $v=$cells[($y+5)*160+$x+57]; $dst=[System.Drawing.Rectangle]::new($x*16,$y*16,16,16); $g.DrawImage($sheet,$dst,($v%8)*16,[math]::Floor($v/8)*16,16,16,[System.Drawing.GraphicsUnit]::Pixel) }}
foreach($inst in $room.layers[0].instances) {
 if($inst.objectId.name -notin @('obj_restaurant','obj_windmill')) {continue}
 $obj=Read-Yy $inst.objectId.path
 $spr=Read-Yy $obj.spriteId.path
 $sprdir=Split-Path $obj.spriteId.path
 $img=[System.Drawing.Bitmap]::FromFile((Join-Path $PWD (Join-Path $sprdir ($spr.frames[0].name+'.png'))))
 $rect=[System.Drawing.Rectangle]::new([int]($inst.x-$spr.sequence.xorigin*$inst.scaleX-57*16),[int]($inst.y-$spr.sequence.yorigin*$inst.scaleY-5*16),[int]($spr.width*$inst.scaleX),[int]($spr.height*$inst.scaleY))
 $g.DrawImage($img,$rect);$img.Dispose()
}
$g.Dispose();$sheet.Dispose()
$bitmap.Save((Join-Path $PWD 'output/dirt-path-map-preview.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$bitmap.Dispose()
