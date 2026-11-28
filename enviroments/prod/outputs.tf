output "web_url" {
    value = module.loadbalancer.lb_url
}

output "web_instances" {
    value = module.webapp.instance_names
}

output "minio_console_url" {
    value = module.storage.minio_console_url
}

output "grafana_url" {
  value = module.monitoring.grafana_url
}

output "prometheus_url" {
  value = module.monitoring.prometheus_url
}