variable "env" { 
    type = string 
}

variable "network_name" { 
    type = string 
}

variable "external_port" { 
    type = number 
}

variable "backend_instances" { 
    type = list(string) 
}

variable "lb_policy" {
    description = "Política de balanceo: vacío para Round-Robin, o 'least_conn;'"
    type = string
    default = ""
}

variable "restart_policy" {
    type    = string
    default = "unless-stopped"
}