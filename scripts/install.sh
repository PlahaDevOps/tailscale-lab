#!/bin/bash
# install.sh — sets up Tailscale subnet router + exit node on Ubuntu EC2
# Usage: bash install.sh <subnet-cidr> <hostname>
# Example: bash install.sh 172.31.32.0/20 lab-vpn

set -e

SUBNET_CIDR=${1:-""}
HOSTNAME=${2:-"lab-vpn"}
INTERFACE="ens5"

if [ -z "$SUBNET_CIDR" ]; then
  echo "Detecting subnet CIDR from instance metadata..."
  TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
    -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
  MAC=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
    http://169.254.169.254/latest/meta-data/network/interfaces/macs/)
  SUBNET_CIDR=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
    "http://169.254.169.254/latest/meta-data/network/interfaces/macs/${MAC}subnet-ipv4-cidr-block")
  echo "Detected subnet: $SUBNET_CIDR"
fi

echo "==> Installing Tailscale..."
curl -fsSL https://tailscale.com/install.sh | sh

echo "==> Enabling IP forwarding..."
grep -qxF 'net.ipv4.ip_forward = 1' /etc/sysctl.conf || echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.conf
grep -qxF 'net.ipv6.conf.all.forwarding = 1' /etc/sysctl.conf || echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p

echo "==> Fixing UDP GRO forwarding..."
sudo ethtool -K $INTERFACE rx-udp-gro-forwarding on rx-gro-list off

echo "==> Persisting UDP GRO fix..."
sudo tee /etc/networkd-dispatcher/routable.d/50-tailscale > /dev/null << EOF
#!/bin/sh
ethtool -K $INTERFACE rx-udp-gro-forwarding on rx-gro-list off
EOF
sudo chmod +x /etc/networkd-dispatcher/routable.d/50-tailscale

echo "==> Enabling tailscaled on boot..."
sudo systemctl enable tailscaled

echo "==> Bringing up Tailscale..."
echo "    Subnet: $SUBNET_CIDR"
echo "    Hostname: $HOSTNAME"
sudo tailscale up \
  --advertise-routes="$SUBNET_CIDR" \
  --advertise-exit-node \
  --hostname="$HOSTNAME"

echo ""
echo "==> Done! Next steps:"
echo "    1. Complete authentication if prompted above"
echo "    2. Go to https://login.tailscale.com/admin/machines"
echo "    3. Find '$HOSTNAME' → ... → Edit route settings"
echo "    4. Enable subnet $SUBNET_CIDR and 'Use as exit node'"
echo "    5. Verify: connect laptop to exit node, run curl ifconfig.me/ip"
