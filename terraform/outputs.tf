output "web_public_ip" {
  value = aws_eip.web.public_ip
}

output "web_instance_id" {
  value = aws_instance.web.id
}

output "controller_instance_id" {
  value = aws_instance.controller.id
}

output "monitoring_instance_id" {
  value = aws_instance.monitoring.id
}
