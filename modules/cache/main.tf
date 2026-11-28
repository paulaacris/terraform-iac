terraform {
  required_providers {
    docker = {
      source = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

resource "docker_image" "redis" {
  name = "redis:7-alpine"
  keep_locally = true
}

resource "docker_container" "cache" {
  name = "cache-${var.env}"
  image = docker_image.redis.image_id
  restart = var.restart_policy
  command = ["redis-server", "--requirepass", var.redis_password]

  env = [
    "REDIS_PASSWORD=${var.redis_password}"
  ]

  networks_advanced {
    name = var.network_name
  }

  healthcheck {
    test = ["CMD-SHELL", "redis-cli -a \"$REDIS_PASSWORD\" --no-auth-warning ping | grep -q PONG"]
    interval = "10s"
    timeout = "3s"
    retries = 5
  }
}