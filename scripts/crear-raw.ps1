# Crea una imagen raw de 2 GB desde PhysicalDrive2 (el VHD montado)
# Ejecutar como administrador en PowerShell

$srcPath = '\\.\PhysicalDrive2'
$dstPath = 'C:\Users\!u62699\Desktop\Borrado Seguro\imagen_pendiente.raw'
$bufferSize = [Int64]1MB
$total = [Int64]2147483648  # 2 GB

Write-Host "Abriendo origen: $srcPath" -ForegroundColor Cyan
$src = New-Object System.IO.FileStream($srcPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)

Write-Host "Creando archivo raw: $dstPath" -ForegroundColor Cyan
$dst = New-Object System.IO.FileStream($dstPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)

$buffer = New-Object byte[] $bufferSize
$copied = 0L
$start = Get-Date

try {
    while ($copied -lt $total) {
        $remaining = $total - $copied
        $toRead = [Math]::Min($bufferSize, [Int64]$remaining)
        $read = $src.Read($buffer, 0, $toRead)
        if ($read -eq 0) { break }
        $dst.Write($buffer, 0, $read)
        $copied += $read
        $pct = [Math]::Round($copied / $total * 100, 2)
        $elapsed = (Get-Date) - $start
        $mbps = [Math]::Round($copied / $elapsed.TotalSeconds / 1MB, 2)
        Write-Progress -Activity "Creando imagen raw" -Status "$pct% completado ($mbps MB/s)" -PercentComplete $pct
    }
    Write-Host "`nImagen raw creada. Bytes copiados: $copied" -ForegroundColor Green
} finally {
    $src.Close()
    $dst.Close()
}
