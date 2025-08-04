#!/bin/bash
# Program:
#       Ansible Setup
#       安裝與設定Ansible
# History:
#     2025-08-01 JinHau, Huang

# 安裝依賴套件(編譯器與開發工具)
if rpm -q wget >/dev/null 2>&1; then
    echo "OK: wget installed"
else
    echo "Installing wget..."
    sudo dnf install -y wget
fi

sudo dnf install -y vim net-tools sshpass
sudo dnf groupinstall "Development Tools" -y
sudo dnf install gcc openssl-devel bzip2-devel libffi-devel zlib-devel xz-devel readline-devel sqlite-devel wget make -y

# 安裝Python3與pip3
sudo mkdir -p /opt/python3
cd /opt/python3
sudo wget https://www.python.org/ftp/python/3.14.0/Python-3.14.0rc1.tgz
sudo tar xvf Python-3.14.0rc1.tgz
cd Python-3.14.0rc1
sudo ./configure --enable-optimizations
sudo make -j$(nproc)
sudo make altinstall
# =============================================
# make altinstall 而不是 make install
# 防止覆蓋系統內建的 /usr/bin/python（通常是 python2 或 python3.6/3.9）
# altinstall 會裝到 /usr/local/bin/python3.14
# =============================================

# 驗證Python3安裝結果
/usr/local/bin/python3.14 --version
# 建立軟連結
sudo ln -s /usr/local/bin/python3.14 /usr/bin/python3.14

cd ~

# 設定Python3的環境變數
if grep '^alias py=' ~/.bash_profile >/dev/null; then
    echo "OK: ~/.bash_profile alias py already exists"
else
    echo "Setting alias for Python3 in ~/.bash_profile"
    sed -i 'a alias py="python3.14"' ~/.bash_profile
    source ~/.bash_profile
    echo "OK: ~/.bash_profile updated"
fi

# 安裝pip3
py -m pip install --user pipx
py -m pipx ensurepath

# 安裝Ansible
if py -m pip list | grep ansible >/dev/null; then
    echo "OK: Ansible already installed"
else
    echo "Installing Ansible..."
    py -m pip install ansible
fi
