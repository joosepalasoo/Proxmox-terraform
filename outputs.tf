# ─── VM Outputs ──────────────────────────────────────────────────────────────

output "vm_ids" {
  description = "Map of VM name -> Proxmox VM ID"
  value       = { for k, v in proxmox_virtual_environment_vm.vm : k => v.vm_id }
}

output "vm_ip_addresses" {
  description = "Map of VM name -> list of IP addresses reported by the guest agent"
  value = {
    for k, v in proxmox_virtual_environment_vm.vm : k =>
    try(flatten([for iface in v.network_interface_names : iface]), [])
  }
}

output "vm_mac_addresses" {
  description = "Map of VM name -> list of MAC addresses"
  value = {
    for k, v in proxmox_virtual_environment_vm.vm : k =>
    [for nic in v.network_device : nic.mac_address]
  }
}

output "vnet_names" {
  description = "Names of VNet interfaces created by Terraform"
  value       = keys(proxmox_virtual_environment_network_linux_vlan.vnets)
}
