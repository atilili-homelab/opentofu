# Configuration Provider
variable "proxmox_url" {
  type    = string
  default = "http://10.86.30.10:8006"
}

variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "Passphrase de chiffrement du state, lue dans OpenBao (secret/opentofu/state)"
}

variable "ssh_public_keys" {
  type        = list(string)
  default     = []
  description = "Liste de clés SSH à ajouter aux utilisateurs"
}

variable "ip_base" {
  type    = string
  default = "10.86"
}

variable "nodes" {
  type = map(object({
    address     = string
    template_id = number
  }))
  description = "Noeud du cluster Proxmox : adresse SSH et template Packer de clonage"
}

variable "host_id_min" {
  type    = number
  default = 20
}

variable "host_id_max" {
  type    = number
  default = 99
}

variable "vms" {
  description = "Map des VMs à créer"
  type = map(object({
    target_node = string
    host_id     = number
    # Le reste est optionnel (valeur par défaut du module)
    cores      = optional(number, 1)
    cpu_shares = optional(number, 1024)
    memory     = optional(number, 2048)
    memory_max = optional(number)
    disks = optional(map(object({
      size      = optional(number, 10)
      storage   = optional(string, "local-ZFS")
      interface = optional(string, "scsi0")
      backup    = optional(bool, false)
      replicate = optional(bool, true)
      speed = optional(object({
        iops_read            = optional(number)
        iops_read_burstable  = optional(number)
        iops_write           = optional(number)
        iops_write_burstable = optional(number)
        read                 = optional(number)
        read_burstable       = optional(number)
        write                = optional(number)
        write_burstable      = optional(number)
      }))
      })), {
      root = {}
    })
    gpu_passthrough = optional(bool, false)
    iso_file_id     = optional(string, null)
    started         = optional(bool, true)
    protection      = optional(bool, true)
    backup          = optional(bool, false)
    ha              = optional(string)
    replicate       = optional(bool, false)
    onboot          = optional(bool, true)
    order           = optional(number, null)
    down_delay      = optional(number, null)
    up_delay        = optional(number, null)
    description     = optional(string, null)
    services        = optional(list(string), [])
    tags            = optional(list(string), [])
  }))

  validation {
    condition     = length(distinct([for vm in values(var.vms) : vm.host_id])) == length(var.vms)
    error_message = "Chaque VM doit avoir une ID unique."
  }
  validation {
    condition     = alltrue([for vm in values(var.vms) : contains(keys(var.nodes), vm.target_node)])
    error_message = "Chaque VM doit avoir un target_node déclaré dans var.nodes."
  }
  validation {
    condition     = alltrue([for vm in values(var.vms) : vm.host_id >= var.host_id_min && vm.host_id <= var.host_id_max])
    error_message = "Range d'ID obligatoire des VM = 20 à 99"
  }

  validation {
    condition     = alltrue([for vm in values(var.vms) : vm.ha == null || contains(["started", "stopped", "ignored", "disabled"], vm.ha)])
    error_message = "La valeur de 'ha' doit être 'started', 'stopped', 'ignored', 'disabled' ou null."
  }
  validation {
    condition     = alltrue([for vm in values(var.vms) : vm.backup == anytrue([for d in values(vm.disks) : d.backup])])
    error_message = "backup = true doit être posé sur la VM et sur au moins un de ses disques, ou nulle part : ${join(", ", [for name, vm in var.vms : name if vm.backup != anytrue([for d in values(vm.disks) : d.backup])])}."
  }
  validation {
    condition     = alltrue([for vm in values(var.vms) : vm.ha == null || vm.replicate])
    error_message = "Une VM avec 'ha' doit avoir replicate = true : ${join(", ", [for name, vm in var.vms : name if vm.ha != null && !vm.replicate])}."
  }
  validation {
    condition     = alltrue([for vm in values(var.vms) : !vm.replicate || alltrue([for d in values(vm.disks) : !d.replicate || d.storage == "local-ZFS"])])
    error_message = "Les disques répliqués d'une VM avec replicate = true doivent être sur local-ZFS : ${join(", ", [for name, vm in var.vms : name if vm.replicate && anytrue([for d in values(vm.disks) : d.replicate && d.storage != "local-ZFS"])])}."
  }
}

variable "lxcs" {
  description = "Map des LXC à créer"
  type = map(object({
    target_node      = string
    host_id          = number
    template_file_id = optional(string, "nas-ressources:vztmpl/debian-13-standard_13.1-2_amd64.tar.zst")
    cores            = optional(number, 1)
    memory           = optional(number, 512)
    swap             = optional(number, 0)
    disk_size        = optional(number, 4)
    disk_datastore   = optional(string, "local-ZFS")
    start_on_boot    = optional(bool, true)
    started          = optional(bool, true)
    protection       = optional(bool, true)
    backup           = optional(bool, false)
    ha               = optional(string)
    replicate        = optional(bool, false)
    order            = optional(number, null)
    down_delay       = optional(number, null)
    up_delay         = optional(number, null)
    unprivileged     = optional(bool, true)
    password         = optional(string, null)
    description      = optional(string, null)
    services         = optional(list(string), [])
    tags             = optional(list(string), [])
  }))
  default = {}

  validation {
    condition     = length(distinct([for lxc in values(var.lxcs) : lxc.host_id])) == length(var.lxcs)
    error_message = "Chaque LXC doit avoir un host_id unique."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : contains(keys(var.nodes), lxc.target_node)])
    error_message = "Chaque LXC doit avoir un target_node déclaré dans var.nodes."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : lxc.ha == null || contains(["started", "stopped", "ignored", "disabled"], lxc.ha)])
    error_message = "La valeur de 'ha' doit être 'started', 'stopped', 'ignored', 'disabled' ou null."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : lxc.host_id >= var.host_id_min && lxc.host_id <= var.host_id_max])
    error_message = "Range d'ID obligatoire des LXC = ${var.host_id_min} à ${var.host_id_max}"
  }
  validation {
    condition = length(setintersection(
      [for lxc in values(var.lxcs) : lxc.host_id],
      [for vm in values(var.vms) : vm.host_id],
    )) == 0
    error_message = "Une VM et un LXC partagent un host_id (même IP et même VMID)."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : lxc.target_node != "mininode" || lxc.disk_datastore != "local-ZFS"])
    error_message = "Le storage local-ZFS n'existe pas sur mininode : ${join(", ", [for name, lxc in var.lxcs : name if lxc.target_node == "mininode" && lxc.disk_datastore == "local-ZFS"])}."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : lxc.ha == null || lxc.replicate])
    error_message = "Un LXC avec 'ha' doit avoir replicate = true : ${join(", ", [for name, lxc in var.lxcs : name if lxc.ha != null && !lxc.replicate])}."
  }
  validation {
    condition     = alltrue([for lxc in values(var.lxcs) : !lxc.replicate || lxc.disk_datastore == "local-ZFS"])
    error_message = "Un LXC avec replicate = true doit être sur local-ZFS : ${join(", ", [for name, lxc in var.lxcs : name if lxc.replicate && lxc.disk_datastore != "local-ZFS"])}."
  }
}
