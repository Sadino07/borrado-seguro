# Crear el VHDX con Alpine Linux

Estos pasos explican cómo armar la máquina virtual en Hyper-V que luego se clonará al pendrive.

## 1. Crear la VM en Hyper-V

- **Disco duro virtual**: 8 GB
- **RAM**: 2048 MB
- **Red**: Default switch
- **Unidad de DVD**: ISO de Alpine Linux `alpine-standard-3.20.2-x86_64.iso`
- Resto de opciones por defecto

Descargar la ISO desde:
```
https://dl-cdn.alpinelinux.org/alpine/v3.20/releases/x86_64/alpine-standard-3.20.2-x86_64.iso
```

## 2. Instalar Alpine

Iniciar la VM y loguearse como `root` (sin contraseña por defecto).

Ejecutar:
```sh
setup-alpine
```

Opciones sugeridas:
- Teclado / idioma: el que corresponda
- Zona horaria: `UTC`
- Interfaz de red: `eth0`
- NTP: `none`
- Mirror: default
- Clave: `borradoseguro`
- Setup user: `none`
- SSH server: `openssh` (útil para pasar el script)
- SSH key: `none`
- Disco a usar: `sda`
- Modo de uso: `sys`
- Confirmar borrado del disco: `yes`

Reiniciar.

## 3. Desmontar la unidad DVD

Después del reinicio, quitar la ISO de la unidad DVD de la VM.

## 4. Actualizar paquetes

```sh
apk update
apk upgrade
```

## 5. Instalar paquetes necesarios

```sh
apk add hdparm
apk add nvme-cli
apk add bash
apk add lsblk
apk add nano
```

`shred` ya viene incluido en Alpine.

## 6. Configurar autologin

```sh
apk add agetty
```

Editar `/etc/inittab` y modificar la línea de `tty1` para que quede:
```
tty1::respawn:/sbin/agetty 38400 --autologin root tty1 linux
```

## 7. Copiar el script de borrado seguro

Crear la carpeta:
```sh
mkdir /root/script
```

Subir `shigaraki.sh` por SCP como `root`, luego:
```sh
chmod +x /root/script/shigaraki.sh
```

## 8. Ejecutar el script al inicio

Crear el servicio de init:
```sh
touch /etc/init.d/myscript
```

Contenido:
```sh
#!/sbin/openrc-run
command="/root/script/shigaraki.sh"
command_background=false
```

Dar permisos y agregar al runlevel default:
```sh
chmod +x /etc/init.d/myscript
rc-update add myscript default
```

## 9. Desactivar networking (opcional)

Editar `/etc/network/interfaces` y comentar la línea de `eth0`.

```sh
apk del openssh
```

## 10. Apagar la VM

La imagen VHDX queda lista para clonar al pendrive.
