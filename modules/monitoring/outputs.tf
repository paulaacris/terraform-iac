output "grafana_url" {
    value = "http://localhost:${var.grafana_port}"
}

output "prometheus_url" {
    value = "http://localhost:${var.prometheus_port}"
}