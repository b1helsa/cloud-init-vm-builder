#!/bin/bash

set -e
vm_name="$1"
vm_ram="$2"
vm_vcpus="$3"
web_content="$4"
disk_path="./${vm_name}.qcow2"
cloud_init_iso="./${vm_name}-cloud-init.iso"
base_image="./jammy-server-cloudimg-amd64.img"

echo "---Создание Ubuntu VM----"

if [ ! -f "$base_image" ]; then
	echo "Ошибка: скачайте образ jammy-server-cloudimg-amd64.img"
	exit 1
fi


echo "1. Создаем диск" 
cp "$base_image" "$disk_path"


echo "2. Создаем конфигурацию"
cat > user-data << EOF
#cloud-config
password: ubuntu
chpasswd: { expire: False }
ssh_pwauth: True
hostname: ubuntu

packages:
  -nginx
runcmd:
  - echo "$web_content" > /var/www/html/index.html
  - systemctl start nginx
# Автоматическая настройка сети
network:
  version: 2
  renderer: networkd
  ethernets:
    enp1s0:
      dhcp4: true
      dhcp6: true
      optional: false
    eth0:
      dhcp4: true
      dhcp6: true
      optional: false


EOF


cat >meta-data<<EOF
instance-id:ubuntu-auto-network
local-hostname: ubuntu
EOF

#Переключимся в system
export LIBVIRT_DEFAULT_URI="qemu:///system"

genisoimage -output "$cloud_init_iso" -volid cidata -joliet -rock user-data meta-data


echo "3. Создаем ВМ "
virt-install --name "$vm_name" \
  --ram "$vm_ram"\
  --vcpus "$vm_vcpus" \
  --osinfo ubuntu22.04 \
  --disk path=./"$disk_path",format=qcow2 \
  --disk path="$cloud_init_iso",device=cdrom \
  --network network=default,model=virtio \
  --import \
  --noautoconsole

echo ""
echo "Ждем получение IP 30 sec"
sleep 30

IP=$(virsh domifaddr "$VM_NAME" 2>/dev/null | grep ipv4 | awk '{print $4}' | cut -d'/' \
-f1 | head -1

echo " Веб-сайт: http://$IP"
