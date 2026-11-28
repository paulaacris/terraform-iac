variable "env" { 
    type = string 
}

variable "network_name" { 
    type = string 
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

variable "enable_alerts" {
    type = bool
    default = false
}

variable "restart_policy" {
    type = string
    default = "unless-stopped"
}