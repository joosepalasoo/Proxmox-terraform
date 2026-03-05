# Proxmox Terraform — VM from Template + SDN VNets

Provision Proxmox VMs from cloud-init templates and attach them to SDN VNets (Linux VLAN bridges), all driven by a single `vms = { ... }` variable.

## Prerequisites

| Requirement | Notes |
|---|---|
| Terraform ≥ 1.5 | `brew install terraform` / [terraform.io](https://terraform.io) |
| Proxmox VE ≥ 8.0 | SDN features need PVE 7.3+ |
| `bpg/proxmox` provider | Pulled automatically |
| Cloud-init template(s) | See *Building a Template* below |
| API token with correct privileges | See *Proxmox Permissions* below |

---

## Quick Start

```bash
# 1. Clone / copy this directory
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars          # fill in your values

# 2. Set the API token (don't put it in tfvars)
export TF_VAR_proxmox_api_token="user@pam!mytoken=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# 3. Init & apply
terraform init
terraform plan
terraform apply
```

---

## Building a Cloud-Init Template on Proxmox

```bash
# On your Proxmox host — example for Ubuntu 24.04
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img

# Create the VM (ID 9000)
qm create 9000 --name ubuntu-2404 --memory 1024 --net0 virtio,bridge=vmbr0

# Import the disk
qm importdisk 9000 noble-server-cloudimg-amd64.img local-lvm

# Attach & configure
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot c --bootdisk scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1

# Convert to template
qm template 9000
```

Repeat for other distros (Debian, AlmaLinux, etc.), using different VM IDs, then add them to `template_ids` in your tfvars.

---

## Proxmox API Token & Permissions

1. **Create a user** (or use existing): *Datacenter → Users → Add*
2. **Create a token**: *Datacenter → API Tokens → Add*  
   Uncheck "Privilege Separation" for simplicity, or scope it carefully.
3. **Assign role** — minimum required privileges:

```
VM.Allocate, VM.Clone, VM.Config.CDROM, VM.Config.CPU,
VM.Config.Cloudinit, VM.Config.Disk, VM.Config.HWType,
VM.Config.Memory, VM.Config.Network, VM.Config.Options,
VM.Monitor, VM.PowerMgmt, Datastore.AllocateSpace,
Datastore.Audit, SDN.Use
```

The `SDN.Use` permission is needed to attach VMs to VNets.  
For creating VLAN interfaces (`create = true` in `vnets`), you also need `Sys.Modify`.

---

## Variable Reference

### `vms` map keys

| Key | Type | Default | Description |
|---|---|---|---|
| `template` | string | `var.default_template` | Key from `template_ids` |
| `node` | string | `var.default_node` | Proxmox node name |
| `vm_id` | number | auto | Explicit VM ID |
| `cores` | number | 2 | vCPU cores |
| `memory_mb` | number | 2048 | RAM in MB |
| `disk_gb` | number | 20 | Root disk GB |
| `datastore` | string | `local-lvm` | Storage pool |
| `ip_address` | string | `dhcp` | CIDR or `dhcp` |
| `gateway` | string | — | Default gateway |
| `dns_servers` | list | `[1.1.1.1, 8.8.8.8]` | DNS servers |
| `cloud_init_user` | string | `ubuntu` | CI username |
| `ssh_keys` | list | `[]` | SSH public keys |
| `networks` | list of objects | `[{vnet = default_vnet}]` | NICs |
| `tags` | list | `[]` | Proxmox tags |
| `on_boot` | bool | `true` | Start at host boot |

### `networks` object keys

| Key | Type | Default | Description |
|---|---|---|---|
| `vnet` | string | required | Bridge/VNet name |
| `model` | string | `virtio` | NIC model |
| `vlan_id` | number | — | 802.1q tag |
| `firewall` | bool | `false` | Proxmox firewall |

### `vnets` map keys

| Key | Type | Default | Description |
|---|---|---|---|
| `vlan_id` | number | — | VLAN ID for the bridge |
| `comment` | string | — | Description |
| `node` | string | `var.default_node` | Proxmox node |
| `create` | bool | `false` | Manage with Terraform |

---

## Tips

- **Static IPs**: set `ip_address = "10.0.0.5/24"` and `gateway = "10.0.0.1"`.
- **DHCP**: omit `ip_address` or set it to `"dhcp"`.
- **Multiple NICs**: add multiple objects to the `networks` list — each maps to a `network_device` block.
- **Existing bridges**: set `create = false` in `vnets` — Terraform will use the bridge without touching it.
- **Sensitive values**: use `TF_VAR_proxmox_api_token` env var, or a tool like [SOPS](https://github.com/getsops/sops) / HashiCorp Vault.
- **Remote state**: add an `s3` or `http` backend block to `main.tf` for team use.
