terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.69"
    }
  }
  required_version = ">= 1.5.0"
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure

  ssh {
    agent    = true
    username = var.proxmox_ssh_user
  }
}

# ─── VM Instances ────────────────────────────────────────────────────────────

resource "proxmox_virtual_environment_vm" "vm" {
  for_each = var.vms

  name        = each.key
  description = lookup(each.value, "description", "Managed by Terraform")
  node_name   = lookup(each.value, "node", var.default_node)
  vm_id       = lookup(each.value, "vm_id", null)
  tags        = lookup(each.value, "tags", [])

  # Clone from template
  clone {
    vm_id   = data.proxmox_virtual_environment_vm.templates[lookup(each.value, "template", var.default_template)].vm_id
    full    = lookup(each.value, "full_clone", true)
    retries = 3
  }

  # CPU
  cpu {
    cores   = lookup(each.value, "cores", var.default_cores)
    sockets = lookup(each.value, "sockets", 1)
    type    = lookup(each.value, "cpu_type", "x86-64-v2-AES")
  }

  # Memory
  memory {
    dedicated = lookup(each.value, "memory_mb", var.default_memory_mb)
    floating  = lookup(each.value, "memory_mb", var.default_memory_mb) # enable ballooning
  }

  # Boot disk (resize after clone)
  disk {
    datastore_id = lookup(each.value, "datastore", var.default_datastore)
    interface    = "scsi0"
    size         = lookup(each.value, "disk_gb", var.default_disk_gb)
    iothread     = true
    discard      = "on"
    file_format  = "raw"
  }

  # Network interfaces — supports multiple vnets
  dynamic "network_device" {
    for_each = lookup(each.value, "networks", [{ vnet = var.default_vnet }])
    content {
      bridge   = network_device.value.vnet
      model    = lookup(network_device.value, "model", "virtio")
      vlan_id  = lookup(network_device.value, "vlan_id", null)
      firewall = lookup(network_device.value, "firewall", false)
    }
  }

  # Cloud-init / initialization
  initialization {
    ip_config {
      ipv4 {
        address = lookup(each.value, "ip_address", "dhcp")
        gateway = lookup(each.value, "gateway", null)
      }
    }

    dns {
      servers = lookup(each.value, "dns_servers", var.default_dns_servers)
      domain  = lookup(each.value, "dns_domain", null)
    }

    user_account {
      username = lookup(each.value, "cloud_init_user", var.default_cloud_init_user)
      keys     = lookup(each.value, "ssh_keys", var.default_ssh_keys)
    }

    datastore_id = lookup(each.value, "ci_datastore", var.default_datastore)
  }

  # VM agent
  agent {
    enabled = lookup(each.value, "agent", true)
  }

  # Boot order
  boot_order = ["scsi0"]

  # Start on create
  started          = lookup(each.value, "started", true)
  on_boot          = lookup(each.value, "on_boot", true)
  stop_on_destroy  = true

  operating_system {
    type = lookup(each.value, "os_type", "l26")
  }

  lifecycle {
    ignore_changes = [
      # Ignore disk size changes after initial creation if you resize manually
      # disk,
    ]
  }
}

# ─── SDN VNet Resources ───────────────────────────────────────────────────────

resource "proxmox_virtual_environment_network_linux_vlan" "vnets" {
  for_each = { for k, v in var.vnets : k => v if lookup(v, "create", false) }

  node_name  = lookup(each.value, "node", var.default_node)
  name       = each.key
  vlan       = each.value.vlan_id
  comment    = lookup(each.value, "comment", "Managed by Terraform")
  autostart  = true
}
