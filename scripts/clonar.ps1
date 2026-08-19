#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Clona un VHD montado a un disco destino (por ejemplo, un pendrive USB).

.DESCRIPTION
    Detecta automaticamente el VHD montado como origen y el disco USB como destino.
    Si hay multiples opciones, permite elegir. Escribe byte a byte desde el origen al destino.

.NOTAS
    Ejecutar como administrador.
    Este script borra TODO el contenido del disco destino.
#>

function Select-DiskFromList {
    param(
        [array]$Disks,
        [string]$Prompt,
        [int]$ExcludeNumber = -1
    )

    $filtered = $Disks | Where-Object { $_.Number -ne $ExcludeNumber }

    if ($filtered.Count -eq 0) { return $null }
    if ($filtered.Count -eq 1) {
        $d = $filtered[0]
        Write-Host "Unico disco disponible seleccionado: $($d.FriendlyName) (Disk $($d.Number))" -ForegroundColor Green
        return $d
    }

    Write-Host "`n$Prompt" -ForegroundColor Cyan
    for ($i = 0; $i -lt $filtered.Count; $i++) {
        $d = $filtered[$i]
        $sizeGB = [Math]::Round($d.Size / 1GB, 2)
        Write-Host "  [$i] Disk $($d.Number) - $($d.FriendlyName) - $sizeGB GB - BusType: $($d.BusType)"
    }

    do {
        $sel = Read-Host "Selecciona el numero de disco"
    } while (
        $sel -notmatch '^\d+$' -or
        [int]$sel -lt 0 -or
        [int]$sel -ge $filtered.Count
    )

    return $filtered[[int]$sel]
}

# ============================================================================
# DETECTAR ORIGEN (VHD montado)
# ============================================================================
$srcDisks = Get-Disk | Where-Object { $_.FriendlyName -like '*Msft Virtual Disk*' }
$srcDisk = Select-DiskFromList -Disks $srcDisks -Prompt "VHDs montados detectados:"

if (-not $srcDisk) {
    Write-Host "No se detecto ningun VHD montado. Selecciona manualmente el disco origen." -ForegroundColor Yellow
    $srcDisk = Select-DiskFromList -Disks @(Get-Disk) -Prompt "Discos disponibles para origen:"
}

if (-not $srcDisk) {
    throw "No se pudo determinar el disco origen. Abortando."
}

# ============================================================================
# DETECTAR DESTINO (USB primero, luego manual)
# ============================================================================
$dstDisks = Get-Disk | Where-Object { $_.BusType -eq 'USB' }
$dstDisk = Select-DiskFromList -Disks $dstDisks -Prompt "Discos USB detectados como destino:" -ExcludeNumber $srcDisk.Number

if (-not $dstDisk) {
    Write-Host "No se detecto ningun disco USB. Selecciona manualmente el destino." -ForegroundColor Yellow
    $dstDisk = Select-DiskFromList -Disks @(Get-Disk) -Prompt "Discos disponibles para destino:" -ExcludeNumber $srcDisk.Number
}

if (-not $dstDisk) {
    throw "No se pudo determinar el disco destino. Abortando."
}

# ============================================================================
# RUTAS Y PARAMETROS
# ============================================================================
$srcPath = "\\.\PhysicalDrive$($srcDisk.Number)"
$dstPath = "\\.\PhysicalDrive$($dstDisk.Number)"
$dstDiskNumber = $dstDisk.Number
$bufferSize = [Int64]1MB
$total = [Int64]$srcDisk.Size

$srcSizeGB = [Math]::Round($srcDisk.Size / 1GB, 2)
$dstSizeGB = [Math]::Round($dstDisk.Size / 1GB, 2)

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Origen:  $srcPath ($($srcDisk.FriendlyName), $srcSizeGB GB)"
Write-Host "Destino: $dstPath ($($dstDisk.FriendlyName), $dstSizeGB GB)"
Write-Host "========================================" -ForegroundColor Cyan

if ($dstDisk.Size -lt $srcDisk.Size) {
    throw "El disco destino ($dstSizeGB GB) es menor que el origen ($srcSizeGB GB). No se puede clonar."
}

$confirm = Read-Host "`nESTA OPERACION BORRARA TODO EL CONTENIDO DEL DISCO DESTINO. ¿Continuar? (escribe SI para confirmar)"
if ($confirm -ne 'SI') {
    Write-Host "Operacion cancelada por el usuario." -ForegroundColor Yellow
    exit 0
}

# ============================================================================
# DESMONTAR VOLUMENES DEL DESTINO
# ============================================================================
Write-Host "`nDesmontando volumenes del disco destino $dstDiskNumber..." -ForegroundColor Cyan
Get-Partition -DiskNumber $dstDiskNumber | Where-Object { $_.DriveLetter } | ForEach-Object {
    $accessPath = $_.DriveLetter + ":\"
    Write-Host "  Removiendo letra $accessPath" -ForegroundColor Yellow
    Remove-PartitionAccessPath -DiskNumber $_.DiskNumber -PartitionNumber $_.PartitionNumber -AccessPath $accessPath
}

Get-WmiObject -Class Win32_Volume | Where-Object { $_.DriveType -eq 2 } | ForEach-Object {
    Write-Host "  Desmontando volumen $($_.DeviceID)" -ForegroundColor Yellow
    $_.Dismount($false, $false) | Out-Null
}

# ============================================================================
# CLONAR
# ============================================================================
Write-Host "Abriendo origen: $srcPath" -ForegroundColor Cyan
$src = New-Object System.IO.FileStream($srcPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)

Write-Host "Abriendo destino: $dstPath" -ForegroundColor Cyan
$dst = New-Object System.IO.FileStream($dstPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)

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
        $mbps = if ($elapsed.TotalSeconds -gt 0) { [Math]::Round($copied / $elapsed.TotalSeconds / 1MB, 2) } else { 0 }
        Write-Progress -Activity "Clonando VHD a pendrive" -Status "$pct% completado ($mbps MB/s)" -PercentComplete $pct
    }
    Write-Host "`nClonacion completada. Bytes copiados: $copied" -ForegroundColor Green
} finally {
    $src.Close()
    $dst.Close()
}
