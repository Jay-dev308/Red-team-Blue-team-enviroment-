#!/bin/bash
#
# Blue Team Defense Tools Installer for Arch Linux
# 适用于 Arch Linux / Manjaro / EndeavourOS 等 Arch 系发行版
# Run: sudo bash install_blueteam_tools_arch.sh
#
# 前置条件: 需要安装 yay (AUR helper)，脚本会自动检测并安装

set -e
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${GREEN}[+]${NC} $1"; }
warn() { echo -e "${RED}[!]${NC} $1"; }
info() { echo -e "${BLUE}[*]${NC} $1"; }

TOOLS_DIR="/opt/defense"
mkdir -p "$TOOLS_DIR"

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
    openssl zlib libpcap libnfnetlink libnetfilter_queue \
    libmnl libyaml postgresql-libs curl libffi \
    make cmake gcc pkg-config automake autoconf libtool \
    flex bison tmux jq net-tools

# ============================================================
# 1. IDS / IPS — Network Intrusion Detection
# ============================================================
log "=== Installing IDS/IPS Tools ==="

# Snort
pacman -S --needed --noconfirm snort 2>/dev/null || \
    yay -S --needed --noconfirm snort 2>/dev/null || \
    warn "Snort install failed — install manually from AUR"
info "Snort installed. Edit /etc/snort/snort.conf and run: snort -T -c /etc/snort/snort.conf"

# Suricata (modern alternative)
pacman -S --needed --noconfirm suricata 2>/dev/null || warn "Suricata install failed"
if command -v suricata-update &>/dev/null; then
    suricata-update 2>/dev/null || true
    suricata-update enable-source et/open 2>/dev/null || true
    suricata-update 2>/dev/null || true
fi
systemctl enable suricata 2>/dev/null || true

# Zeek (formerly Bro) — network security monitor
pacman -S --needed --noconfirm zeek 2>/dev/null || \
    yay -S --needed --noconfirm zeek-lts 2>/dev/null || \
    warn "Zeek install failed"
if [ ! -d "/opt/zeek" ] && ! command -v zeek &>/dev/null; then
    info "Installing Zeek from source..."
    wget -qO /tmp/zeek.tar.gz "https://download.zeek.org/zeek-6.0.5.tar.gz" 2>/dev/null || true
    if [ -f /tmp/zeek.tar.gz ]; then
        tar -xzf /tmp/zeek.tar.gz -C /tmp/
        cd /tmp/zeek-* 2>/dev/null
        ./configure --prefix=/opt/zeek 2>/dev/null && make -j"$(nproc)" 2>/dev/null && make install 2>/dev/null || warn "Zeek source build failed"
    fi
fi

# ============================================================
# 2. SIEM / Log Management
# ============================================================
log "=== Installing SIEM / Log Management ==="

# Wazuh (SIEM + XDR)
info "Installing Wazuh..."
pacman -S --needed --noconfirm wazuh-manager 2>/dev/null || \
    yay -S --needed --noconfirm wazuh-manager wazuh-indexer wazuh-dashboard 2>/dev/null || \
    warn "Wazuh install failed — install manually from wazuh.com"

# Elasticsearch + Kibana (ELK stack)
info "Installing Elasticsearch & Kibana..."
yay -S --needed --noconfirm elasticsearch kibana filebeat 2>/dev/null || \
    warn "ELK stack install failed — install manually from AUR or elastic.co"
systemctl daemon-reload 2>/dev/null || true

# ============================================================
# 3. Endpoint Security
# ============================================================
log "=== Installing Endpoint Security Tools ==="

# osquery (endpoint visibility)
yay -S --needed --noconfirm osquery 2>/dev/null || warn "osquery install failed"

# ClamAV (antivirus)
pacman -S --needed --noconfirm clamav || warn "ClamAV install failed"
if command -v freshclam &>/dev/null; then
    freshclam 2>/dev/null || warn "freshclam update failed"
fi
systemctl enable clamav-daemon 2>/dev/null || true
systemctl enable clamav-freshclam 2>/dev/null || true

# Rootkit detection
pacman -S --needed --noconfirm chkrootkit rkhunter 2>/dev/null || \
    yay -S --needed --noconfirm chkrootkit rkhunter 2>/dev/null || warn "Rootkit detection tools not found"

# AIDE (file integrity monitoring)
pacman -S --needed --noconfirm aide || warn "AIDE install failed"
if ! command -v aideinit &>/dev/null && command -v aide &>/dev/null; then
    aide -i 2>/dev/null || warn "AIDE init failed"
    mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db 2>/dev/null || true
fi

# Lynis (security auditing)
yay -S --needed --noconfirm lynis 2>/dev/null || \
    pacman -S --needed --noconfirm lynis 2>/dev/null || warn "Lynis install failed"

# ============================================================
# 4. Network Defense & Monitoring
# ============================================================
log "=== Installing Network Defense Tools ==="

# ntopng (network traffic monitor)
yay -S --needed --noconfirm ntopng 2>/dev/null || warn "ntopng install failed"

# nfdump (netflow collector)
pacman -S --needed --noconfirm nfdump || true

# arpwatch (ARP spoofing detection)
pacman -S --needed --noconfirm arpwatch 2>/dev/null || \
    yay -S --needed --noconfirm arpwatch 2>/dev/null || true

# 防火墙
pacman -S --needed --noconfirm nftables ufw gufw 2>/dev/null || true

# fail2ban (brute-force protection)
pacman -S --needed --noconfirm fail2ban 2>/dev/null || warn "fail2ban install failed"
systemctl enable fail2ban 2>/dev/null || true

# SSHGuard (alternative brute-force protection)
pacman -S --needed --noconfirm sshguard 2>/dev/null || true

# ============================================================
# 5. Vulnerability Management
# ============================================================
log "=== Installing Vulnerability Management Tools ==="

# nuclei (CVE scanning)
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest 2>/dev/null || true
pacman -S --needed --noconfirm nuclei 2>/dev/null || \
    yay -S --needed --noconfirm nuclei 2>/dev/null || true

# Trivy (container/image vulnerability scanner)
pacman -S --needed --noconfirm trivy 2>/dev/null || \
    yay -S --needed --noconfirm trivy 2>/dev/null || warn "Trivy install failed"

# Grype (vulnerability scanner for containers)
curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin 2>/dev/null || true

# OpenVAS / Greenbone Vulnerability Manager
info "Installing OpenVAS/GVM (this may take a while)..."
yay -S --needed --noconfirm gvm 2>/dev/null || warn "GVM not in AUR — install manually"
if command -v gvm-setup &>/dev/null; then
    gvm-setup 2>/dev/null || warn "GVM setup failed — run 'gvm-setup' manually"
fi

# ============================================================
# 6. Threat Intelligence
# ============================================================
log "=== Installing Threat Intelligence Tools ==="

# MISP
info "Installing MISP..."
wget -qO /tmp/INSTALL.sh "https://raw.githubusercontent.com/MISP/MISP/2.5/INSTALL/INSTALL.sh" 2>/dev/null || true
if [ -f /tmp/INSTALL.sh ]; then
    chmod +x /tmp/INSTALL.sh
    bash /tmp/INSTALL.sh -A 2>/dev/null || warn "MISP auto-install failed — install manually from misp-project.org"
fi

# SpiderFoot (OSINT automation)
yay -S --needed --noconfirm spiderfoot 2>/dev/null || \
    pip3 install --break-system-packages spiderfoot 2>/dev/null || \
    pip3 install spiderfoot 2>/dev/null || warn "SpiderFoot install failed"

# Yeti (Threat Intelligence platform)
git clone https://github.com/yeti-platform/yeti.git "$TOOLS_DIR/yeti" 2>/dev/null || true

# Maltego
info "Maltego requires manual download from maltego.com"

# AbuseIPDB / AlienVault OTX CLI
pip3 install --break-system-packages OTXv2 2>/dev/null || pip3 install OTXv2 2>/dev/null || true

# ============================================================
# 7. Forensics & Incident Response
# ============================================================
log "=== Installing Forensics & IR Tools ==="

# Sleuth Kit / Autopsy
pacman -S --needed --noconfirm sleuthkit || warn "Sleuth Kit install failed"
yay -S --needed --noconfirm autopsy 2>/dev/null || warn "Autopsy not in repos"

# Volatility 3 (memory forensics)
pip3 install --break-system-packages volatility3 2>/dev/null || \
    pip3 install volatility3 2>/dev/null || warn "volatility3 install failed"
if ! command -v vol &>/dev/null; then
    git clone https://github.com/volatilityfoundation/volatility3.git "$TOOLS_DIR/volatility3" 2>/dev/null || true
fi

# Plaso / log2timeline (timeline analysis)
pip3 install --break-system-packages plaso 2>/dev/null || \
    pip3 install plaso 2>/dev/null || warn "plaso install failed"

# Foremost / TestDisk (file carving & recovery)
pacman -S --needed --noconfirm foremost testdisk || warn "file carving tools failed"
yay -S --needed --noconfirm scalpel magicrescue 2>/dev/null || true

# binwalk (firmware analysis)
pacman -S --needed --noconfirm binwalk || true

# ============================================================
# 8. Malware Analysis
# ============================================================
log "=== Installing Malware Analysis Tools ==="

# YARA
pacman -S --needed --noconfirm yara || pip3 install --break-system-packages yara-python 2>/dev/null || \
    pip3 install yara-python 2>/dev/null || true

# radare2 (reverse engineering)
pacman -S --needed --noconfirm radare2 2>/dev/null || true

# Capa (FLARE team — detect capabilities in executables)
pip3 install --break-system-packages flare-capa 2>/dev/null || \
    pip3 install flare-capa 2>/dev/null || warn "capa install failed"

# FLOSS (strings extraction)
pip3 install --break-system-packages flare-floss 2>/dev/null || \
    pip3 install flare-floss 2>/dev/null || warn "floss install failed"

# Cuckoo Sandbox dependencies
pacman -S --needed --noconfirm python-virtualenv libvirt || true

# pefile / oletools (document analysis)
pip3 install --break-system-packages pefile oletools 2>/dev/null || \
    pip3 install pefile oletools 2>/dev/null || true

# ============================================================
# 9. Honeypots
# ============================================================
log "=== Installing Honeypots ==="

# Cowrie (SSH/Telnet honeypot)
git clone https://github.com/cowrie/cowrie.git "$TOOLS_DIR/cowrie" 2>/dev/null || true
if [ -d "$TOOLS_DIR/cowrie" ]; then
    cd "$TOOLS_DIR/cowrie" && python3 -m venv cowrie-env 2>/dev/null || true
fi

# Dionaea (malware collection honeypot)
yay -S --needed --noconfirm dionaea 2>/dev/null || true

# OpenCanary (honeypot daemon)
pip3 install --break-system-packages opencanary 2>/dev/null || \
    pip3 install opencanary 2>/dev/null || warn "OpenCanary install failed"

# ============================================================
# 10. Monitoring & Visualization
# ============================================================
log "=== Installing Monitoring & Visualization ==="

# Grafana
pacman -S --needed --noconfirm grafana 2>/dev/null || warn "Grafana install failed"
systemctl daemon-reload 2>/dev/null || true
systemctl enable grafana 2>/dev/null || true

# Prometheus
pacman -S --needed --noconfirm prometheus prometheus-alertmanager prometheus-node-exporter 2>/dev/null || \
    warn "Prometheus install failed"
systemctl enable prometheus 2>/dev/null || true
systemctl enable prometheus-node-exporter 2>/dev/null || true

# InfluxDB / Telegraf
pacman -S --needed --noconfirm telegraf influxdb 2>/dev/null || \
    yay -S --needed --noconfirm telegraf influxdb 2>/dev/null || \
    warn "InfluxDB/Telegraf install failed"

# ============================================================
# 11. System Hardening
# ============================================================
log "=== Installing System Hardening Tools ==="

# auditd (Linux audit framework)
pacman -S --needed --noconfirm audit || true
systemctl enable auditd 2>/dev/null || true

# AppArmor profiles
pacman -S --needed --noconfirm apparmor 2>/dev/null || true

# 自动安全更新 (Arch 替代 unattended-upgrades)
pacman -S --needed --noconfirm arch-audit 2>/dev/null || true
info "Arch security updates: 使用 arch-audit 或设置 pacman 定时任务替代 debsecan/unattended-upgrades"

# USBGuard (USB device control)
pacman -S --needed --noconfirm usbguard || true
systemctl enable usbguard 2>/dev/null || true

# ============================================================
# 12. Resources & Knowledge Bases
# ============================================================
log "=== Installing Resource Repos ==="

# Sigma Rules (generic SIEM detection rules)
git clone https://github.com/SigmaHQ/sigma.git "$TOOLS_DIR/sigma-rules" 2>/dev/null || true

# Atomic Red Team (test your defenses)
git clone https://github.com/redcanaryco/atomic-red-team.git "$TOOLS_DIR/atomic-red-team" 2>/dev/null || true

# ThreatHunting rules
git clone https://github.com/SigmaHQ/sigma-detection-rules.git "$TOOLS_DIR/sigma-detection-rules" 2>/dev/null || true

# TheHive / Cortex (incident response platform)
info "TheHive/Cortex 需要手动安装 — 参考 strangebee.com 或从 AUR 尝试"
yay -S --needed --noconfirm thehive cortex 2>/dev/null || true

# ============================================================
# 13. Collection / Stack
# ============================================================
log "=== Installing utility collection agents ==="

# Auditbeat
yay -S --needed --noconfirm auditbeat 2>/dev/null || \
    warn "Auditbeat not in AUR — download from elastic.co"

# Winlogbeat
yay -S --needed --noconfirm winlogbeat 2>/dev/null || \
    warn "Winlogbeat not in AUR — download from elastic.co"

# ============================================================
# Cleanup
# ============================================================
log "=== Cleaning up ==="
pacman -Scc --noconfirm 2>/dev/null || true

# ============================================================
# Summary
# ============================================================
echo ""
echo -e "${BLUE}=========================================="
echo "  BLUE TEAM DEFENSE TOOLS INSTALL COMPLETE"
echo "  (Arch Linux)"
echo "==========================================${NC}"
echo ""
echo "Tool locations:"
echo "  Defense dir:   $TOOLS_DIR"
echo "  Suricata:      /etc/suricata/"
echo "  Snort:         /etc/snort/"
echo "  Zeek:          /opt/zeek/ or /usr/local/zeek"
echo "  Cowrie:        $TOOLS_DIR/cowrie/"
echo "  Sigma rules:   $TOOLS_DIR/sigma-rules/"
echo "  Atomic Red:    $TOOLS_DIR/atomic-red-team/"
echo ""
echo "Quick verify:"
for tool in snort suricata zeek osquery clamscan chkrootkit rkhunter aide \
    lynis ntopng nfdump fail2ban trivy yara foremost testdisk \
    tcpdump wireshark auditd grafana \
    usbguard sleuthkit radare2 binwalk; do
    if command -v "$tool" &>/dev/null; then
        echo -e "  ${GREEN}[OK]${NC} $tool"
    else
        echo -e "  ${RED}[--]${NC} $tool (not found)"
    fi
done
echo ""
echo -e "${YELLOW}Post-installation tasks:${NC}"
echo "  1. Configure Suricata:   edit /etc/suricata/suricata.yaml"
echo "  2. Wazuh:                systemctl start wazuh-manager"
echo "  3. Start osquery:        systemctl start osqueryd"
echo "  4. Initialize AIDE:      aide -i && mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db"
echo "  5. Run Lynis audit:      lynis audit system"
echo "  6. GVM setup:            gvm-setup (if installed)"
echo "  7. Grafana:              systemctl start grafana (port 3000)"
echo "  8. Prometheus:           systemctl start prometheus (port 9090)"
echo ""
echo -e "${YELLOW}Arch-specific notes:${NC}"
echo "  - Wireshark: 将用户加入 wireshark 组才能抓包: usermod -aG wireshark \$USER"
echo "  - 安全更新:   使用 arch-audit 检查已知漏洞，设置 pacman systemd timer 自动更新"
echo "  - AUR 工具:   如有缺失请手动 yay -S <包名>"
echo "  - ELK 栈:     Elasticsearch 需要手动配置 JVM 和系统限制"
echo ""
echo "Done. Some tools may need manual configuration before use."
echo "Heads up: run 'source ~/.profile' or re-login for PATH updates."
