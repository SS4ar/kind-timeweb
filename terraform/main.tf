terraform {
  required_version = ">= 1.5.3"

  required_providers {
    twc = {
      source = "tf.timeweb.cloud/timeweb-cloud/timeweb-cloud"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}


provider "twc" {}

variable "server_name" {
  type        = string
  default     = "kind-cluster"
  description = "kind cluster"
}

variable "location" {
  type        = string
  default     = "ru-1"
}

variable "disk_type" {
  type        = string
  default     = "nvme"
}

variable "disk_size_gb" {
  type        = number
  default     = 40
}

variable "cpu" {
  type        = number
  default     = 2
}

variable "ram_mb" {
  type        = number
  default     = 4096
}


variable "ansible_user" {
  type        = string
  default     = "root"
}


resource "twc_ssh_key" "default" {
  name = "local-id-rsa"


  body = file(pathexpand("~/.ssh/id_rsa.pub"))
}

data "twc_configurator" "configurator" {
  location  = var.location
  disk_type = var.disk_type
}

data "twc_os" "os" {
  name    = "ubuntu"
  version = "22.04"
}

resource "twc_floating_ip" "vm_ip" {
  availability_zone = "spb-3"
}

resource "twc_server" "vm" {
  name = var.server_name
  os_id = data.twc_os.os.id
  floating_ip_id = twc_floating_ip.vm_ip.id
  configuration {
    configurator_id = data.twc_configurator.configurator.id
    disk = 1024 * var.disk_size_gb
    cpu  = var.cpu
    ram  = var.ram_mb
  }
  ssh_keys_ids = [
    twc_ssh_key.default.id
  ]
}


locals {
  vm_ip = twc_floating_ip.vm_ip.ip
}


locals {
  ansible_hosts_content = templatefile("${path.module}/templates/hosts.tftpl", {
    vm_ip        = local.vm_ip
    ansible_user = var.ansible_user
    server_name  = var.server_name
  })
}

resource "local_file" "ansible_hosts" {
  filename = "${path.module}/../ansible/hosts"
  content  = local.ansible_hosts_content
}

resource "null_resource" "delay" {
  provisioner "local-exec" {
    command = "sleep 200"
  }
}

output "vm_public_ip" {
  value       = local.vm_ip
}

output "ansible_hosts_path" {
  value       = local_file.ansible_hosts.filename
}
