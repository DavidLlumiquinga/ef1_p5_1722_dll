// /tmp/carpeta/.

provider "aws" {
  region = "us-east-1"
}

# SECURITY GROUP DEL BALANCEADOR

resource "aws_security_group" "SG-ELB" {
  name        = "SG-ELB"
  description = "Security Group del Load Balancer"
  vpc_id      = "vpc-09b14f4b1df091d8b"

  ingress {
    description = "HTTP desde Internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Salida hacia las instancias EC2"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# SECURITY GROUP DE LAS INSTANCIAS

resource "aws_security_group" "SG-EC2" {
  name        = "SG-EC2"
  description = "Security Group de las instancias EC2"
  vpc_id      = "vpc-09b14f4b1df091d8b"

  ingress {
    description     = "HTTP solamente desde el ALB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.SG-ELB.id]
  }

  egress {
    description = "Salida para descargar paquetes y GitHub"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


# TARGET GROUP

resource "aws_lb_target_group" "TG-Web" {
  name     = "TG-Web"
  port     = 80
  protocol = "HTTP"
  vpc_id   = "vpc-09b14f4b1df091d8b"
}


# INSTANCIAS EC2 (UN SOLO RECURSO)

resource "aws_instance" "instancias_EC2" {
  count = 3
  ami                    = "ami-0f79cf3a8ae221a95"
  instance_type          = "t2.micro"
  key_name               = "llaves_examen"
  subnet_id              = "subnet-0bade8850f7491fcc"
  vpc_security_group_ids = [aws_security_group.SG-EC2.id]


  user_data = <<-EOF
#!/bin/bash
set -e

dnf update -y
dnf install -y httpd git

systemctl enable httpd

cd /var/www/html

git clone https://github.com/edison-89/app-web-cloud.git app

cp -r app/. /var/www/html/

rm -rf /var/www/html/app

# Crear health check después de publicar la aplicación
echo -n "OK" > /var/www/html/health.html

systemctl start httpd
EOF

  tags = {
    Name = "EC2-Web-${count.index + 1}"
  }
}

# REGISTRO DE LAS EC2 EN EL TARGET GROUP

resource "aws_lb_target_group_attachment" "TG-EC2" {
  count            = 3
  target_group_arn = aws_lb_target_group.TG-Web.arn
  target_id        = aws_instance.instancias_EC2[count.index].id
  port             = 80
}


# APPLICATION LOAD BALANCER

resource "aws_lb" "ALB-Web" {
  name               = "ALB-Web"
  load_balancer_type = "application"
  security_groups = [aws_security_group.SG-ELB.id]
  subnets         = ["subnet-0bade8850f7491fcc","subnet-0aab8f6751d302d5f","subnet-0df7aab0d01bf0940"]
}


