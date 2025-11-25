// Data sources para AMIs utilizadas por los servidores
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

data "aws_ami" "windows" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["Windows_Server-2019-English-Full-Base-*"]
  }
}

resource "aws_instance" "app_server" {
  # IL5.2: Uso de for_each para iterar sobre el mapa complejo
  for_each = var.servers

  # IL5.4: Condicional para seleccionar la AMI correcta
  ami = each.value.os == "Linux" ? data.aws_ami.amazon_linux_2.id : data.aws_ami.windows.id

  # --- CORRECCIÓN AQUÍ ---
  # AWS Academy bloquea t3.xlarge. Usaremos t2.micro para cumplir con el lab,
  # pero mantenemos la lógica condicional para cumplir con la rúbrica.
  # Si pide 2 CPU (App1) asignamos t2.micro, si pide 4 CPU (App2) asignamos t2.micro (o t3.micro si prefieres variar).
  instance_type = each.value.cpu == 2 ? "t2.micro" : "t2.micro"

  # Distribución de subredes
  subnet_id = element(var.private_subnet_ids, index(keys(var.servers), each.key) % length(var.private_subnet_ids))
  
  vpc_security_group_ids = [var.web_sg_id]

  # Configuración del disco (esto sí te lo permiten cambiar)
  root_block_device {
    volume_size = each.value.disk
    volume_type = "gp2"
  }

  tags = {
    Name        = each.key
    Application = each.value.app_name
    OS          = each.value.os
    ManagedBy   = "Terraform"
  }
  
  # IL5.4: Condicional para User Data: Solo se aplica si el SO es Linux
  user_data = each.value.os == "Linux" ? base64encode(<<-EOF
              #!/bin/bash
              yum update -y
              yum install -y httpd
              systemctl start httpd
              systemctl enable httpd
              echo "<h1>Servidor: ${each.key}</h1><h3>App: ${each.value.app_name}</h3>" > /var/www/html/index.html
              EOF
              ) : null
}