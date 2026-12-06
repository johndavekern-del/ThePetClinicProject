variable "runner_ipv4_address" {
  description = "Static address for the operations runner VM."
  type        = string
  default     = "10.10.0.10"
}

variable "proxmox_endpoint" {
  description = "Proxmox API endpoint."
  type        = string
}

variable "proxmox_api_token" {
  description = "Proxmox API token."
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip Proxmox TLS verification only for a trusted private-CA exception."
  type        = bool
  default     = false
}

variable "proxmox_node" {
  description = "Proxmox node that hosts the runner."
  type        = string
  default     = "pve"
}

variable "template_vm_id" {
  description = "Cloud-init template VM ID."
  type        = number
}

variable "datastore_id" {
  description = "Proxmox datastore."
  type        = string
  default     = "local-lvm"
}

variable "cloud_init_datastore_id" {
  description = "Cloud-init drive datastore."
  type        = string
  default     = "local-lvm"
}

variable "bridge" {
  description = "Management bridge."
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "Management VLAN."
  type        = number
  default     = 10
}

variable "ipv4_prefix_length" {
  description = "Management subnet prefix."
  type        = number
  default     = 24
}

variable "ipv4_gateway" {
  description = "Management gateway."
  type        = string
  default     = "10.10.0.1"
}

variable "dns_servers" {
  description = "DNS resolvers."
  type        = list(string)
  default     = ["10.10.0.2", "1.1.1.1"]
}

variable "dns_domain" {
  description = "Management DNS search domain."
  type        = string
  default     = "ops.petclinic.internal"
}

variable "ssh_username" {
  description = "Cloud-init and Ansible SSH user."
  type        = string
  default     = "petclinic"
}

variable "ssh_public_keys" {
  description = "SSH public keys."
  type        = list(string)
  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH public key is required."
  }
}

variable "vm_id" {
  description = "Runner VM ID."
  type        = number
  default     = 101
}

variable "cpu_cores" {
  description = "Runner CPU cores."
  type        = number
  default     = 2
}

variable "memory_mb" {
  description = "Runner memory in MiB."
  type        = number
  default     = 4096
}

variable "disk_size_gb" {
  description = "Runner OS disk in GiB."
  type        = number
  default     = 80
}

variable "pool_id" {
  description = "Proxmox resource pool for the operations VM."
  type        = string
  default     = "petclinic-ops"
}
