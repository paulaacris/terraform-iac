variable "env" { 
    type = string 
}

variable "app_dir" { 
    type = string 
}

variable "replicas" { 
    type = number 
}

variable "network_name" { 
    type = string 
}

variable "db_host" { 
    type = string 
}

variable "mysql_user" { 
    type = string 
}

variable "mysql_password" { 
    type = string 
}

variable "mysql_database" { 
    type = string 
}

variable "redis_host" {
  type    = string
  default = ""
}

variable "redis_password" {
  type    = string
  default = ""
}

variable "restart_policy" {
  type    = string
  default = "unless-stopped"
}