# ─── Lookup templates by name ────────────────────────────────────────────────
# Templates are referenced by name in var.vms[*].template
# This data source resolves them to VM IDs at plan time.

locals {
  # Collect unique template names referenced across all VMs
  template_names = toset([
    for vm in values(var.vms) :
    lookup(vm, "template", var.default_template)
  ])
}

data "proxmox_virtual_environment_vm" "templates" {
  for_each  = local.template_names
  node_name = var.default_node
  vm_id     = var.template_ids[each.value]
}
