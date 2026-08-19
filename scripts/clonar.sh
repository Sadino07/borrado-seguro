: '
====================================================
Clonar imagen de disco (VHDX/VHD/VDI/VMDK/RAW) a un
disco fisico en Linux (por ejemplo, un pendrive).
====================================================
'

#!/bin/bash
set -euo pipefail

if [ "$EUID" -ne 0 ]; then
    echo "Este script requiere permisos de root."
    echo "Ejecutar: sudo $0"
    exit 1
fi

# ============================================================================
# Funciones auxiliares
# ============================================================================

list_usb_disks() {
    # TRAN=usb indica dispositivos conectados por USB
    lsblk -S -n -o NAME,TRAN,SIZE,MODEL,TYPE 2>/dev/null \
        | awk '$2 == "usb" && $5 == "disk" {print $1, $3, $4}'
}

list_all_disks() {
    # Todos los discos de bloque
    lsblk -d -n -o NAME,SIZE,MODEL,TYPE 2>/dev/null \
        | awk '$4 == "disk" {print $1, $2, $3}'
}

select_destination() {
    local candidates
    candidates=$(list_usb_disks)
    local prompt="Discos USB detectados como destino:"

    if [ -z "$candidates" ]; then
        echo "No se detecto ningun disco USB." >&2
        candidates=$(list_all_disks)
        prompt="Discos disponibles como destino (elegir con cuidado):"
    fi

    local arr=()
    while IFS= read -r line; do
        [ -n "$line" ] && arr+=("$line")
    done <<< "$candidates"

    if [ ${#arr[@]} -eq 0 ]; then
        echo "No se encontraron discos destino." >&2
        exit 1
    fi

    echo "$prompt" >&2
    for i in "${!arr[@]}"; do
        local name size model
        name=$(echo "${arr[$i]}" | awk '{print $1}')
        size=$(echo "${arr[$i]}" | awk '{print $2}')
        model=$(echo "${arr[$i]}" | awk '{print $3}')
        echo "  [$i] /dev/$name - $size - $model" >&2
    done

    local sel
    while true; do
        read -rp "Selecciona el numero de disco: " sel
        if [[ "$sel" =~ ^[0-9]+$ ]] && [ "$sel" -ge 0 ] && [ "$sel" -lt ${#arr[@]} ]; then
            break
        fi
        echo "Seleccion invalida." >&2
    done

    echo "/dev/$(echo "${arr[$sel]}" | awk '{print $1}')"
}

select_source() {
    local options=()

    # Buscar archivos de imagen en el directorio actual
    while IFS= read -r f; do
        [ -n "$f" ] && options+=("$f")
    done < <(find . -maxdepth 1 -type f \( \
        -iname '*.vhdx' -o -iname '*.vhd' -o -iname '*.vdi' -o \
        -iname '*.vmdk' -o -iname '*.raw' -o -iname '*.img' \) 2>/dev/null | sort)

    options+=("Ingresar ruta manualmente")

    echo "Archivos de imagen detectados en el directorio actual:" >&2
    for i in "${!options[@]}"; do
        echo "  [$i] ${options[$i]}" >&2
    done

    local sel
    while true; do
        read -rp "Selecciona el origen: " sel
        if [[ "$sel" =~ ^[0-9]+$ ]] && [ "$sel" -ge 0 ] && [ "$sel" -lt ${#options[@]} ]; then
            break
        fi
        echo "Seleccion invalida." >&2
    done

    local src="${options[$sel]}"
    if [ "$src" = "Ingresar ruta manualmente" ]; then
        read -rp "Ruta del archivo o dispositivo origen: " src
    fi

    # Expandir ./ruta a ruta absoluta si es un archivo normal
    if [ -f "$src" ]; then
        src=$(realpath "$src")
    fi

    echo "$src"
}

get_size() {
    local target=$1
    if [ -f "$target" ]; then
        stat -c%s "$target"
    elif [ -b "$target" ]; then
        blockdev --getsize64 "$target"
    else
        echo "0"
    fi
}

# ============================================================================
# Seleccion de origen y destino
# ============================================================================

src=$(select_source)

# Si el origen es una imagen virtual, convertir a raw temporal
if [[ "$src" =~ \.(vhdx|vhd|vdi|vmdk)$ ]]; then
    if ! command -v qemu-img &>/dev/null; then
        echo "qemu-img no esta instalado. Instalar qemu-utils para convertir $src" >&2
        exit 1
    fi

    tmp_raw=$(mktemp --suffix=.raw)
    echo "Convirtiendo '$src' a raw temporal: $tmp_raw" >&2
    qemu-img convert -O raw "$src" "$tmp_raw"
    src="$tmp_raw"
    trap 'rm -f "$tmp_raw"' EXIT
fi

if [ ! -f "$src" ] && [ ! -b "$src" ]; then
    echo "Origen no encontrado: $src" >&2
    exit 1
fi

dst=$(select_destination)

# ============================================================================
# Mostrar resumen y confirmar
# ============================================================================

src_size=$(get_size "$src")
dst_size=$(get_size "$dst")

echo ""
echo "========================================"
echo "Origen:  $src ($(numfmt --to=iec-i "$src_size"))"
echo "Destino: $dst ($(numfmt --to=iec-i "$dst_size"))"
echo "========================================"

if [ "$dst_size" -lt "$src_size" ]; then
    echo "El disco destino es menor que el origen. Abortando." >&2
    exit 1
fi

read -rp "ESTO BORRARA TODO EL CONTENIDO DE $dst. Escribe SI para confirmar: " confirm
if [ "$confirm" != "SI" ]; then
    echo "Operacion cancelada." >&2
    exit 0
fi

# ============================================================================
# Desmontar volumenes del destino
# ============================================================================

echo "Desmontando volumenes de $dst..." >&2
lsblk -n -o MOUNTPOINT "$dst" | grep -v '^$' | while read -r mp; do
    if mountpoint -q "$mp"; then
        echo "  Desmontando $mp" >&2
        umount "$mp"
    fi
done

# ============================================================================
# Clonar
# ============================================================================

echo "Clonando $src -> $dst..." >&2

if command -v pv &>/dev/null; then
    pv -s "$src_size" "$src" | dd of="$dst" bs=1M iflag=fullblock oflag=direct status=none
else
    dd if="$src" of="$dst" bs=1M status=progress oflag=direct
fi

sync
echo "Clonacion completada."
