# Setup Guide — Tailscale Subnet Router + Exit Node on EC2

## Prerequisites

- Ubuntu 22.04 EC2 instance (any size)
- A Tailscale account (free tier is fine) — [tailscale.com](https://tailscale.com)
- SSH access to the instance

---

## Step 1 — Get your subnet CIDR

```bash
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")

MAC=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/network/interfaces/macs/)

curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  "http://169.254.169.254/latest/meta-data/network/interfaces/macs/${MAC}subnet-ipv4-cidr-block"
```

Note the CIDR — you'll need it in Step 3.

---

## Step 2 — Install Tailscale

```bash
curl -fsSL https://tailscale.com/install.sh | sh
```

---

## Step 3 — Bring up Tailscale

Replace `YOUR_SUBNET_CIDR` with the value from Step 1:

```bash
sudo tailscale up \
  --advertise-routes=YOUR_SUBNET_CIDR \
  --advertise-exit-node \
  --hostname=lab-vpn
```

This will print an authentication URL. Open it in your browser and log in with your Tailscale account.

---

## Step 4 — Enable IP forwarding

Required for subnet routing and exit node to work:

```bash
echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.conf
echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

---

## Step 5 — Fix UDP GRO forwarding (performance)

Replace `ens5` with your interface name if different (`ip link show` to check):

```bash
sudo ethtool -K ens5 rx-udp-gro-forwarding on rx-gro-list off
```

---

## Step 6 — Make everything persistent on reboot

```bash
# Enable tailscaled on boot
sudo systemctl enable tailscaled

# Persist UDP GRO fix
sudo tee /etc/networkd-dispatcher/routable.d/50-tailscale << 'EOF'
#!/bin/sh
ethtool -K ens5 rx-udp-gro-forwarding on rx-gro-list off
EOF
sudo chmod +x /etc/networkd-dispatcher/routable.d/50-tailscale
```

---

## Step 7 — Approve routes in Tailscale admin console

1. Go to [login.tailscale.com/admin/machines](https://login.tailscale.com/admin/machines)
2. Find your machine → `...` → **Edit route settings**
3. Enable your subnet CIDR
4. Enable **Use as exit node**
5. Save
6. Optionally: disable key expiry via `...` → **Disable key expiry**

---

## Step 8 — Verify

On your laptop, connect to Tailscale and select `lab-vpn` as your exit node, then:

**Windows:**
```powershell
(Invoke-WebRequest -Uri "https://ifconfig.me/ip" -UseBasicParsing).Content
```

**Mac/Linux:**
```bash
curl ifconfig.me/ip
```

Should return your EC2's public IP — not your local ISP IP.

---

## Why this matters (production context)

In production at Aven, this same pattern is used to give third-party financial services (e.g. CorporateOne) a single stable IP to whitelist. When a user connects to the Tailscale exit node and accesses the third-party platform, it sees Aven's VPN outbound IP instead of the user's home/office IP.

The production setup routes outbound traffic via a NAT Gateway (so the exit IP is the NAT GW EIP, shared across 3 nodes for redundancy). This lab uses a single EC2 node where traffic exits directly via the instance's public IP — identical to Aven's Galileo dedicated instance pattern.
