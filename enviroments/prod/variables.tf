variable "env" { 
    type = string 
}

variable "web_replicas" { 
    type = number 
}

variable "lb_port" { 
    type = number 
}

variable "lb_policy" { 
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

variable "redis_password" { 
    type = string 
}

variable "minio_user"{ 
    type = string 
}

variable "minio_password" { 
    type = string 
}

variable "minio_api_port"{ 
    type = number 
}

variable "minio_console_port" { 
    type = number 
}

variable "prometheus_port" { 
    type = number 
}

variable "grafana_port" { 
    type = number 
}

variable "grafana_user" { 
    type = string 
}

variable "grafana_password" { 
    type = string 
}