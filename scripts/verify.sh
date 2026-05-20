#!/bin/bash
# verify.sh — checks Tailscale is correctly configured as subnet router + exit node

echo "==> Tailscale status"
tailscale status

echo ""
echo "==> Advertised routes"
tailscale status --json | python3 -c "
import json, sys
d = json.load(sys.stdin)
self = d.get('Self', {})
print('Hostname:', self.get('HostName'))
print('Tailscale IP:', self.get('TailscaleIPs', []))
print('Exit node:', self.get('ExitNodeOption', False))
print('Advertised routes:', self.get('PrimaryRoutes', []))
"

echo ""
echo "==> IP forwarding"
sysctl net.ipv4.ip_forward
sysctl net.ipv6.conf.all.forwarding

echo ""
echo "==> tailscaled service"
sudo systemctl is-enabled tailscaled
sudo systemctl is-active tailscaled

echo ""
echo "==> UDP GRO fix"
cat /etc/networkd-dispatcher/routable.d/50-tailscale 2>/dev/null || echo "WARNING: file not found"

echo ""
echo "==> Public IP (what exit node users will see)"
curl -s ifconfig.me/ip
echo ""
