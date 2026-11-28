variable "env" { 
    type = string 
}

variable "network_name" { 
    type = string 
}

variable "minio_user" { 
    type = string 
}

variable "minio_password" { 
    type = string 
}

variable "api_port" { 
    type = number 
}

variable "console_port" { 
    type = number 
}

variable "restart_policy" {
  type    = string
  default = "unless-stopped"
}