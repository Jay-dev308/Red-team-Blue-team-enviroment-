#!/bin/bash
#
# Red Team Pentest Tools Installer for Arch Linux
# 适用于 Arch Linux / Manjaro / EndeavourOS 等 Arch 系发行版
# Run: sudo bash install_redteam_tools_arch.sh
#
# 前置条件: 需要安装 yay (AUR helper)，脚本会自动检测并安装

set -e
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${RED}[!]${NC} $1"; }

TOOLS_DIR="/opt/tools"

# 确保 yay AUR helper 可用
if ! command -v yay &>/dev/null; then
    log "Installing yay (AUR helper)..."
    pacman -S --needed --noconfirm git base-devel 2>/dev/null
    git clone https://aur.archlinux.org/yay-bin.git /tmp/yay-bin 2>/dev/null || true
    cd /tmp/yay-bin && makepkg -si --noconfirm 2>/dev/null || warn "yay install failed — AUR packages will be skipped"
fi

# ============================================================
# 0. Dependencies & Dev tools
# ============================================================
log "Updating system and installing base dependencies..."
pacman -Syu --noconfirm

pacman -S --needed --noconfirm \
    git curl wget unzip zip \
    python python-pip python-pipx python-virtualenv \
    ruby rubygems go rust \
    openssl zlib libpcap \
    curl libffi postgresql-libs \
    make cmake gcc pkg-config \
    tmux proxychains-ng tor

# ============================================================
# 1. Network Recon & Scanning
# ============================================================
log "=== Installing Network Recon Tools ==="

pacman -S --needed --noconfirm \
    nmap openbsd-netcat bind-tools whois \
    masscan tcpdump traceroute \
    netdiscover

# 以下工具在 AUR
yay -S --needed --noconfirm dnsrecon fierce 2>/dev/null || warn "dnsrecon/fierce from AUR failed"

# RustScan (fast port scanner)
log "Building RustScan..."
cargo install rustscan 2>/dev/null || warn "RustScan cargo install failed"

# ============================================================
# 2. Web Application Testing
# ============================================================
log "=== Installing Web App Testing Tools ==="

# 官方仓库或 community
pacman -S --needed --noconfirm sqlmap

# 以下在 AUR
yay -S --needed --noconfirm \
    gobuster ffuf wfuzz nikto whatweb dirb wapiti 2>/dev/null || \
    warn "Some web tools from AUR failed — install manually with yay"

# Burp Suite Community
log "Installing Burp Suite Community..."
BURP_URL="https://portswigger-cdn.net/burp/releases/download?product=community&version=2025.12.2&type=Linux"
wget -qO /tmp/burpsuite_installer.sh "$BURP_URL" || warn "Burp Suite download failed - install manually from portswigger.net"
if [ -f /tmp/burpsuite_installer.sh ]; then
    chmod +x /tmp/burpsuite_installer.sh
    /tmp/burpsuite_installer.sh -q || warn "Burp install failed"
fi

# Feroxbuster (fast recursive content discovery)
cargo install feroxbuster 2>/dev/null || warn "Feroxbuster cargo install failed"

# Nuclei (vulnerability scanner)
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest 2>/dev/null || true
pacman -S --needed --noconfirm nuclei 2>/dev/null || \
    yay -S --needed --noconfirm nuclei 2>/dev/null || warn "Nuclei not found"

# ============================================================
# 3. Password Attacks
# ============================================================
log "=== Installing Password Attack Tools ==="

pacman -S --needed --noconfirm \
    hydra john hashcat hashcat-utils

yay -S --needed --noconfirm crunch cewl seclists 2>/dev/null || \
    warn "crunch/cewl/seclists from AUR failed"

# Update wordlists
mkdir -p /usr/share/wordlists/
if [ ! -f /usr/share/wordlists/rockyou.txt ]; then
    gunzip /usr/share/wordlists/rockyou.txt.gz 2>/dev/null || \
        warn "rockyou.txt not found — install seclists from AUR"
fi

# ============================================================
# 4. Windows / Active Directory
# ============================================================
log "=== Installing AD Attack Tools ==="

# Impacket & related
pip3 install --break-system-packages impacket crackmapexec ldapdomaindump \
    bloodhound-python pywerview evil-winrm 2>/dev/null || \
    pip3 install impacket crackmapexec ldapdomaindump \
    bloodhound-python pywerview evil-winrm || warn "Some pip packages failed"

# NetExec (CrackMapExec successor)
pip3 install --break-system-packages netexec 2>/dev/null || \
    pip3 install netexec 2>/dev/null || true

# Responder
git clone https://github.com/lgandx/Responder.git "$TOOLS_DIR/Responder" 2>/dev/null || true
yay -S --needed --noconfirm responder 2>/dev/null || true

# BloodHound CE
log "Installing BloodHound CE..."
BLOODHOUND_URL=$(curl -s https://api.github.com/repos/SpecterOps/BloodHound/releases/latest | grep browser_download_url | grep linux-x64 | head -1 | cut -d'"' -f4)
if [ -n "$BLOODHOUND_URL" ]; then
    wget -qO /tmp/bloodhound.zip "$BLOODHOUND_URL" 2>/dev/null
    unzip -o /tmp/bloodhound.zip -d /opt/bloodhound/ 2>/dev/null
    chmod +x /opt/bloodhound/BloodHound 2>/dev/null || true
else
    warn "BloodHound CE download failed - install manually"
fi

# Mimikatz
mkdir -p "$TOOLS_DIR/mimikatz"
wget -qO "$TOOLS_DIR/mimikatz/mimikatz_trunk.7z" "https://github.com/gentilkiwi/mimikatz/releases/latest/download/mimikatz_trunk.7z" 2>/dev/null || warn "Mimikatz download failed"

# SharpHound, Rubeus, Certify etc - SharpCollection
git clone https://github.com/Flangvik/SharpCollection.git "$TOOLS_DIR/SharpCollection" 2>/dev/null || true

# ============================================================
# 5. Network Sniffing & MITM
# ============================================================
log "=== Installing Network Sniffing Tools ==="

pacman -S --needed --noconfirm \
    wireshark-cli wireshark-qt tcpdump ettercap-gtk

yay -S --needed --noconfirm \
    dsniff sslstrip fragrouter 2>/dev/null || warn "Some MITM tools from AUR failed"

# Bettercap
pacman -S --needed --noconfirm bettercap 2>/dev/null || \
    yay -S --needed --noconfirm bettercap 2>/dev/null || \
    warn "Bettercap install failed"
yay -S --needed --noconfirm bettercap-ui 2>/dev/null || true

# ============================================================
# 6. Wireless Testing
# ============================================================
log "=== Installing Wireless Tools ==="

pacman -S --needed --noconfirm \
    aircrack-ng kismet

yay -S --needed --noconfirm \
    hcxtools hcxdumptool reaver-wps-fork-t6x cowpatty bully pixiewps 2>/dev/null || \
    warn "Some wireless tools from AUR failed"

# ============================================================
# 7. Exploitation Frameworks
# ============================================================
log "=== Installing Exploitation Tools ==="

# Metasploit
pacman -S --needed --noconfirm metasploit 2>/dev/null || \
    yay -S --needed --noconfirm metasploit 2>/dev/null || \
    warn "Metasploit not in repos — install manually"

# ExploitDB / searchsploit
yay -S --needed --noconfirm exploitdb 2>/dev/null || true
if ! command -v searchsploit &>/dev/null; then
    git clone https://github.com/offensive-security/exploitdb.git /opt/exploitdb 2>/dev/null || true
    ln -sf /opt/exploitdb/searchsploit /usr/local/bin/searchsploit 2>/dev/null || true
fi

# ============================================================
# 8. Post-Exploitation / C2
# ============================================================
log "=== Installing Post-Exploitation / C2 Tools ==="

# Empire / Starkiller
git clone https://github.com/BC-SECURITY/Empire.git "$TOOLS_DIR/Empire" 2>/dev/null || warn "Empire clone failed"
if [ -d "$TOOLS_DIR/Empire" ]; then
    cd "$TOOLS_DIR/Empire" && bash ./setup/install.sh 2>/dev/null || warn "Empire setup failed"
fi

# PwnCat
pip3 install --break-system-packages pwncat-cs 2>/dev/null || \
    pip3 install pwncat-cs 2>/dev/null || warn "pwncat-cs install failed"

# Covenant (requires dotnet)
if command -v dotnet &>/dev/null; then
    git clone https://github.com/cobbr/Covenant.git "$TOOLS_DIR/Covenant" 2>/dev/null || true
    if [ -d "$TOOLS_DIR/Covenant/Covenant" ]; then
        cd "$TOOLS_DIR/Covenant/Covenant" && dotnet build 2>/dev/null || warn "Covenant build failed"
    fi
else
    warn "Skipping Covenant - requires .NET SDK (pacman -S dotnet-sdk)"
fi

# Sliver (C2 framework)
curl https://sliver.sh/install 2>/dev/null | bash 2>/dev/null || warn "Sliver install failed"

# Ligolo-ng (tunneling)
LIGOLO_VERSION=$(curl -s https://api.github.com/repos/nicocha30/ligolo-ng/releases/latest | grep tag_name | cut -d'"' -f4)
if [ -n "$LIGOLO_VERSION" ]; then
    wget -q "https://github.com/nicocha30/ligolo-ng/releases/download/${LIGOLO_VERSION}/ligolo-ng_proxy_${LIGOLO_VERSION}_linux_amd64.tar.gz" -O /tmp/ligolo-proxy.tar.gz
    wget -q "https://github.com/nicocha30/ligolo-ng/releases/download/${LIGOLO_VERSION}/ligolo-ng_agent_${LIGOLO_VERSION}_linux_amd64.tar.gz" -O /tmp/ligolo-agent.tar.gz
    mkdir -p "$TOOLS_DIR/ligolo-ng"
    tar -xzf /tmp/ligolo-proxy.tar.gz -C "$TOOLS_DIR/ligolo-ng/"
    tar -xzf /tmp/ligolo-agent.tar.gz -C "$TOOLS_DIR/ligolo-ng/"
fi

# Chisel (tunneling)
go install github.com/jpillora/chisel@latest 2>/dev/null || warn "chisel go install failed"

# ============================================================
# 9. Misc / Utility Tools
# ============================================================
log "=== Installing Misc Tools ==="

# SecLists
git clone https://github.com/danielmiessler/SecLists.git /usr/share/seclists 2>/dev/null || true

# PayloadsAllTheThings
git clone https://github.com/swisskyrepo/PayloadsAllTheThings.git "$TOOLS_DIR/PayloadsAllTheThings" 2>/dev/null || true

# PEASS-ng (privilege escalation check scripts)
git clone https://github.com/peass-ng/PEASS-ng.git "$TOOLS_DIR/PEASS-ng" 2>/dev/null || true

# LinPEAS / WinPEAS
mkdir -p "$TOOLS_DIR/peass"
wget -qO "$TOOLS_DIR/peass/linpeas.sh" "https://github.com/peass-ng/PEASS-ng/releases/latest/download/linpeas.sh" 2>/dev/null || true
wget -qO "$TOOLS_DIR/peass/winPEASx64.exe" "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASx64.exe" 2>/dev/null || true
wget -qO "$TOOLS_DIR/peass/winPEASx86.exe" "https://github.com/peass-ng/PEASS-ng/releases/latest/download/winPEASx86.exe" 2>/dev/null || true

# ============================================================
# Cleanup
# ============================================================
log "=== Cleaning up ==="
pacman -Scc --noconfirm 2>/dev/null || true

# ============================================================
# Summary
# ============================================================
echo ""
echo -e "${GREEN}=========================================="
echo "  RED TEAM TOOLS INSTALLATION COMPLETE"
echo "  (Arch Linux)"
echo "==========================================${NC}"
echo ""
echo "Tool locations:"
echo "  Metasploit:    msfconsole"
echo "  Tools dir:     $TOOLS_DIR"
echo "  Wordlists:     /usr/share/wordlists/"
echo "  SecLists:      /usr/share/seclists/"
echo ""
echo "Quick verify:"
for tool in nmap masscan gobuster ffuf nikto sqlmap hydra john hashcat \
    aircrack-ng tcpdump wireshark bettercap \
    msfconsole nuclei rustscan feroxbuster; do
    if command -v "$tool" &>/dev/null; then
        echo -e "  ${GREEN}[OK]${NC} $tool"
    else
        echo -e "  ${RED}[--]${NC} $tool (not found)"
    fi
done
echo ""
echo "Done. Some tools may need manual setup or .NET/go paths in \$PATH."
echo "Heads up: run 'source ~/.profile' or re-login for PATH updates."
echo ""
echo "Arch-specific notes:"
echo "  - Wireshark: 将用户加入 wireshark 组才能抓包: usermod -aG wireshark \$USER"
echo "  - Go 工具: 确保 ~/go/bin 在 \$PATH 中"
echo "  - AUR 工具: 如有缺失请手动 yay -S <包名>"
