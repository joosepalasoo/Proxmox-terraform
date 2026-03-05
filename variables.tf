# ─── Provider ────────────────────────────────────────────────────────────────

variable "proxmox_endpoint" {
  description = "Proxmox API endpoint, e.g. https://pve.home.lab:8006"
  type        = string
}

variable "proxmox_api_token" {
  description = "Proxmox API token in format user@realm!tokenid=secret"
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS certificate verification (useful for self-signed certs)"
  type        = bool
  default     = true
}

variable "proxmox_ssh_user" {
  description = "SSH user on Proxmox host (needed for some operations like disk resize)"
  type        = string
  default     = "root"
}

# ─── Defaults ────────────────────────────────────────────────────────────────

variable "default_node" {
  description = "Default Proxmox node to create VMs on"
  type        = string
  default     = "pve"
}

variable "default_template" {
  description = "Default template name to clone from (must be a key in template_ids)"
  type        = string
  default     = "ubuntu-2404"
}

variable "default_cores" {
  description = "Default number of CPU cores"
  type        = number
  default     = 2
}

variable "default_memory_mb" {
  description = "Default RAM in MB"
  type        = number
  default     = 2048
}

variable "default_disk_gb" {
  description = "Default disk size in GB"
  type        = number
  default     = 20
}

variable "default_datastore" {
  description = "Default Proxmox datastore ID"
  type        = string
  default     = "local-lvm"
}

variable "default_vnet" {
  description = "Default SDN VNet / Linux bridge to attach VMs to"
  type        = string
  default     = "vnet0"
}

variable "default_dns_servers" {
  description = "Default DNS servers for cloud-init"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

variable "default_cloud_init_user" {
  description = "Default cloud-init username"
  type        = string
  default     = "ubuntu"
}

variable "default_ssh_keys" {
  description = "Default SSH public keys to inject via cloud-init"
  type        = list(string)
  default     = []
}

# ─── Template Map ─────────────────────────────────────────────────────────────

variable "template_ids" {
  description = <<-EOT
    Map of template name -> VM ID on Proxmox.
    Example:
      template_ids = {
        ubuntu-2404 = 9000
        debian-12   = 9001
        alpine-320  = 9002
      }
  EOT
  type        = map(number)
  default = {
    ubuntu-2404 = 9000
    debian-12   = 9001
  }
}

# ─── VNets ───────────────────────────────────────────────────────────────────

variable "vnets" {
  description = <<-EOT
    SDN VNets / VLAN bridges to optionally create and reference.
    If create = true, Terraform will manage the Linux VLAN interface on Proxmox.
    Set create = false to reference an existing bridge without managing it.

    Example:
      vnets = {
        vnet0 = { vlan_id = 100, comment = "Management", create = true }
        vnet1 = { vlan_id = 200, comment = "Production",  create = true }
        vmbr0 = { create = false }   # pre-existing bridge, just reference it
      }
  EOT
  type = map(object({
    vlan_id = optional(number)
    comment = optional(string)
    node    = optional(string)
    create  = optional(bool, false)
  }))
  default = {}
}

# ─── VMs ─────────────────────────────────────────────────────────────────────

variable "vms" {
  description = <<-EOT
    Map of VM name -> configuration. All fields are optional; defaults apply.

    Supported keys per VM:
      template        (string)  – key from template_ids, default = var.default_template
      node            (string)  – Proxmox node, default = var.default_node
      vm_id           (number)  – explicit VM ID, omit to auto-assign
      description     (string)
      tags            (list of strings)
      cores           (number)
      sockets         (number)
      cpu_type        (string)  – e.g. "host", "x86-64-v2-AES"
      memory_mb       (number)
      disk_gb         (number)
      datastore       (string)
      full_clone      (bool)    – default true
      agent           (bool)    – qemu-guest-agent, default true
      started         (bool)    – start after create, default true
      on_boot         (bool)    – start at host boot, default true
      os_type         (string)  – "l26" Linux, "win10" Windows, etc.

      ip_address      (string)  – CIDR or "dhcp"
      gateway         (string)
      dns_servers     (list of strings)
      dns_domain      (string)
      cloud_init_user (string)
      ssh_keys        (list of strings)
      ci_datastore    (string)

      networks = [
        {
          vnet     = "vnet0"   # bridge / SDN VNet name (required)
          model    = "virtio"  # optional
          vlan_id  = 100       # optional dot1q tag
          firewall = false     # optional
        }
      ]

    Example:
      vms = {
        web-01 = {
          template   = "ubuntu-2404"
          cores      = 4
          memory_mb  = 4096
          disk_gb    = 40
          ip_address = "10.0.100.10/24"
          gateway    = "10.0.100.1"
          networks   = [{ vnet = "vnet0" }]
          tags       = ["web", "prod"]
        }
        db-01 = {
          template  = "debian-12"
          memory_mb = 8192
          disk_gb   = 80
          networks  = [
            { vnet = "vnet0" },
            { vnet = "vnet1" }
          ]
        }
      }
  EOT
  type    = map(any)
  default = {}
}
