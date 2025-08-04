#!/bin/bash
# Program:
#     Configuration Docker and Kubernetes Environment on Rocky Linux
#   1.安裝Container Runtime, Docker
#   2.安裝Kubernetes, kubelet, kubeadm, kubectl
#   3.建置與設定基本環境
#   4.設定Hostname, Firewall, SELinux
#   5.主要建立Master Node環境
# History:
#   2023-04-06 JinHau, Huang
#   2024-07-29 JinHau, Huang
#   2024-08-03 JINHAU, HUANG

# ======================================
# Prepare Hostname, Firewall and SELinux
# ======================================

# 設定Hostname
while true
do
    read -p "是否設定Hostname (Y/N): " yn
    if [ "${yn}" == "Y" ] || [ "${yn}" == "y" ]; then
        read -p "請輸入Hostname: " hostname
        hostnamectl set-hostname ${hostname}
        break
    elif [ "${yn}" == "N" ] || [ "${yn}" == "n" ]; then
        echo "OK, Continue..."
        break
    else
        echo "請輸入 Y/y 或 N/n"
    fi
done

read -p "請輸入Master node Hostname: " hostname01
read -p "請輸入Master node IP: " ip01
read -p "請輸入Worker node Hostname: " hostname02
read -p "請輸入Worker node IP: " ip02
read -p "請輸入Worker node Hostname: " hostname03
read -p "請輸入Worker node IP: " ip03
# 設定/etc/hosts
    sudo cat <<EOF >> /etc/hosts
${ip01} ${hostname01}
${ip02} ${hostname02}
${ip03} ${hostname03}
EOF

# Set SELinux in permissive mode (effectively disabling it)
sudo setenforce 0
sudo sed -i 's/^SELINUX=enforcing$/SELINUX=permissive/' /etc/selinux/config

# Set firewall rules on ports
sudo firewall-cmd --add-port=6443/tcp --permanent
sudo firewall-cmd --add-port=10250/tcp --permanent
sudo firewall-cmd --reload

# Add the Docker repository
sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo

# Install Docker Engine, containerd, and Docker Compose
# To install the latest version
sudo dnf -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker admin

# Start Docker
sudo systemctl start docker
sudo systemctl status docker

# disable swap
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

# Container Runtimes
# Install and configure prerequisites
cd ~
touch k8s.conf
printf "overlay\nbr_netfilter\n" > ~/k8s.conf
sudo mv ~/k8s.conf /etc/modules-load.d/k8s.conf

# Load required kernel modules
sudo modprobe overlay
sudo modprobe br_netfilter

rm -f ~/k8s.conf
# sysctl params required by setup, params persist across reboots
touch ~/k8s.conf
printf "net.bridge.bridge-nf-call-iptables  = 1" >> ~/k8s.conf
printf "\nnet.bridge.bridge-nf-call-ip6tables = 1" >> ~/k8s.conf
printf "\nnet.ipv4.ip_forward                 = 1" >> ~/k8s.conf
sudo mv ~/k8s.conf /etc/sysctl.d/k8s.conf


# Apply sysctl params without reboot
sudo sysctl --system

# Verify that the br_netfilter, overlay modules are loaded by running below instructions
lsmod | grep br_netfilter
lsmod | grep overlay

sudo sysctl net.bridge.bridge-nf-call-iptables net.bridge.bridge-nf-call-ip6tables net.ipv4.ip_forward

# ======================================
# Setup the Kubernetes repo
# ======================================

# Distributions using rpm packages
# Add the Kubernetes repository
# Kubernetes version 1.23.6-0
cat <<EOF > ~/kubernetes.repo
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.23.6-0/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.23.6-0/rpm/repodata/repomd.xml.key
exclude=kubelet kubeadm kubectl
EOF

sudo mv ~/kubernetes.repo /etc/yum.repos.d/kubernetes.repo

sudo dnf check-update

sudo dnf install -y kubelet kubeadm kubectl --disableexcludes=kubernetes
sudo systemctl enable --now kubelet

# Changing docker cgroups from cgroupsfs to systemd
cat <<EOF > ~/daemon.json
{
    "exec-opts": ["native.cgroupdriver=systemd"],
    "log-driver": "json-file",
    "log-opts": {
        "max-size": "100m"
    },
    "storage-driver": "overlay2"
}
EOF

sudo mv ~/daemon.json /etc/docker/daemon.json

sudo systemctl restart docker

sudo docker info | grep "Cgroup Driver:" >> ~/mydocker.log