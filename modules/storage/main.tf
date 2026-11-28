terraform {
    required_providers {
        docker = {
        source  = "kreuzwerker/docker"
        version = "~> 3.0"
        }
    }
}

resource "docker_image" "minio" {
    name = "cgr.dev/chainguard/minio@sha256:37919418497f2f8ac6ef5c18760fcd01d1c8f2d17d36723fae0cb2fae67d8093"
    keep_locally = true
}

resource "docker_volume" "minio_data" {
    name = "minio-data-${var.env}"
}

resource "docker_container" "minio" {
    name = "minio-${var.env}"
    image = docker_image.minio.image_id
    restart = var.restart_policy

    # Arranca el servidor S3 en /data y activa la consola web en el puerto 9001
    command = ["server", "/data", "--console-address", ":9001"]

    env = [
        "MINIO_ROOT_USER=${var.minio_user}",
        "MINIO_ROOT_PASSWORD=${var.minio_password}"
    ]

    ports {
        internal = 9000
        external = var.api_port
    }

    ports {
        internal = 9001
        external = var.console_port
    }

    volumes {
        volume_name = docker_volume.minio_data.name
        container_path = "/data"
    }

    networks_advanced {
        name = var.network_name
    }
}