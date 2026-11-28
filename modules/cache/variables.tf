variable "env" { 
    type = string 
}

variable "network_name" { 
    type = string 
}

variable "redis_password" { 
    type = string 
}

variable "restart_policy" {
  type = string
  default = "unless-stopped"
}