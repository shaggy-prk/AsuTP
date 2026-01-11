#!/bin/bash

#set -x

apt-get update && apt-get dist-upgrade -y
apt-get install git wget tmux chrony nano zabbix-agent2 docker-engine docker-compose -y

#Переименовываем конфиг по умолчанию и создаем свой
mv /etc/docker/daemon.json /etc/docker/daemon.json_old
# docker
>/etc/docker/daemon.json
cat <<EOF > /etc/docker/daemon.json
{
        "registry-mirrors" : ["https://dockerhub.timeweb.cloud","https://mirror.gcr.io"],
        "insecure-registries" : ["10.11.37.50:5000","docker-registry-machine-name:443","docker-registry-machine-name:80","0.0.0.0/0"],
        "init-path": "/usr/bin/tini",
        "userland-proxy-path": "/usr/bin/docker-proxy",
        "default-runtime": "docker-runc",
        "live-restore": true,
        "log-driver": "journald",
        "runtimes": {
                "docker-runc": {
                        "path": "/usr/bin/runc"
                }
        },
        "default-ulimits": {
                "nofile": {
                "Name": "nofile",
                "Hard": 64000,
                "Soft": 64000
                }
        },
        "storage-driver": "overlay2"
}
EOF


echo -e "\033[32m Нажмите какой мини ПК АСУТП будем настраивать\033[0m"
echo "[1], PC1-asutp"
echo "[2], PC2-asutp"
read Key

while true; do
echo "Укажите IP адрес:"
 read ip
    if [ -z $ip ]; then
       echo "Не найден ни один IP адрес для настройки!"
    fi
       echo "$ip"
       break
done



echo "Укажите Имя локации"
read hostname

#Ждем выбор для настройки
case "$Key" in


1)
    echo -e "\033[33mВыбрана настройка PC1 Hostname $hostname\033[0m"

    echo "pc1-asutp-$hostname" >/etc/hostname
gwPC1=`echo $ip | awk -F"." '{print $1"."$2"."$3"."1}'`


>/opt/docker-compose.yml
cat <<EOF > /opt/docker-compose.yml
services:
  flowmeter:
    container_name: flowmeter
    image: 10.11.37.50:5000/nodered:latest
    restart: unless-stopped
    volumes:
      - flowmeter:/data
    ports:
      - "1880:1880"
volumes:
  flowmeter:
    driver: local
networks:
  default:
EOF

echo "===== Запускаем сервис Docker ====="
systemctl enable --now docker


echo "===== Запускаем контейнер Docker ====="
cd /opt/ && docker-compose up -d


#VLAN-175
mkdir /etc/net/ifaces/enp45s0.175
>/etc/net/ifaces/enp45s0.175/options
cat <<EOF > /etc/net/ifaces/enp45s0.175/options
BOOTPROTO=static
CONFIG_WIRELESS=no
CONFIG_IPV4=yes
HOST=enp45s0
ONBOOT=yes
TYPE=vlan
VID=175
EOF

#VLAN-177
mkdir /etc/net/ifaces/enp45s0.177
>/etc/net/ifaces/enp45s0.177/options
cat <<EOF > /etc/net/ifaces/enp45s0.177/options
BOOTPROTO=static
CONFIG_WIRELESS=no
CONFIG_IPV4=yes
HOST=enp45s0
ONBOOT=yes
TYPE=vlan
VID=177
EOF


#VLAN-191 без тега
mkdir /etc/net/ifaces/enp46s0
>/etc/net/ifaces/enp46s0/options
cat <<EOF > /etc/net/ifaces/enp46s0/options
TYPE=eth
CONFIG_WIRELESS=no
BOOTPROTO=static
SYSTEMD_BOOTPROTO=static
CONFIG_IPV4=yes
DISABLED=no
NM_CONTROLLED=no
SYSTEMD_CONTROLLED=no
EOF


    echo "$ip/24" >/etc/net/ifaces/enp46s0/ipv4address

    echo "$gwPC1" >/etc/net/ifaces/enp46s0/ipv4route
    echo "$gwPC1" >/etc/net/ifaces/enp46s0/resolv


    echo -e "\033[31m ====== Настройка завершена ====== \033[0m"
    echo -e "\033[31m Имя PC - pc1-asutp-$hostname \033[0m"
    echo -e "\033[31m IP адрес - $ip/24 \033[0m"
    echo -e "\033[31m GW адрес - $gwPC1 \033[0m"
    echo -e "\033[31m DNS адрес - $gwPC1 \033[0m"
;;




2)
    echo -e "\033[33m Выбрана настройка PC2 Hostname $hostname \033[0m"

    echo "pc2-asutp-$hostname" >/etc/hostname
gwPC2=`echo $ip | awk -F"." '{print $1"."$2"."$3"."1}'`

#docker
>/opt/docker-compose.yml
cat <<EOF > /opt/docker-compose.yml
version: "3.5"
volumes:
  data:
    driver: local
services:
  vmagent:
    container_name: vmagent
    image: victoriametrics/vmagent
    restart: unless-stopped
    ports:
      - 8429:8429
    command:
      - "--remoteWrite.label=plant=$hostname"
      - "--remoteWrite.url=http://10.11.37.50:8428/api/v1/write"
  nodered:
    container_name: nodered
    image: 10.11.37.50:5000/nodered:latest
    restart: unless-stopped
    volumes:
      -  data:/data
    ports:
      - "1880:1880"
      - "3000:3000/udp"
EOF

echo "===== Запускаем сервис Docker ====="
systemctl enable --now docker


echo "===== Запускаем контейнер Docker ====="
    cd /opt/ && docker-compose up -d



#VLAN-192 без тега
>/etc/net/ifaces/enp45s0/options
cat <<EOF > /etc/net/ifaces/enp45s0/options
TYPE=eth
CONFIG_WIRELESS=no
BOOTPROTO=static
SYSTEMD_BOOTPROTO=static
CONFIG_IPV4=yes
DISABLED=no
NM_CONTROLLED=no
SYSTEMD_CONTROLLED=no
EOF


    echo "$ip/24" >/etc/net/ifaces/enp45s0/ipv4address

    echo "$gwPC2" >/etc/net/ifaces/enp45s0/ipv4route
    echo "$gwPC2" >/etc/net/ifaces/enp45s0/resolv

    echo -e "\033[31m ====== Настройка завершена ======"
    echo -e "\033[31m Имя PC - pc2-asutp-$hostname"
    echo -e "\033[31m IP адрес - $ip/24"
    echo -e "\033[31m GW адрес - $gwPC2"
    echo -e "\033[31m DNS адрес - $gwPC2"
    ;;
esac

sleep 10

#Перезагрузка
systemctl reboot

