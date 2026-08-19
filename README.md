# Borrado Seguro

Pendrive autoarrancable con Alpine Linux para realizar **borrado seguro** de discos locales (NVMe, SSD SATA y HDD magnéticos).

> ⚠️ **ADVERTENCIA**: Este proyecto ejecuta comandos de bajo nivel que **destruyen datos de forma irreversible**. Usalo solo en equipos bajo tu responsabilidad y verificá siempre el disco destino antes de continuar.

## Qué hace

1. Se arma una imagen VHDX con Alpine Linux.
2. Se instala un script de borrado seguro que se ejecuta automáticamente al iniciar.
3. Se clona esa imagen a un pendrive USB.
4. Se bootea el pendrive en la máquina objetivo y se borra el disco.

## Métodos de borrado

| Tipo de disco | Método |
|---|---|
| NVMe | `nvme format /dev/$disk` |
| SSD SATA | `hdparm --security-set-pass` + `hdparm --security-erase` |
| HDD magnético | Dos pasadas de `dd if=/dev/urandom of=/dev/$disk` |

## Estructura del repositorio

```
borrado-seguro/
├── src/
│   └── shigaraki.sh              # Script principal ejecutado en Alpine
├── scripts/
│   ├── clonar.ps1                # Clona el VHD montado al pendrive (Windows)
│   ├── clonar.sh                 # Clona imagen a disco fisico (Linux)
│   └── crear-raw.ps1             # Crea una imagen raw desde el VHD montado
├── docs/
│   ├── crear-vhdx.md             # Cómo armar la VM en Hyper-V
│   └── clonar.md                 # Cómo pasar el VHD al pendrive
├── .gitignore
└── README.md
```

## Requisitos

- Windows 10/11 con Hyper-V (solo para crear la imagen VHDX).
- PowerShell como administrador (para clonar al pendrive desde Windows).
- Alternativamente, cualquier Linux con `dd`, `lsblk` y `qemu-img` (para clonar desde Linux).
- Pendrive USB de al menos 4 GB.
- `hdparm`, `nvme-cli`, `bash` y `lsblk` instalados dentro de Alpine.

## Modo de uso

Esta guía explica el proceso completo: desde preparar Alpine hasta retirar el pendrive una vez borrado el disco.

### Paso 0 - Preparar Alpine

Estos pasos se hacen una sola vez para armar la imagen VHDX que después se clona al pendrive.

1. Descargá la ISO de Alpine Linux:
   ```
   https://dl-cdn.alpinelinux.org/alpine/v3.20/releases/x86_64/alpine-standard-3.20.2-x86_64.iso
   ```
2. Creá una máquina virtual en Hyper-V con:
   - Disco duro virtual de 8 GB
   - RAM de 2048 MB
   - Unidad de DVD apuntando a la ISO descargada
3. Iniciá la VM, logueate como `root` (sin contraseña) y ejecutá:
   ```sh
   setup-alpine
   ```
4. Durante la instalación:
   - Elegí `UTC` como zona horaria.
   - Escribí `borradoseguro` como contraseña de root.
   - Elegí `none` para usuario adicional.
   - Elegí `openssh` como servidor SSH.
   - Elegí el disco `sda` y el modo `sys`.
   - Cuando Alpine pida confirmar el formateo del disco virtual de la VM, aceptá. Esto borra el VHD de 8 GB para instalar el sistema; no afecta discos físicos de la computadora.
5. Reiniciá la VM. Una vez reiniciada, desmontá la ISO del DVD para que la VM arranque desde el disco virtual recién instalado.
6. Actualizá e instalá los paquetes necesarios:
   ```sh
   apk update
   apk upgrade
   apk add hdparm nvme-cli bash lsblk nano
   ```
7. Configurá el autologin:
   ```sh
   apk add agetty
   ```
   Editá `/etc/inittab` y modificá la línea de `tty1` para que quede:
   ```
   tty1::respawn:/sbin/agetty 38400 --autologin root tty1 linux
   ```
8. Copiá `shigaraki.sh` a `/root/script/` dentro de Alpine y dale permisos:
   ```sh
   mkdir /root/script
   chmod +x /root/script/shigaraki.sh
   ```
9. Configurá el script para que se ejecute al iniciar:
   ```sh
   touch /etc/init.d/myscript
   ```
   Contenido del archivo:
   ```sh
   #!/sbin/openrc-run
   command="/root/script/shigaraki.sh"
   command_background=false
   ```
   Luego:
   ```sh
   chmod +x /etc/init.d/myscript
   rc-update add myscript default
   ```
10. Apagá la VM. El archivo VHDX ya está listo.

Para más detalle, ver [`docs/crear-vhdx.md`](docs/crear-vhdx.md).

### Paso 1 - Preparar el pendrive

#### Opción A: desde Windows

1. Conectá el pendrive USB a la computadora.
2. Abrí PowerShell como administrador.
3. Montá el archivo VHDX con Alpine:
   ```powershell
   Mount-DiskImage -ImagePath "C:\Users\!u62699\Desktop\Borrado Seguro\Nueva máquina virtual.vhdx"
   ```
4. Andá a la carpeta del proyecto:
   ```powershell
   cd "C:\Users\!u62699\Desktop\borrado-seguro\scripts"
   ```
5. Ejecutá el script de clonación:
   ```powershell
   .\clonar.ps1
   ```
6. El script va a detectar automáticamente el VHD montado y el pendrive. Te va a mostrar ambos y va a pedir que escribas `SI` para confirmar.
7. Esperá a que termine. El pendrive quedará clonado.
8. Desmontá el VHD:
   ```powershell
   Dismount-VHD -DiskNumber <numero_del_vhd>
   ```

#### Opción B: desde Linux

1. Conectá el pendrive USB.
2. Abrí una terminal.
3. Andá a la carpeta del proyecto:
   ```bash
   cd ~/borrado-seguro/scripts
   ```
4. Ejecutá el script:
   ```bash
   chmod +x clonar.sh
   sudo ./clonar.sh
   ```
5. Elegí el archivo de imagen (por ejemplo el `.vhdx`) o ingresá la ruta manualmente.
6. Elegí el disco destino (el pendrive). El script detecta primero los discos USB.
7. Confirmá escribiendo `SI`.
8. Esperá a que termine.

### Paso 2 - Borrar el disco objetivo

1. Apagá la computadora cuyo disco querés borrar.
2. Conectá el pendrive preparado.
3. Encendé la computadora y elegí arrancar desde el USB. Suele ser con `F12`, `F2`, `Esc` o `F10`, dependiendo de la marca.
4. El script `shigaraki.sh` se va a ejecutar solo y va a borrar el primer disco no montado que detecte.
5. Cuando termine, se muestra un mensaje de finalización.

### Paso 3 - Retirar el pendrive

1. Apagá la computadora completamente.
2. Sacá el pendrive.
3. El disco quedó borrado.

## Autores

- Santiago Diaz Noia
- Agustin Alvarez

## Notas de seguridad

- El script detecta automáticamente el primer disco no montado. Revisá el código antes de usarlo en producción.
- Si el SSD SATA aparece como `frozen` o `locked`, el método `hdparm` puede fallar. Verificá el estado del disco antes de ejecutar.
- No subas archivos `.vhdx`, `.raw`, `.vdi` ni `.vmdk` a GitHub; ocupan demasiado y están excluidos en `.gitignore`.
