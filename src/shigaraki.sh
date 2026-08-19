#!/bin/sh
# Autores: Agustin Alvarez / Santiago Diaz Noia
# Descripcion: Script para el borrado seguro de discos locales magneticos, SSD y NVMe
# Requiere tener instalado: nvme-cli, hdparm, coreutils (shred)
# Version: 3.0 (7/11/2024)

clear

echo "###################################################################################################################"
echo "################################### INICIANDO BORRADO SEGURO ######################################################"
echo "###################################################################################################################"

# Verificar si nvme-cli esta instalado
if ! command -v nvme &> /dev/null
then
    echo "NVMe CLI no esta instalado. Por favor, instálalo e intenta de nuevo."
    exit 0
fi

# Verificar si hdparm esta instalado
if ! command -v hdparm &> /dev/null
then
    echo "HDPARM no esta instalado. Por favor, instálalo e intenta de nuevo."
    exit 0
fi

# Detectar automaticamente el primer disco no montado
disk=$(lsblk -o NAME,MOUNTPOINT | awk '$2 == "" {print $1}' | head -n 1)

if [ -z "$disk" ]; then
    echo "No se encontraron discos no montados."
    read -n 1 -r -s -p $'Presiona Enter para reiniciar...\n'
    exit 0
fi

# Verificar soporte de borrado seguro
if ! hdparm -I "/dev/$disk" | grep -i security; then
    echo "El disco /dev/$disk no soporta borrado seguro."
    read -n 1 -r -s -p $'Presiona Enter para reiniciar...\n'
    exit 0
fi

# Funciones para borrado seguro con NVMe
nvme_secure_erase() {
    local disk=$1
    echo "Realizando borrado seguro sobre NVMe en /dev/$disk..."
    nvme format "/dev/$disk"
}

# Funciones para borrado seguro con hdparm
secure_erase_general() {
    local disk=$1
    echo "Realizando borrado seguro en /dev/$disk..."
    hdparm --user-master u --security-set-pass p "/dev/$disk"
    hdparm --user-master u --security-erase p "/dev/$disk"
}

secure_erase_hdd() {
    local disk=$1
    echo "Realizando borrado seguro en /dev/$disk..."
    dd if=/dev/urandom of="/dev/$disk" bs=1M conv=fsync
}

echo "Procesando /dev/$disk..."

# Comprobar si el disco es NVMe
if [[ $disk == nvme* ]]; then
    nvme_secure_erase $disk
else
    is_rotational=$(cat /sys/block/$disk/queue/rotational)
    if [[ $is_rotational -eq 1 ]]; then
        for i in {1..2}; do
            secure_erase_hdd $disk
        done
    else
        secure_erase_general $disk
    fi
fi

echo "Borrado completo."

# Mostrar el estado del disco despues del borrado
echo "Estado del disco actual:"
df -h --total

# Ofrecer reiniciar
read -n 1 -r -s -p $'Presiona Enter para reiniciar...\n'
