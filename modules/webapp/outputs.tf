output "instance_names" {
    # returns the name of the created containers to be passed to the load balancer 
    value = [for c in docker_container.web : c.name]
}