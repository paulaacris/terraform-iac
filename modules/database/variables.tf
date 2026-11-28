variable "env" { 
    type = string 
}

variable "network_name" { 
    type = string 
}

variable "mysql_root_password" { 
    type = string 
}

variable "mysql_database" { 
    type = string 
}

variable "mysql_user" { 
    type = string 
}

variable "mysql_password" { 
    type = string 
}

variable "restart_policy" {
  type    = string
  default = "unless-stopped"
}