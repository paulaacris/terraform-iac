terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

resource "docker_image" "webapp" {
  name = "pokedex-web:${var.env}"
  build { 
    context = var.app_dir # image using the Dockerfile
  }
}

resource "docker_container" "web" {
  count = var.replicas # loop for creating container replicas
  name = "web-${var.env}-${count.index + 1}"
  image = docker_image.webapp.image_id
  restart = var.restart_policy

  env = concat(
    [
      "APP_ENV=${var.env}",
      "INSTANCE_NAME=web-${var.env}-${count.index + 1}",
      "DB_HOST=${var.db_host}",
      "MYSQL_USER=${var.mysql_user}",
      "MYSQL_PASSWORD=${var.mysql_password}",
      "MYSQL_DATABASE=${var.mysql_database}"
    ],
    # add only if Redis is not empty (prod)
    var.redis_host != "" ? [
      "REDIS_HOST=${var.redis_host}",
      "REDIS_PASSWORD=${var.redis_password}"
    ] : []
  )

  networks_advanced {
    name = var.network_name
  }
}