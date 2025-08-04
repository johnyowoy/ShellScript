#!/bin/bash
# Program:
#   1.安裝Container Runtime, CRI-O
#   2.安裝Kubernetes, kubelet, kubeadm, kubectl
#   3.建置與設定基本環境
#   4.設定Hostname, Firewall, SELinux
#   5.主要建立Master Node環境
# History:
#   2024-08-04 JINHAU, HUANG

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

# ======================================
# Setup the Kubernetes repository
# ======================================

# export KUBERNETES_VERSION=v1.30
# export CRIO_VERSION=v1.30

# Distributions using rpm packages
# Add the Kubernetes repository
# Kubernetes version 1.32
cat <<EOF > ~/kubernetes.repo
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.32/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.32/rpm/repodata/repomd.xml.key
exclude=kubelet kubeadm kubectl
EOF
sudo mv ~/kubernetes.repo /etc/yum.repos.d/kubernetes.repo

# Add the CRI-O repository
cat <<EOF > ~/cri-o.repo
[cri-o]
name=CRI-O
baseurl=https://download.opensuse.org/repositories/isv:/cri-o:/stable:/$CRIO_VERSION/rpm/
enabled=1
gpgcheck=1
gpgkey=https://download.opensuse.org/repositories/isv:/cri-o:/stable:/$CRIO_VERSION/rpm/repodata/repomd.xml.key
EOF
sudo mv ~/cri-o.repo /etc/yum.repos.d/cri-o.repo

sudo dnf check-update

# Install package dependencies from the official repositories
sudo dnf install -y container-selinux

# Install the packages
dnf install -y cri-o kubelet kubeadm kubectl
sudo systemctl enable --now kubelet

# Start CRI-O
sudo systemctl start crio.service

# Bootstrap a cluster
# disable swap
sudo swapoff -a
sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

# Container Runtimes
# Install and configure prerequisites
cd ~
touch k8s.conf
printf "br_netfilter\n" > ~/k8s.conf
sudo mv ~/k8s.conf /etc/modules-load.d/k8s.conf

# Load required kernel modules
sudo modprobe br_netfilter

# sysctl params required by setup, params persist across reboots
touch ~/k8s.conf
printf "net.ipv4.ip_forward = 1" >> ~/k8s.conf
sudo mv ~/k8s.conf /etc/sysctl.d/k8s.conf


# Apply sysctl params without reboot
sudo sysctl --system

# Verify that the br_netfilter, overlay modules are loaded by running below instructions
lsmod | grep br_netfilter >> K8sConfig.log
sudo sysctl net.ipv4.ip_forward >> K8sConfig.log
