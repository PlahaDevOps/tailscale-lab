# tailscale-lab

Personal lab replicating Aven's Tailscale VPN pattern — subnet router + exit node on an existing AWS EC2 instance.

## What this is

This repo documents how to turn an existing Ubuntu EC2 instance into a Tailscale subnet router and exit node. It mirrors the production pattern used at Aven for IP whitelisting with third-party financial integrations (e.g. CorporateOne).

## Architecture

```
Laptop
  → Tailscale tunnel (WireGuard, UDP 41641)
    → EC2 instance (lab-vpn)
      → exits internet as EC2 public IP
        → third party sees a single stable IP ✅
```

## Lab instance

| | Value |
|---|---|
| Instance | `c7i-flex.large` (existing k3s lab EC2) |
| Region | `us-east-2` |
| Interface | `ens5` |
| Subnet advertised | `172.31.32.0/20` |
| Tailscale hostname | `lab-vpn` |
| Exit IP | `3.137.131.159` |

## How to replicate

See [docs/setup.md](docs/setup.md) for full step-by-step instructions.

## How it compares to Aven production

| | Aven Production | This Lab |
|---|---|---|
| Nodes | 3 × `c7i.8xlarge` | 1 × `c7i-flex.large` |
| Subnet | `172.16.0.0/12` | `172.31.32.0/20` |
| Exit node | Yes | Yes |
| Outbound IP | `3.22.203.125` (NAT GW) | `3.137.131.159` (EC2 public IP) |
| Auth | AWS Secrets Manager | Tailscale admin console |
| Provisioned by | Terraform | Manual + scripts |

## Files

```
├── README.md
├── scripts/
│   ├── install.sh         ← full setup in one script
│   └── verify.sh          ← post-install verification
└── docs/
    └── setup.md           ← step-by-step guide with explanations
```
