terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

resource "docker_image" "mysql" {
  name = "mysql:8.0"
  keep_locally = true
}

resource "docker_volume" "db_data" {
  name = "db-data-${var.env}"
}

resource "docker_container" "db" {
  name = "db-${var.env}"
  image = docker_image.mysql.image_id
  restart = var.restart_policy

  env = [
    "MYSQL_ROOT_PASSWORD=${var.mysql_root_password}",
    "MYSQL_DATABASE=${var.mysql_database}",
    "MYSQL_USER=${var.mysql_user}",
    "MYSQL_PASSWORD=${var.mysql_password}"
  ]

  volumes {
    volume_name = docker_volume.db_data.name
    container_path = "/var/lib/mysql"
  }

  networks_advanced {
    name = var.network_name
  }

  healthcheck {
    test = ["CMD-SHELL", "mysqladmin ping -h 127.0.0.1 -u root -p\"$MYSQL_ROOT_PASSWORD\" --silent"]
    interval = "10s"
    timeout = "5s"
    retries = 5
    start_period = "30s"
  }
}