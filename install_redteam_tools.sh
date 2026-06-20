#!/bin/bash
#
# Red Team Pentest Tools Installer for Ubuntu
# Run: sudo bash install_redteam_tools.sh
#

set -e
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${RED}[!]${NC} $1"; }

TOOLS_DIR="/opt/tools"

# ============================================================
# 0. Dependencies & Dev tools
# ============================================================
log "Updating package lists..."
apt update -y

log "Installing base dependencies..."
apt install -y \
    build-essential git curl wget unzip zip \
    python3 python3-pip python3-venv python3-dev \
    ruby ruby-dev golang-go rustc cargo \
    openssl libssl-dev zlib1g-dev libpcap-dev \
    libcurl4-openssl-dev libpq-dev libffi-dev \
    make cmake gcc g++ pkg-config \
    tmux screen proxychains4 tor

# ============================================================
# 1. Network Recon & Scanning
# ============================================================
log "=== Installing Network Recon Tools ==="

apt install -y nmap netcat-openbsd dnsutils whois \
    masscan tcpdump traceroute snmp \
    dnsrecon fierce netdiscover

# RustScan (fast port scanner)
cargo install rustscan

# ============================================================
# 2. Web Application Testing
# ============================================================
log "=== Installing Web App Testing Tools ==="

apt install -y gobuster ffuf wfuzz nikto whatweb \
    dirb dirbuster wapiti skipfish

# SQLMap
apt install -y sqlmap

# Burp Suite Community
log "Installing Burp Suite Community..."
BURP_URL="https://portswigger-cdn.net/burp/releases/download?product=community&version=2025.12.2&type=Linux"
wget -qO /tmp/burpsuite_installer.sh "$BURP_URL" || warn "Burp Suite download failed - install manually from portswigger.net"
if [ -f /tmp/burpsuite_installer.sh ]; then
    chmod +x /tmp/burpsuite_installer.sh
    /tmp/burpsuite_installer.sh -q || warn "Burp install failed"
fi

# Feroxbuster (fast recursive content discovery)
cargo install feroxbuster

# Nuclei (vulnerability scanner)
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest 2>/dev/null || warn "nuclei via go failed - install via apt: nuclei"
apt install -y nuclei || true

# ============================================================
# 3. Password Attacks
# ============================================================
log "=== Installing Password Attack Tools ==="

apt install -y hydra john hashcat hashcat-nvidia hashcat-data \
    crunch cewl wordlist seclists

# Update wordlists
mkdir -p /usr/share/wordlists/
if [ ! -f /usr/share/wordlists/rockyou.txt ]; then
    gunzip /usr/share/wordlists/rockyou.txt.gz 2>/dev/null || true
fi

# ============================================================
# 4. Windows / Active Directory
# ============================================================
log "=== Installing AD Attack Tools ==="

# Impacket
pip3 install --break-system-packages impacket crackmapexec ldapdomaindump \
    bloodhound-python pywerview nxc evil-winrm 2>/dev/null || \
    pip3 install impacket crackmapexec ldapdomaindump \
    bloodhound-python pywerview nxc evil-winrm || warn "Some pip packages failed"

# NetExec (CrackMapExec successor)
pip3 install --break-system-packages netexec 2>/dev/null || true

# Responder
git clone https://github.com/lgandx/Responder.git "$TOOLS_DIR/Responder" 2>/dev/null || true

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

apt install -y wireshark tshark tcpdump ettercap-common \
    bettercap dsniff arpspoof fragrouter sslstrip

# Bettercap UI
apt install -y bettercap-ui || true

# ============================================================
# 6. Wireless Testing
# ============================================================
log "=== Installing Wireless Tools ==="

apt install -y aircrack-ng hcxtools hcxdumptool reaver \
    kismet cowpatty bully pixiewps

# ============================================================
# 7. Exploitation Frameworks
# ============================================================
log "=== Installing Exploitation Tools ==="

# Metasploit
log "Installing Metasploit..."
curl https://raw.githubusercontent.com/rapid7/metasploit-omnibus/master/config/templates/metasploit-framework-wrappers/msfupdate.erb > /tmp/msfinstall 2>/dev/null || true
if [ -s /tmp/msfinstall ]; then
    chmod 755 /tmp/msfinstall && /tmp/msfinstall || warn "Metasploit install failed"
else
    apt install -y metasploit-framework || warn "Metasploit not in repos"
fi

# ExploitDB / searchsploit
apt install -y exploitdb exploitsploit 2>/dev/null || true
# Fallback: clone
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
    warn "Skipping Covenant - requires .NET SDK (install manually)"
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

# Default installed tools finish-up
log "=== Cleaning up ==="
apt autoremove -y 2>/dev/null || true
apt autoclean -y 2>/dev/null || true

# ============================================================
# Summary
# ============================================================
echo ""
echo -e "${GREEN}=========================================="
echo "  RED TEAM TOOLS INSTALLATION COMPLETE"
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
    aircrack-ng tcpdump wireshark bettercap impacket searchsploit \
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
