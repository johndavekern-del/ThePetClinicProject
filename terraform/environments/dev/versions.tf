terraform {
  required_version = ">= 1.8.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.76.0, < 1.0.0"
    }
  }

  backend "http" {}
}
