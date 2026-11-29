terraform {
    required_providers {
        docker = {
        source  = "kreuzwerker/docker"
        version = "~> 3.0"
        }
    }
}

resource "docker_image" "cadvisor" { # lee el consumo de CPU memoria y estado de los contenedores
    name = "gcr.io/cadvisor/cadvisor:v0.49.1"
    keep_locally = true
}

resource "docker_image" "prometheus" { # recoge los cados de cAdvisor
    name         = "prom/prometheus:v2.55.1"
    keep_locally = true
}

resource "docker_image" "loki" { # db logs
    name         = "grafana/loki:3.1.1"
    keep_locally = true
}

resource "docker_volume" "loki_data" {
  name = "loki-data-${var.env}"
}

resource "docker_image" "promtail" { # lee logs de docker y los envia a loki
    name         = "grafana/promtail:3.1.1"
    keep_locally = true
}

resource "docker_image" "grafana" { # web para ver gráficas 
    name         = "grafana/grafana:11.3.0"
    keep_locally = true
}

resource "docker_volume" "grafana_data" {
    name = "grafana-data-${var.env}"
}

# --- CONFIGURACIONES DINÁMICAS ---
locals {
  prometheus_yml = yamlencode(merge(
    {
      global = {
        scrape_interval     = "10s"
        evaluation_interval = "10s"
      }
      scrape_configs = [
        {
          job_name = "prometheus"
          static_configs = [
            { targets = ["localhost:9090"] }
          ]
        },
        {
          job_name = "cadvisor"
          static_configs = [
            { targets = ["cadvisor-${var.env}:8080"] }
          ]
        }
      ]
    },
    var.enable_alerts ? { rule_files = ["/etc/prometheus/alert_rules.yml"] } : {}
  ))

  alert_rules_yml = yamlencode({
    groups = [
      {
        name = "pokedex_alerts"
        rules = [
          {
            alert = "WebInstanceDown"
            expr  = "absent(container_last_seen{name=\"web-${var.env}-1\"})"
            for   = "10s"
            labels = {
              severity = "critical"
            }
            annotations = {
              summary     = "Instancia web-${var.env}-1 caída"
              description = "El contenedor web-${var.env}-1 no responde desde hace más de 10 segundos."
            }
          },
          {
            alert = "HighContainerMemory"
            expr  = "container_memory_usage_bytes{name=~\"web-${var.env}-.*\"} > 150000000"
            for   = "15s"
            labels = {
              severity = "warning"
            }
            annotations = {
              summary     = "Memoria alta en instancia web"
              description = "Un contenedor web supera los 150MB de RAM."
            }
          }
        ]
      }
    ]
  })

  promtail_yml = yamlencode({
    server = {
      http_listen_port = 9080
      grpc_listen_port = 0
    }
    positions = {
      filename = "/tmp/positions.yaml"
    }
    clients = [
      { url = "http://loki-${var.env}:3100/loki/api/v1/push" }
    ]
    scrape_configs = [
      {
        job_name = "docker"
        docker_sd_configs = [
          {
            host             = "unix:///var/run/docker.sock"
            refresh_interval = "5s"
          }
        ]
        relabel_configs = [
          {
            source_labels = ["__meta_docker_container_name"]
            regex         = "/(.*)"
            target_label  = "container"
          }
        ]
      }
    ]
  })

  grafana_datasources_yml = yamlencode({
    apiVersion = 1
    datasources = [
      {
        name      = "Prometheus"
        type      = "prometheus"
        access    = "proxy"
        url       = "http://prometheus-${var.env}:9090"
        isDefault = true
      },
      {
        name   = "Loki"
        type   = "loki"
        access = "proxy"
        url    = "http://loki-${var.env}:3100"
      }
    ]
  })
}

resource "docker_container" "cadvisor" {
    name = "cadvisor-${var.env}"
    image = docker_image.cadvisor.image_id
    restart = var.restart_policy
    privileged = true

    volumes {
        host_path = "/"
        container_path = "/rootfs"
        read_only = true
    }
    volumes {
        host_path = "/var/run"
        container_path = "/var/run"
        read_only = false
    }
    volumes {
        host_path = "/sys"
        container_path = "/sys"
        read_only = true
    }
    volumes {
        host_path = "/var/lib/docker"
        container_path = "/var/lib/docker"
        read_only = true
    }

    networks_advanced {
        name = var.network_name
    }
}

resource "docker_container" "prometheus" {
    name = "prometheus-${var.env}"
    image = docker_image.prometheus.image_id
    restart = var.restart_policy

    ports {
        internal = 9090
        external = var.prometheus_port
    }

    upload {
        content = local.prometheus_yml
        file = "/etc/prometheus/prometheus.yml"
    }

    upload {
        content = local.alert_rules_yml
        file = "/etc/prometheus/alert_rules.yml"
    }

    networks_advanced {
        name = var.network_name
    }
}

resource "docker_container" "loki" {
    name = "loki-${var.env}"
    image = docker_image.loki.image_id
    restart = var.restart_policy
    command = ["-config.file=/etc/loki/local-config.yaml"]

    volumes {
      volume_name    = docker_volume.loki_data.name
      container_path = "/loki"
    }

    networks_advanced {
        name = var.network_name
    }
}

resource "docker_container" "promtail" {
    name = "promtail-${var.env}"
    image = docker_image.promtail.image_id
    restart = var.restart_policy
    command = ["-config.file=/etc/promtail/config.yml"]

    upload {
        content = local.promtail_yml
        file = "/etc/promtail/config.yml"
    }

    volumes {
        host_path = "/var/run/docker.sock"
        container_path = "/var/run/docker.sock"
        read_only = true
    }

    networks_advanced {
        name = var.network_name
    }
}

resource "docker_container" "grafana" {
    name = "grafana-${var.env}"
    image = docker_image.grafana.image_id
    restart = var.restart_policy

    env = [
      "GF_SECURITY_ADMIN_USER=${var.grafana_user}",
      "GF_SECURITY_ADMIN_PASSWORD=${var.grafana_password}"
    ]

    ports {
      internal = 3000
      external = var.grafana_port
    }

    volumes {
      volume_name    = docker_volume.grafana_data.name
      container_path = "/var/lib/grafana"
    }

    upload {
      content = local.grafana_datasources_yml
      file = "/etc/grafana/provisioning/datasources/datasources.yml"
    }

    networks_advanced {
      name = var.network_name
    }
}