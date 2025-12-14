#Jaume Morte Dominguez
output "bastion_public_ip" {
  description = "IP pública del bastión"
  value       = aws_eip.bastion_eip.public_ip
}

output "private_instance_ips" {
  description = "IPs privadas de las instancias"
  value       = [for i in aws_instance.private : i.private_ip]
}

output "ssh_config_file" {
  description = "Ruta del archivo de configuración SSH generado"
  value       = local_file.ssh_config_text.filename
}

output "pem_files" {
  description = "Rutas de las claves privadas generadas"
  value = concat(
    [local_file.bastion_pem.filename],
    [for i in local_file.private_pem : i.filename]
  )
}