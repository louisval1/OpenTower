# Windows PowerShell. Supply a folder of transparent four-up strips named
# 1_cw1.png through 4_cw3.png (original approved pilot for 1_cw1).
# Without -Sources, verify existing sheets and refresh the 1x proof only.
param([string]$Sources)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('DeskBounds' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System.Drawing;
public static class DeskBounds {
    public static Rectangle Scan(Bitmap img, int cell, int start, int end, int alpha) {
        int w = img.Width / 4, left = w, right = -1, top = end, bottom = -1;
        for (int y=start; y<end; ++y)
            for (int x=0; x<w; ++x) {
                if (img.GetPixel(cell*w+x,y).A < alpha) continue;
                if (x<left) left=x;
                if (x>right) right=x;
                if (y<top) top=y;
                if (y>bottom) bottom=y;
            }
        if (right<0) throw new System.Exception("Empty frame or missing wheels");
        return Rectangle.FromLTRB(left,top,right+1,bottom+1);
    }
}
'@
}
$root = (Resolve-Path "$PSScriptRoot/../../..").Path
$proof = [Drawing.Bitmap]::new(1152,512)
$canvas = [Drawing.Graphics]::FromImage($proof)
$canvas.Clear([Drawing.Color]::Gray)
$png = [Drawing.Imaging.ImageFormat]::Png
foreach ($body in 1..4) {
    foreach ($cw in 1..3) {
        $id = "${body}_cw$cw"
        $file = "$root/assets/sprites/glossy/people/char_body${id}_deskback_sheet_96x128.png"
        if ($Sources) {
            $raw = [Drawing.Bitmap]::new((Resolve-Path "$Sources/$id.png").Path)
            $sheet = [Drawing.Bitmap]::new(384,128)
            $g = [Drawing.Graphics]::FromImage($sheet)
            $g.InterpolationMode = 'HighQualityBicubic'
            $g.PixelOffsetMode = 'Half'
            foreach ($i in 0..3) {
                $box = [DeskBounds]::Scan($raw,$i,0,$raw.Height,64)
                $base = [DeskBounds]::Scan($raw,$i,($box.Bottom-[int]($box.Height*.12)),$box.Bottom,64)
                $center = $base.Left + $base.Width/2
                $radius = [Math]::Ceiling([Math]::Max(($center-$box.Left),($box.Right-$center)))
                $half = [int](94*$radius/$box.Height)
                $source = [Drawing.Rectangle]::new(($i*$raw.Width/4+$center-$radius),$box.Top,(2*$radius),$box.Height)
                $target = [Drawing.Rectangle]::new(($i*96+48-$half),31,(2*$half),94)
                $g.DrawImage($raw,$target,$source,[Drawing.GraphicsUnit]::Pixel)
            }
            $g.Dispose()
            $raw.Dispose()
            $sheet.Save($file,$png)
            $sheet.Dispose()
        }
        $sheet = [Drawing.Bitmap]::new($file)
        if ($sheet.Width -ne 384 -or $sheet.Height -ne 128 -or $sheet.PixelFormat -ne 'Format32bppArgb') { throw $id }
        foreach ($i in 0..3) {
            $box = [DeskBounds]::Scan($sheet,$i,0,128,1)
            $base = [DeskBounds]::Scan($sheet,$i,114,125,64)
            $x = $base.Left + $base.Width/2
            if ($box.Bottom -ne 125 -or $box.Height -notin (92..96) -or $box.Left -lt 1 -or $box.Right -gt 95 -or [Math]::Abs($x-48) -gt .5) {
                throw "$id frame $i bounds $box wheels $x"
            }
        }
        $canvas.DrawImageUnscaled($sheet,(384*($cw-1)),(128*($body-1)))
        $sheet.Dispose()
        Write-Output "$id passed"
    }
}
$canvas.Dispose()
$proof.Save("$root/production/qa/evidence/deskback_batch1_check.png",$png)
$proof.Dispose()
