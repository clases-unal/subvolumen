#!/bin/bash

# Define tus particiones (Ajustar para el hardware real)
PARTICION_BTRFS="/dev/sda3"
PARTICION_EFI="/dev/sda1"

# 1. Montar la partición raíz btrfs
mount $PARTICION_BTRFS /mnt

# 2. Crear los subvolúmenes @ y @home
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home

# 3. Mover todo el sistema recién instalado al subvolumen @
# (El bucle evita intentar mover los subvolúmenes recién creados dentro de sí mismos)
cd /mnt
for dir in *; do
    if [ "$dir" != "@" ] && [ "$dir" != "@home" ]; then
        mv "$dir" @/
    fi
done

# 4. Mover el directorio personal a @home (si se creó algún usuario)
if [ "$(ls -A /mnt/@/home)" ]; then
    mv /mnt/@/home/* /mnt/@home/
fi

# 5. Configurar fstab para que monte los subvolúmenes correctamente
# Modifica la línea raíz actual para incluir el subvolumen @
sed -i 's/btrfs\s*defaults/btrfs defaults,subvol=@/' /mnt/@/etc/fstab

# Extrae el UUID de la partición Btrfs y añade la línea para @home
UUID_BTRFS=$(blkid -s UUID -o value $PARTICION_BTRFS)
echo "UUID=$UUID_BTRFS /home btrfs defaults,subvol=@home 0 0" >> /mnt/@/etc/fstab

# 6. Montar el sistema de archivos virtual para hacer un chroot
mount --bind /dev /mnt/@/dev
mount --bind /proc /mnt/@/proc
mount --bind /sys /mnt/@/sys
mount $PARTICION_EFI /mnt/@/boot/efi

# 7. Actualizar GRUB (Crucial)
# Esto obliga a GRUB a escanear el fstab actualizado y añadir 'rootflags=subvol=@' 
# a los parámetros de arranque del kernel. Sin esto, el sistema no iniciará.
chroot /mnt/@ grub-mkconfig -o /boot/grub/grub.cfg

# 8. Limpiar, desmontar y salir
umount -R /mnt
echo "Reorganización Btrfs completada exitosamente."