provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure
}

module "runner" {
  source = "../../modules/proxmox-vm"

  name                    = "ops-petclinic-runner"
  description             = "Pet Clinic operations and GitLab runner server"
  proxmox_node            = var.proxmox_node
  vm_id                   = var.vm_id
  pool_id                 = var.pool_id
  template_vm_id          = var.template_vm_id
  tags                    = ["pet-clinic", "ops", "docker", "runner"]
  cpu_cores               = var.cpu_cores
  memory_mb               = var.memory_mb
  disk_size_gb            = var.disk_size_gb
  datastore_id            = var.datastore_id
  cloud_init_datastore_id = var.cloud_init_datastore_id
  bridge                  = var.bridge
  vlan_id                 = var.vlan_id
  ipv4_address            = var.runner_ipv4_address
  ipv4_prefix_length      = var.ipv4_prefix_length
  ipv4_gateway            = var.ipv4_gateway
  dns_servers             = var.dns_servers
  dns_domain              = var.dns_domain
  ssh_username            = var.ssh_username
  ssh_public_keys         = var.ssh_public_keys
}

output "runner_ipv4_address" {
  description = "Operations runner address."
  value       = module.runner.ipv4_address
}

output "runner_vm" {
  description = "Operations runner VM details."
  value = {
    vm_id        = module.runner.vm_id
    name         = module.runner.name
    node_name    = module.runner.node_name
    ipv4_address = module.runner.ipv4_address
  }
}

output "ansible_inventory" {
  description = "Generated Ansible inventory for the operations Docker runner."
  value = yamlencode({
    all = {
      vars = {
        ansible_user               = var.ssh_username
        ansible_python_interpreter = "/usr/bin/python3"
        ansible_ssh_common_args    = "-o StrictHostKeyChecking=accept-new"
      }
      children = {
        ops_runner = {
          hosts = {
            ops = {
              ansible_host = module.runner.ipv4_address
            }
          }
        }
      }
    }
  })
}
