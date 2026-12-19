output "public_ip" {
  description = "Public IP of the application server"
  value       = aws_instance.app.public_ip
}

output "public_dns" {
  description = "Public DNS of the application server"
  value       = aws_instance.app.public_dns
}

output "frontend_url" {
  value = "http://${aws_instance.app.public_dns}"
}

output "status_url" {
  value = "http://${aws_instance.app.public_ip}/status"
}

output "backend_health_urls" {
  value = {
    user    = "http://${aws_instance.app.public_ip}/health/user"
    product = "http://${aws_instance.app.public_ip}/health/product"
    cart    = "http://${aws_instance.app.public_ip}/health/cart"
    order   = "http://${aws_instance.app.public_ip}/health/order"
  }
}
