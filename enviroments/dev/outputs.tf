output "web_url" {
    value = module.loadbalancer.lb_url
}

output "web_instances" {
    value = module.webapp.instance_names
}