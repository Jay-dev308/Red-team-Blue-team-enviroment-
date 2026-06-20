#!/bin/bash
#
# Blue Team Defense Tools Installer for Ubuntu
# Run: sudo bash install_blueteam_tools.sh
#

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
    libnetfilter-queue-dev libnetfilter-log-dev \
    libnfnetlink-dev libmnl-dev libyaml-dev \
    make cmake gcc g++ pkg-config automake \
    autoconf libtool flex bison \
    tmux screen jq net-tools

# ============================================================
# 1. IDS / IPS — Network Intrusion Detection
# ============================================================
log "=== Installing IDS/IPS Tools ==="

# Snort 3
apt install -y snort || warn "Snort apt install failed"
info "Snort installed. Edit /etc/snort/snort.conf and run: snort -T -c /etc/snort/snort.conf"

# Suricata (modern alternative)
add-apt-repository -y ppa:oisf/suricata-stable 2>/dev/null || true
apt install -y suricata suricata-update || warn "Suricata install failed"
if command -v suricata-update &>/dev/null; then
    suricata-update 2>/dev/null || true
    suricata-update enable-source et/open 2>/dev/null || true
    suricata-update 2>/dev/null || true
fi
systemctl enable suricata 2>/dev/null || true

# Zeek (formerly Bro) — network security monitor
apt install -y zeek || warn "Zeek apt install failed — try manual install"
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
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg 2>/dev/null || true
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list 2>/dev/null || true
apt update -y 2>/dev/null || true
apt install -y wazuh-manager wazuh-indexer wazuh-dashboard 2>/dev/null || warn "Wazuh install failed — install manually from wazuh.com"

# Filebeat (log shipper for ELK)
curl -L -O https://artifacts.elastic.co/downloads/beats/filebeat/filebeat-8.17.0-amd64.deb 2>/dev/null || true
dpkg -i filebeat-*.deb 2>/dev/null || warn "Filebeat install failed"

# Elasticsearch + Kibana (ELK stack)
info "Installing Elasticsearch & Kibana..."
if ! command -v elasticsearch &>/dev/null; then
    wget -qO - https://artifacts.elastic.co/GPG-KEY-elasticsearch | gpg --dearmor -o /usr/share/keyrings/elasticsearch-keyring.gpg 2>/dev/null || true
    echo "deb [signed-by=/usr/share/keyrings/elasticsearch-keyring.gpg] https://artifacts.elastic.co/packages/8.x/apt stable main" > /etc/apt/sources.list.d/elastic-8.x.list
    apt update -y 2>/dev/null || true
    apt install -y elasticsearch kibana 2>/dev/null || warn "ELK stack install failed"
    systemctl daemon-reload 2>/dev/null || true
fi

# ============================================================
# 3. Endpoint Security
# ============================================================
log "=== Installing Endpoint Security Tools ==="

# osquery (endpoint visibility)
info "Installing osquery..."
OSQUERY_EXPORT_KEY="1484120AC4E9F8A1A577AEEE97A80C63C9D8B80B"
apt-key adv --keyserver keyserver.ubuntu.com --recv-keys "$OSQUERY_EXPORT_KEY" 2>/dev/null || true
add-apt-repository -y "deb [arch=amd64] https://pkg.osquery.io/deb deb main" 2>/dev/null || true
apt update -y 2>/dev/null || true
apt install -y osquery 2>/dev/null || warn "osquery install failed"

# ClamAV (antivirus)
apt install -y clamav clamav-daemon clamav-freshclam || warn "ClamAV install failed"
if command -v freshclam &>/dev/null; then
    freshclam 2>/dev/null || warn "freshclam update failed"
fi
systemctl enable clamav-daemon 2>/dev/null || true
systemctl enable clamav-freshclam 2>/dev/null || true

# Rootkit detection
apt install -y chkrootkit rkhunter || true

# AIDE (file integrity monitoring)
apt install -y aide aide-common || true
if [ -f /etc/default/aide ]; then
    aideinit -y 2>/dev/null || warn "AIDE init failed"
    mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db 2>/dev/null || true
fi

# Lynis (security auditing)
apt install -y lynis || true

# ============================================================
# 4. Network Defense & Monitoring
# ============================================================
log "=== Installing Network Defense Tools ==="

# ntopng (network traffic monitor)
apt install -y ntopng ntopng-data || warn "ntopng install failed"

# nfdump / nfsen (netflow collector)
apt install -y nfdump || true

# arpwatch (ARP spoofing detection)
apt install -y arpwatch || true

# iptables-persistent (save firewall rules)
DEBIAN_FRONTEND=noninteractive apt install -y iptables-persistent || true
apt install -y nftables ufw gufw || true

# fail2ban (brute-force protection)
apt install -y fail2ban || warn "fail2ban install failed"
systemctl enable fail2ban 2>/dev/null || true

# SSHGuard (alternative brute-force protection)
apt install -y sshguard || true

# ============================================================
# 5. Vulnerability Management
# ============================================================
log "=== Installing Vulnerability Management Tools ==="

# nuclei (also useful for blue team — CVE scanning)
go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest 2>/dev/null || true
apt install -y nuclei 2>/dev/null || true

# Trivy (container/image vulnerability scanner)
info "Installing Trivy..."
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | apt-key add - 2>/dev/null || true
echo "deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc 2>/dev/null || echo 'jammy') main" > /etc/apt/sources.list.d/trivy.list 2>/dev/null || true
apt update -y 2>/dev/null || true
apt install -y trivy 2>/dev/null || warn "Trivy install failed"

# Grype (vulnerability scanner for containers)
curl -sSfL https://raw.githubusercontent.com/anchore/grype/main/install.sh | sh -s -- -b /usr/local/bin 2>/dev/null || true

# OpenVAS / Greenbone Vulnerability Manager
info "Installing OpenVAS/GVM (this may take a while)..."
apt install -y gvm 2>/dev/null || warn "GVM apt install failed"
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
apt install -y spiderfoot 2>/dev/null || true
pip3 install --break-system-packages spiderfoot 2>/dev/null || \
    pip3 install spiderfoot 2>/dev/null || warn "SpiderFoot pip install failed"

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
apt install -y sleuthkit autopsy || warn "Sleuth Kit install failed"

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
apt install -y foremost testdisk scalpel magicrescue || warn "file carving tools failed"

# binwalk (firmware analysis)
apt install -y binwalk || true

# ============================================================
# 8. Malware Analysis
# ============================================================
log "=== Installing Malware Analysis Tools ==="

# YARA
apt install -y yara || pip3 install --break-system-packages yara-python 2>/dev/null || \
    pip3 install yara-python 2>/dev/null || true

# radare2 / rizin (reverse engineering)
apt install -y radare2 radare2-plugins 2>/dev/null || true

# Capa (FLARE team — detect capabilities in executables)
pip3 install --break-system-packages flare-capa 2>/dev/null || \
    pip3 install flare-capa 2>/dev/null || warn "capa install failed"

# FLOSS (strings extraction)
pip3 install --break-system-packages flare-floss 2>/dev/null || \
    pip3 install flare-floss 2>/dev/null || warn "floss install failed"

# Cuckoo Sandbox dependencies
apt install -y virtualenv python3-virtualenv libvirt-dev || true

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
apt install -y dionaea 2>/dev/null || true

# OpenCanary (honeypot daemon)
pip3 install --break-system-packages opencanary 2>/dev/null || \
    pip3 install opencanary 2>/dev/null || warn "OpenCanary install failed"

# ============================================================
# 10. Monitoring & Visualization
# ============================================================
log "=== Installing Monitoring & Visualization ==="

# Grafana
info "Installing Grafana..."
wget -qO /usr/share/keyrings/grafana.key https://apt.grafana.com/gpg.key 2>/dev/null || true
echo "deb [signed-by=/usr/share/keyrings/grafana.key] https://apt.grafana.com stable main" > /etc/apt/sources.list.d/grafana.list
apt update -y 2>/dev/null || true
apt install -y grafana 2>/dev/null || warn "Grafana install failed"
systemctl daemon-reload 2>/dev/null || true
systemctl enable grafana-server 2>/dev/null || true

# Prometheus
apt install -y prometheus prometheus-alertmanager prometheus-node-exporter 2>/dev/null || warn "Prometheus install failed"
systemctl enable prometheus 2>/dev/null || true
systemctl enable prometheus-node-exporter 2>/dev/null || true

# InfluxDB / Telegraf (TSDB + metrics collection)
wget -qO /tmp/influxdata-archive_compat.key https://repos.influxdata.com/influxdata-archive_compat.key 2>/dev/null || true
cat /tmp/influxdata-archive_compat.key | gpg --dearmor -o /usr/share/keyrings/influxdata-archive-keyring.gpg 2>/dev/null || true
echo "deb [signed-by=/usr/share/keyrings/influxdata-archive-keyring.gpg] https://repos.influxdata.com/debian stable main" > /etc/apt/sources.list.d/influxdata.list
apt update -y 2>/dev/null || true
apt install -y telegraf influxdb2 2>/dev/null || warn "InfluxDB/Telegraf install failed"

# ============================================================
# 11. System Hardening
# ============================================================
log "=== Installing System Hardening Tools ==="

# auditd (Linux audit framework)
apt install -y auditd audispd-plugins || true
systemctl enable auditd 2>/dev/null || true

# AppArmor profiles
apt install -y apparmor-profiles apparmor-utils apparmor-easyprof || true

# debsecan / unattended-upgrades (security patching)
apt install -y debsecan unattended-upgrades apt-listchanges || true
dpkg-reconfigure -plow unattended-upgrades 2>/dev/null || true

# USBGuard (USB device control)
apt install -y usbguard || true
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
info "Installing TheHive + Cortex..."
TH_KEY_URL="https://raw.githubusercontent.com/StrangeBeeCorp/Security/main/PGP%20keys/packages%40strangebee.com.pub"
wget -qO /tmp/thehive-key.asc "$TH_KEY_URL" 2>/dev/null || true
gpg --dearmor /tmp/thehive-key.asc > /usr/share/keyrings/strangebee.gpg 2>/dev/null || true
echo "deb [signed-by=/usr/share/keyrings/strangebee.gpg] https://deb.strangebee.com thehive-5.3 main" > /etc/apt/sources.list.d/strangebee.list
apt update -y 2>/dev/null || true
apt install -y thehive cortex 2>/dev/null || warn "TheHive/Cortex install failed"

# ============================================================
# 13. Collection / Stack (EFK + Wazuh quick stack)
# ============================================================
log "=== Installing utility collection agents ==="

# Auditbeat
curl -L -O https://artifacts.elastic.co/downloads/beats/auditbeat/auditbeat-8.17.0-amd64.deb 2>/dev/null || true
dpkg -i auditbeat-*.deb 2>/dev/null || warn "Auditbeat install failed"

# Winlogbeat (for Windows log forwarding from Linux)
curl -L -O https://artifacts.elastic.co/downloads/beats/winlogbeat/winlogbeat-8.17.0-amd64.deb 2>/dev/null || true
dpkg -i winlogbeat-*.deb 2>/dev/null || warn "Winlogbeat install failed"

# ============================================================
# Cleanup
# ============================================================
log "=== Cleaning up ==="
apt autoremove -y 2>/dev/null || true
apt autoclean -y 2>/dev/null || true

# ============================================================
# Summary
# ============================================================
echo ""
echo -e "${BLUE}=========================================="
echo "  BLUE TEAM DEFENSE TOOLS INSTALL COMPLETE"
echo "==========================================${NC}"
echo ""
echo "Tool locations:"
echo "  Defense dir:   $TOOLS_DIR"
echo "  Wazuh:         /var/ossec/"
echo "  Suricata:      /etc/suricata/"
echo "  Snort:         /etc/snort/"
echo "  Zeek:          /opt/zeek/ (or /usr/local/zeek)"
echo "  Cowrie:        $TOOLS_DIR/cowrie/"
echo "  Sigma rules:   $TOOLS_DIR/sigma-rules/"
echo "  Atomic Red:    $TOOLS_DIR/atomic-red-team/"
echo ""
echo "Quick verify:"
for tool in snort suricata zeek osquery clamscan chkrootkit rkhunter aide \
    lynis ntopng nfdump fail2ban trivy yara foremost testdisk \
    tcpdump wireshark auditd volatility3 grafana-server \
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
echo "  2. Setup Wazuh:          systemctl start wazuh-manager wazuh-indexer wazuh-dashboard"
echo "  3. Start osquery:        systemctl start osqueryd"
echo "  4. Initialize AIDE:      aideinit && mv /var/lib/aide/aide.db.new /var/lib/aide/aide.db"
echo "  5. Run Lynis audit:      lynis audit system"
echo "  6. GVM setup:            gvm-setup (if installed)"
echo "  7. Start honeypot:       cd $TOOLS_DIR/cowrie && bin/cowrie start"
echo "  8. Grafana:              systemctl start grafana-server (port 3000)"
echo ""
echo "Done. Some tools may need manual configuration before use."
echo "Heads up: run 'source ~/.profile' or re-login for PATH updates."
