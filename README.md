#Jaume Morte Dominguez
Práctica: Arquitectura segura en AWS con Bastion, NAT y ProxyJump (PT1.6)

Requisitos previos

Terraform versión 1.6 o superior.

AWS CLI configurado con credenciales válidas.

Definir tu IP pública para permitir el acceso SSH mediante la variable allowed_ip (formato x.x.x.x/32).

Región de AWS utilizada por defecto: us-east-1.

Procedimiento

Configura o exporta el perfil de AWS si no utilizas el perfil default.

Inicializa el proyecto de Terraform.

Genera el plan de despliegue indicando tu IP pública.

Aplica la infraestructura automáticamente pasando la misma variable de IP.

Comandos a ejecutar:

terraform init

terraform plan -var="allowed_ip=TU_IP/32"

terraform apply -auto-approve -var="allowed_ip=TU_IP/32"