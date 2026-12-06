variable "name" {
  description = "VM name shown in Proxmox."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,62}$", var.name))
    error_message = "The VM name must be lowercase, use only letters, digits and hyphens, and be at most 63 characters."
  }
}

variable "description" {
  description = "Description stored on the Proxmox VM."
  type        = string
  default     = "Managed by Terraform for the Pet Clinique platform"
}

variable "proxmox_node" {
  description = "Proxmox node on which the VM is created."
  type        = string
}

variable "vm_id" {
  description = "Unique numeric VM ID within the Proxmox cluster."
  type        = number

  validation {
    condition     = var.vm_id >= 100 && var.vm_id <= 999999999
    error_message = "The VM ID must be between 100 and 999999999."
  }
}

variable "template_vm_id" {
  description = "VM ID of the cloud-init-enabled Proxmox template."
  type        = number
}

variable "template_node_name" {
  description = "Optional Proxmox node containing the template. Null uses the template's current node."
  type        = string
  default     = null
}

variable "tags" {
  description = "Proxmox tags applied to the VM."
  type        = list(string)
  default     = []
}

variable "cpu_cores" {
  description = "Number of virtual CPU cores."
  type        = number

  validation {
    condition     = var.cpu_cores >= 1 && var.cpu_cores <= 128
    error_message = "CPU cores must be between 1 and 128."
  }
}

variable "cpu_type" {
  description = "Proxmox CPU model. 'host' gives the guest the host CPU features."
  type        = string
  default     = "host"
}

variable "memory_mb" {
  description = "Dedicated memory in MiB. Ballooning is enabled at the same value."
  type        = number

  validation {
    condition     = var.memory_mb >= 512
    error_message = "Memory must be at least 512 MiB."
  }
}

variable "disk_size_gb" {
  description = "Boot disk size in GiB."
  type        = number

  validation {
    condition     = var.disk_size_gb >= 10
    error_message = "The boot disk must be at least 10 GiB."
  }
}

variable "datastore_id" {
  description = "Proxmox datastore used for the VM disk."
  type        = string
}

variable "cloud_init_datastore_id" {
  description = "Proxmox datastore used for the cloud-init drive."
  type        = string
  default     = "local-lvm"
}

variable "bridge" {
  description = "Proxmox network bridge."
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "Optional VLAN tag."
  type        = number
  default     = null

  validation {
    condition     = var.vlan_id == null || (var.vlan_id >= 1 && var.vlan_id <= 4094)
    error_message = "VLAN ID must be between 1 and 4094."
  }
}

variable "ipv4_address" {
  description = "Static IPv4 address assigned through cloud-init."
  type        = string

  validation {
    condition     = can(cidrhost("${var.ipv4_address}/32", 0))
    error_message = "ipv4_address must be a valid IPv4 address."
  }
}

variable "ipv4_prefix_length" {
  description = "IPv4 network prefix length."
  type        = number

  validation {
    condition     = var.ipv4_prefix_length >= 1 && var.ipv4_prefix_length <= 30
    error_message = "The IPv4 prefix length must be between 1 and 30."
  }
}

variable "ipv4_gateway" {
  description = "IPv4 default gateway."
  type        = string

  validation {
    condition     = can(cidrhost("${var.ipv4_gateway}/32", 0))
    error_message = "ipv4_gateway must be a valid IPv4 address."
  }
}

variable "dns_servers" {
  description = "DNS resolver addresses used by the guest."
  type        = list(string)

  validation {
    condition     = length(var.dns_servers) > 0
    error_message = "At least one DNS server is required."
  }
}

variable "dns_domain" {
  description = "DNS search domain for the guest."
  type        = string
}

variable "ssh_username" {
  description = "Cloud-init user created in the VM."
  type        = string
  default     = "petclinic"
}

variable "ssh_public_keys" {
  description = "SSH public keys authorized for the cloud-init user."
  type        = list(string)

  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH public key is required."
  }
}

variable "pool_id" {
  description = "Optional Proxmox resource pool."
  type        = string
  default     = null
}
