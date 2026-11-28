terraform {
    required_providers {
        docker = {
        source = "kreuzwerker/docker"
        version = "~> 3.0"
        }
    }
}

provider "docker" {}

module "network" {
    source = "../../modules/network"
    env = var.env
}

module "database" {
    source = "../../modules/database"
    env = var.env
    network_name = module.network.network_name
    mysql_root_password = var.mysql_root_password
    mysql_database = var.mysql_database
    mysql_user = var.mysql_user
    mysql_password = var.mysql_password
    restart_policy = "unless-stopped"
}

module "cache" {
    source = "../../modules/cache"
    env = var.env
    network_name = module.network.network_name
    redis_password = var.redis_password
    restart_policy = "unless-stopped"
}

module "webapp" {
    source = "../../modules/webapp"
    env = var.env
    app_dir = abspath("${path.root}/../../app")
    replicas = var.web_replicas
    network_name = module.network.network_name
    db_host = module.database.db_host
    mysql_user = var.mysql_user
    mysql_password = var.mysql_password
    mysql_database = var.mysql_database
    redis_host = module.cache.redis_host
    redis_password = var.redis_password
    restart_policy = "unless-stopped"
}

module "loadbalancer" {
    source = "../../modules/loadbalancer"
    env = var.env
    network_name = module.network.network_name
    external_port = var.lb_port
    backend_instances = module.webapp.instance_names
    lb_policy = var.lb_policy
    restart_policy = "unless-stopped"
}

module "storage" {
  source = "../../modules/storage"
  env = var.env
  network_name = module.network.network_name
  minio_user = var.minio_user
  minio_password = var.minio_password
  api_port = var.minio_api_port
  console_port = var.minio_console_port
  restart_policy = "unless-stopped"
}

module "monitoring" {
  source = "../../modules/monitoring"
  env = var.env
  network_name = module.network.network_name
  prometheus_port = var.prometheus_port
  grafana_port = var.grafana_port
  grafana_user = var.grafana_user
  grafana_password = var.grafana_password
  enable_alerts = true
  restart_policy = "unless-stopped"
}