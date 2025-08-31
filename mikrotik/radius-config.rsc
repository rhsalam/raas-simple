# MikroTik RouterOS Configuration for RADIUS Integration
# This script configures MikroTik to work with FreeRADIUS server
# Run this script on your MikroTik device

# Variables - Change these according to your setup
:local radiusServer "192.168.1.100"
:local radiusSecret "testing123"
:local localNetwork "192.168.1.0/24"
:local hotspotNetwork "192.168.10.0/24"
:local wanInterface "ether1"
:local lanInterface "ether2-5"
:local wlanInterface "wlan1"

# Print configuration start
:log info "Starting RADIUS configuration..."

# =======================================
# 1. RADIUS Server Configuration
# =======================================

# Remove existing RADIUS configurations
/radius
remove [find]

# Add RADIUS server for PPP authentication
/radius add \
    address=$radiusServer \
    service=ppp \
    secret=$radiusSecret \
    timeout=3s \
    comment="FreeRADIUS PPP Auth"

# Add RADIUS server for Hotspot authentication
/radius add \
    address=$radiusServer \
    service=hotspot \
    secret=$radiusSecret \
    timeout=3s \
    comment="FreeRADIUS Hotspot Auth"

# Add RADIUS server for login authentication (optional)
/radius add \
    address=$radiusServer \
    service=login \
    secret=$radiusSecret \
    timeout=3s \
    comment="FreeRADIUS Login Auth"

:log info "RADIUS servers configured"

# =======================================
# 2. PPPoE Server Configuration
# =======================================

# Create bridge for LAN
/interface bridge
add name=bridge-lan protocol-mode=rstp

# Add LAN interfaces to bridge
/interface bridge port
add bridge=bridge-lan interface=$lanInterface

# Create IP pool for PPPoE clients
/ip pool
add name=pppoe-pool ranges=192.168.100.10-192.168.100.100

# Create PPP profile with RADIUS
/ppp profile
add bridge=bridge-lan \
    change-tcp-mss=yes \
    dns-server=8.8.8.8,8.8.4.4 \
    local-address=192.168.100.1 \
    name=radius-pppoe \
    only-one=yes \
    remote-address=pppoe-pool \
    use-compression=no \
    use-encryption=no \
    use-upnp=no \
    use-vj-compression=no \
    comment="RADIUS PPPoE Profile"

# Create PPPoE server
/interface pppoe-server server
add authentication=radius \
    default-profile=radius-pppoe \
    disabled=no \
    interface=bridge-lan \
    keepalive-timeout=10 \
    max-mru=1480 \
    max-mtu=1480 \
    max-sessions=100 \
    mrru=disabled \
    service-name=internet \
    comment="RADIUS PPPoE Server"

:log info "PPPoE server configured with RADIUS"

# =======================================
# 3. Hotspot Configuration
# =======================================

# Create IP pool for hotspot
/ip pool
add name=hotspot-pool ranges=192.168.10.10-192.168.10.200

# Set IP address for hotspot interface
/ip address
add address=192.168.10.1/24 interface=$wlanInterface

# Create hotspot profile
/ip hotspot profile
add dns-name=hotspot.local \
    hotspot-address=192.168.10.1 \
    html-directory=flash/hotspot \
    http-cookie-lifetime=1d \
    http-proxy=0.0.0.0:0 \
    login-by=cookie,http-chap,https \
    name=radius-hotspot \
    nas-port-type=wireless-802.11 \
    radius-accounting=yes \
    radius-default-domain="" \
    radius-interim-update=5m \
    radius-location-id="" \
    radius-location-name="" \
    smtp-server=0.0.0.0:25 \
    split-user-domain=no \
    use-radius=yes \
    comment="RADIUS Hotspot Profile"

# Create hotspot server
/ip hotspot
add address-pool=hotspot-pool \
    addresses-per-mac=1 \
    disabled=no \
    idle-timeout=5m \
    interface=$wlanInterface \
    keepalive-timeout=2m \
    name=hotspot1 \
    profile=radius-hotspot \
    comment="RADIUS Hotspot Server"

# Configure wireless interface for hotspot
/interface wireless
set $wlanInterface \
    disabled=no \
    frequency=auto \
    mode=ap-bridge \
    ssid="Free WiFi" \
    wireless-protocol=802.11

/interface wireless security-profiles
set [ find default=yes ] \
    authentication-types=wpa-psk,wpa2-psk \
    group-ciphers=tkip,aes-ccm \
    mode=dynamic-keys \
    supplicant-identity=MikroTik \
    unicast-ciphers=tkip,aes-ccm \
    wpa-pre-shared-key="" \
    wpa2-pre-shared-key=""

:log info "Hotspot configured with RADIUS"

# =======================================
# 4. Firewall Configuration
# =======================================

# NAT configuration for internet access
/ip firewall nat
add action=masquerade chain=srcnat out-interface=$wanInterface comment="Internet NAT"

# Allow RADIUS traffic
/ip firewall filter
add action=accept chain=input dst-port=1812-1813 protocol=udp src-address=$radiusServer comment="Allow RADIUS"
add action=accept chain=input dst-port=3799 protocol=udp src-address=$radiusServer comment="Allow RADIUS CoA"

# Allow established and related connections
add action=accept chain=input connection-state=established,related comment="Allow established"
add action=accept chain=forward connection-state=established,related comment="Allow established forward"

# Allow LAN to WAN
add action=accept chain=forward src-address=$localNetwork out-interface=$wanInterface comment="Allow LAN to WAN"
add action=accept chain=forward src-address=$hotspotNetwork out-interface=$wanInterface comment="Allow Hotspot to WAN"

# Allow ICMP
add action=accept chain=input protocol=icmp comment="Allow ICMP"
add action=accept chain=forward protocol=icmp comment="Allow ICMP forward"

# Allow DNS
add action=accept chain=input dst-port=53 protocol=udp comment="Allow DNS"
add action=accept chain=input dst-port=53 protocol=tcp comment="Allow DNS TCP"

# Allow DHCP
add action=accept chain=input dst-port=67-68 protocol=udp comment="Allow DHCP"

# Allow SSH (change port if needed)
add action=accept chain=input dst-port=22 protocol=tcp src-address=$localNetwork comment="Allow SSH from LAN"

# Allow Winbox
add action=accept chain=input dst-port=8291 protocol=tcp src-address=$localNetwork comment="Allow Winbox from LAN"

# Allow web interface
add action=accept chain=input dst-port=80,443 protocol=tcp src-address=$localNetwork comment="Allow Web from LAN"

# Drop invalid connections
add action=drop chain=input connection-state=invalid comment="Drop invalid"
add action=drop chain=forward connection-state=invalid comment="Drop invalid forward"

# Drop all other input
add action=drop chain=input comment="Drop all other input"

:log info "Firewall configured"

# =======================================
# 5. DHCP Server Configuration (for LAN)
# =======================================

# DHCP server for LAN
/ip dhcp-server
add address-pool=static-only disabled=no interface=bridge-lan lease-time=1d name=dhcp-lan

/ip dhcp-server network
add address=$localNetwork dns-server=8.8.8.8,8.8.4.4 gateway=192.168.1.1

:log info "DHCP server configured"

# =======================================
# 6. API Configuration (for management)
# =======================================

# Enable API service
/ip service
set api disabled=no port=8728
set www-ssl disabled=no port=443

# Create API user (change password!)
/user
add group=full name=raas-api password=api-password-change-me comment="RADIUS API User"

:log info "API configured"

# =======================================
# 7. Logging Configuration
# =======================================

# Configure system logging
/system logging
add action=memory disabled=no prefix="" topics=radius
add action=disk disabled=no file-count=10 file-size=100000 prefix="" topics=radius

:log info "Logging configured"

# =======================================
# 8. System Identity and Time
# =======================================

# Set system identity
/system identity
set name="MikroTik-RADIUS"

# Configure NTP
/system ntp client
set enabled=yes primary-ntp=pool.ntp.org

:log info "System configuration completed"

# =======================================
# 9. Testing Commands
# =======================================

:log info "Configuration completed successfully!"
:log info "To test RADIUS:"
:log info "1. Check RADIUS status: /radius monitor [find]"
:log info "2. Check PPPoE active sessions: /ppp active print"
:log info "3. Check Hotspot active sessions: /ip hotspot active print"
:log info "4. Test RADIUS authentication from RouterOS:"
:log info "   /radius incoming accept testuser testpass"

# Display current RADIUS configuration
:log info "Current RADIUS servers:"
/radius print
