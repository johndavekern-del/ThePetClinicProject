provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure
}

locals {
  environment = "prod"

  vms = {
    web = {
      role         = "web"
      workload     = "web"
      vm_id        = var.vm_ids.web
      cpu_cores    = var.vm_specs.web.cpu_cores
      memory_mb    = var.vm_specs.web.memory_mb
      disk_size_gb = var.vm_specs.web.disk_size_gb
      ipv4_address = var.network.web_ipv4_address
    }
    database = {
      role         = "database"
      workload     = "database"
      vm_id        = var.vm_ids.database
      cpu_cores    = var.vm_specs.database.cpu_cores
      memory_mb    = var.vm_specs.database.memory_mb
      disk_size_gb = var.vm_specs.database.disk_size_gb
      ipv4_address = var.network.database_ipv4_address
    }
    backup = {
      role         = "backup"
      workload     = "backup"
      vm_id        = var.vm_ids.backup
      cpu_cores    = var.vm_specs.backup.cpu_cores
      memory_mb    = var.vm_specs.backup.memory_mb
      disk_size_gb = var.vm_specs.backup.disk_size_gb
      ipv4_address = var.network.backup_ipv4_address
    }
  }
}

module "vm" {
  source   = "../../modules/proxmox-vm"
  for_each = local.vms

  name                    = "${local.environment}-petclinic-${each.value.role}"
  description             = "Pet Clinic ${local.environment} ${each.value.role} server"
  proxmox_node            = var.proxmox_node
  vm_id                   = each.value.vm_id
  pool_id                 = var.pool_id
  template_vm_id          = var.template_vm_id
  template_node_name      = var.template_node_name
  tags                    = ["pet-clinic", local.environment, each.value.role, "k3s"]
  cpu_cores               = each.value.cpu_cores
  memory_mb               = each.value.memory_mb
  disk_size_gb            = each.value.disk_size_gb
  datastore_id            = var.datastore_id
  cloud_init_datastore_id = var.cloud_init_datastore_id
  bridge                  = var.bridge
  vlan_id                 = var.vlan_id
  ipv4_address            = each.value.ipv4_address
  ipv4_prefix_length      = var.network.ipv4_prefix_length
  ipv4_gateway            = var.network.ipv4_gateway
  dns_servers             = var.network.dns_servers
  dns_domain              = var.network.dns_domain
  ssh_username            = var.ssh_username
  ssh_public_keys         = var.ssh_public_keys
}

locals {
  server_hosts = {
    (local.vms.web.role) = {
      ansible_host   = module.vm["web"].ipv4_address
      workload_label = local.vms.web.workload
      vm_role        = local.vms.web.role
    }
  }
  agent_hosts = {
    (local.vms.database.role) = {
      ansible_host   = module.vm["database"].ipv4_address
      workload_label = local.vms.database.workload
      vm_role        = local.vms.database.role
    }
    (local.vms.backup.role) = {
      ansible_host   = module.vm["backup"].ipv4_address
      workload_label = local.vms.backup.workload
      vm_role        = local.vms.backup.role
    }
  }
}

output "ansible_inventory" {
  description = "Generated Ansible inventory for this environment."
  value = yamlencode({
    all = {
      vars = {
        ansible_user                   = var.ssh_username
        ansible_python_interpreter     = "/usr/bin/python3"
        ansible_ssh_common_args        = "-o StrictHostKeyChecking=accept-new"
        pet_clinic_environment         = local.environment
        pet_clinic_web_private_ip      = module.vm["web"].ipv4_address
        pet_clinic_database_private_ip = module.vm["database"].ipv4_address
        pet_clinic_backup_private_ip   = module.vm["backup"].ipv4_address
        k3s_server_url                 = "https://${module.vm["web"].ipv4_address}:6443"
      }
      children = {
        k3s_server = { hosts = local.server_hosts }
        k3s_agent  = { hosts = local.agent_hosts }
      }
    }
  })
}

output "vms" {
  description = "Provisioned VM details by role."
  value = {
    for name, vm in module.vm : name => {
      vm_id        = vm.vm_id
      name         = vm.name
      node_name    = vm.node_name
      ipv4_address = vm.ipv4_address
      workload     = local.vms[name].workload
    }
  }
}

output "control_plane_endpoint" {
  description = "Private Kubernetes API endpoint."
  value       = "https://${module.vm["web"].ipv4_address}:6443"
}
