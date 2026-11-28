terraform {
    required_providers {
        docker = {
        source  = "kreuzwerker/docker"
        version = "~> 3.0"
        }
    }
}

resource "docker_image" "nginx" {
    name = "nginx:alpine"
    keep_locally = true
}

locals {
    # Genera las líneas "server web-dev-1:5000;" para cada instancia
    upstream_servers = join("\n        ", [
        for name in var.backend_instances : "server ${name}:5000 max_fails=3 fail_timeout=10s;"
    ])

    nginx_conf = <<-EOT
        events {
            worker_connections 1024;
        }

        http {
            upstream pokedex_backend {
                ${var.lb_policy}
                ${local.upstream_servers}
            }

            server {
                listen 80;

                location / {
                    proxy_pass http://pokedex_backend;
                    proxy_set_header Host $host;
                    proxy_set_header X-Real-IP $remote_addr;
                    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                }
            }
        }
    EOT
}

resource "docker_container" "lb" {
    name = "lb-${var.env}"
    image = docker_image.nginx.image_id
    restart = var.restart_policy

    ports {
        internal = 80
        external = var.external_port
    }

    upload {
        content = local.nginx_conf
        file = "/etc/nginx/nginx.conf"
    }

    networks_advanced {
        name = var.network_name
    }
}