output "minio_api_url" {
    value = "http://localhost:${var.api_port}"
}

output "minio_console_url" {
    value = "http://localhost:${var.console_port}"
}