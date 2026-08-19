> ⚠️ **ADVERTENCIA**: este proceso borra TODO el contenido del disco destino. Verificá siempre el origen y el destino antes de confirmar.

# Clonar el VHD al pendrive

## Opción A: con PowerShell (Windows)

Usar el script `scripts/clonar.ps1`.

### 1. Montar el VHD

Abrir PowerShell como administrador y ejecutar:
```powershell
Mount-DiskImage -ImagePath "C:\Users\!u62699\Desktop\Borrado Seguro\Nueva máquina virtual.vhdx"
```

### 2. Conectar el pendrive

Conectar el pendrive USB.

### 3. Ejecutar el script

Cerrar DiskGenius u otras herramientas que puedan tener bloqueado el pendrive.

```powershell
C:\Users\!u62699\Desktop\borrado-seguro\scripts\clonar.ps1
```

El script:
- Detecta automáticamente el VHD montado como origen.
- Detecta automáticamente el disco USB como destino.
- Si hay varios discos, muestra una lista para elegir.
- Pide confirmación explicita antes de escribir.
- Desmonta los volúmenes del destino y copia byte a byte.

### 4. Desmontar el VHD

```powershell
Get-Disk
Dismount-VHD -DiskNumber <numero_del_vhd>
```

---

## Opción B: con Bash (Linux)

Usar el script `scripts/clonar.sh`.

### Requisitos

- `bash`, `lsblk`, `dd` (estan en casi todas las distribuciones).
- `qemu-img` (solo si el origen es `.vhdx`, `.vhd`, `.vdi` o `.vmdk`; no hace falta para `.raw` o `.img`).
- `pv` (opcional, muestra progreso mas detallado).

### Uso

```bash
chmod +x clonar.sh
sudo ./clonar.sh
```

El script:
- Lista archivos de imagen en el directorio actual (.vhdx, .vhd, .vdi, .vmdk, .raw, .img).
- Permite ingresar una ruta manual si no detecta el archivo.
- Si el origen es una imagen virtual, lo convierte a raw temporal con `qemu-img`.
- Detecta discos USB como destino; si no hay, muestra todos los discos.
- Pide confirmación explicita antes de escribir.

### Ejemplo con imagen ya convertida a raw

Si ya tenes una imagen `.raw` o `.img`:

```bash
sudo dd if=imagen.raw of=/dev/sdX bs=1M status=progress
sync
```

Reemplazá `/dev/sdX` por el disco destino correcto.

---

## Opción C: con DiskGenius (Windows, manual)

1. Abrir DiskGenius como administrador.
2. Seleccionar el disco montado (el VHD).
3. Ir a **Herramientas** → **Clonar disco**.
4. Elegir el pendrive como destino.
5. Seguir el asistente hasta finalizar.

---

## Opción D: crear una imagen raw intermedia

Si preferis generar un archivo `.raw` primero, usá `scripts/crear-raw.ps1`.

Luego podés escribir la imagen al pendrive con `dd`, Rufus, BalenaEtcher o similar.
