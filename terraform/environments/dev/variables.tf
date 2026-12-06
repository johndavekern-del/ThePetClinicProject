variable "proxmox_endpoint" {
  description = "Proxmox API endpoint."
  type        = string
  validation {
    condition     = can(regex("^https?://", var.proxmox_endpoint))
    error_message = "proxmox_endpoint must begin with http:// or https://."
  }
}

variable "proxmox_api_token" {
  description = "Proxmox API token in user@realm!token-id=secret form."
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip Proxmox TLS verification only for a trusted private-CA exception."
  type        = bool
  default     = false
}

variable "proxmox_node" {
  description = "Proxmox node that hosts this environment."
  type        = string
  default     = "pve"
}

variable "template_vm_id" {
  description = "Cloud-init template VM ID."
  type        = number
}

variable "template_node_name" {
  description = "Optional node containing the template."
  type        = string
  default     = null
}

variable "datastore_id" {
  description = "Proxmox datastore for VM disks."
  type        = string
  default     = "local-lvm"
}

variable "cloud_init_datastore_id" {
  description = "Proxmox datastore for cloud-init drives."
  type        = string
  default     = "local-lvm"
}

variable "bridge" {
  description = "Proxmox bridge for the environment VLAN."
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "Environment VLAN tag."
  type        = number
  default     = 20
}

variable "network" {
  description = "Environment network and static addresses."
  type = object({
    ipv4_prefix_length    = number
    ipv4_gateway          = string
    dns_servers           = list(string)
    dns_domain            = string
    web_ipv4_address      = string
    database_ipv4_address = string
    backup_ipv4_address   = string
  })
  validation {
    condition = length(distinct([
      var.network.web_ipv4_address,
      var.network.database_ipv4_address,
      var.network.backup_ipv4_address,
    ])) == 3
    error_message = "Each VM must have a unique IPv4 address."
  }
}

variable "ssh_username" {
  description = "Cloud-init and Ansible SSH user."
  type        = string
  default     = "petclinic"
}

variable "ssh_public_keys" {
  description = "SSH public keys installed on every VM."
  type        = list(string)
  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH public key is required."
  }
}

variable "pool_id" {
  description = "Proxmox resource pool for development VMs."
  type        = string
  default     = "petclinic-dev"
}

variable "vm_ids" {
  description = "VM IDs for web, database, and backup."
  type = object({
    web      = number
    database = number
    backup   = number
  })
  default = {
    web      = 201
    database = 202
    backup   = 203
  }
}

variable "vm_specs" {
  description = "VM sizing by role."
  type = object({
    web = object({
      cpu_cores    = number
      memory_mb    = number
      disk_size_gb = number
    })
    database = object({
      cpu_cores    = number
      memory_mb    = number
      disk_size_gb = number
    })
    backup = object({
      cpu_cores    = number
      memory_mb    = number
      disk_size_gb = number
    })
  })
  default = {
    web = {
      cpu_cores    = 2
      memory_mb    = 4096
      disk_size_gb = 40
    }
    database = {
      cpu_cores    = 2
      memory_mb    = 4096
      disk_size_gb = 40
    }
    backup = {
      cpu_cores    = 1
      memory_mb    = 2048
      disk_size_gb = 50
    }
  }
}
