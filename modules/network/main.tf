terraform {
  # oficial docker plugin
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

resource "docker_network" "internal" {
  name  = "pokedex-net-${var.env}"
}