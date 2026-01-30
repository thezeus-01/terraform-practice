# --- VPC ---
module "vpc" {
  source       = "./modules/vpc"
  project_name = "ashz_vpc"
  vpc_cidr     = var.vpc_cidr
}

# --- S3 ---
module "s3" {
  source       = "./modules/s3"
  bucket_name  = "store-trash-${random_id.bucket_suffix.hex}"
  project_name = "ashz_vpc"
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# --- IAM for S3 Access ---

resource "aws_iam_role" "ec2_s3_role" {
  name = "ec2-s3-access-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy" "s3_access" {
  name = "s3-bucket-access"
  role = aws_iam_role.ec2_s3_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:ListBucket",
          "s3:DeleteObject"
        ]
        Effect   = "Allow"
        Resource = [
          module.s3.bucket_arn,
          "${module.s3.bucket_arn}/*"
        ]
      },
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2-s3-instance-profile"
  role = aws_iam_role.ec2_s3_role.name
}

# --- EFS Shared Storage (20GB Concept) ---

resource "aws_efs_file_system" "shared_storage" {
  creation_token = "ashz-shared-storage"
  encrypted      = true

  tags = {
    Name = "ashz-shared-efs"
  }
}

# EFS Security Group (Allow NFS 2049 from EC2 SGs)
resource "aws_security_group" "efs_sg" {
  name        = "efs-access-sg"
  description = "Allow NFS traffic from EC2"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [
      aws_security_group.windows_sg.id,
      aws_security_group.linux_sg.id
    ]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_efs_mount_target" "public" {
  file_system_id  = aws_efs_file_system.shared_storage.id
  subnet_id       = module.vpc.public_subnet_ids[0]
  security_groups = [aws_security_group.efs_sg.id]
}

resource "aws_efs_mount_target" "private" {
  file_system_id  = aws_efs_file_system.shared_storage.id
  subnet_id       = module.vpc.private_subnet_ids[0]
  security_groups = [aws_security_group.efs_sg.id]
}

# --- Security Groups ---

# 1. Windows RDG SG (Allow RDP from Internet)
resource "aws_security_group" "windows_sg" {
  name        = "windows-rdp-sg"
  description = "Allow RDP from Internet"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "windows-rdp-sg"
  }
}

# 2. Linux Internal SG (Allow RDP/SSH only from Windows SG)
resource "aws_security_group" "linux_sg" {
  name        = "linux-private-sg"
  description = "Allow access from Windows Bastion"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 3389
    to_port         = 3389
    protocol        = "tcp"
    security_groups = [aws_security_group.windows_sg.id]
  }
  
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.windows_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "linux-private-sg"
  }
}

# --- AMIs ---

data "aws_ami" "windows" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["Windows_Server-2022-English-Full-Base-*"]
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# --- Instances ---

module "ec2_windows" {
  source               = "./modules/ec2"
  name                 = "ashz-windows"
  project_name         = "ashz_vpc"
  ami_id               = data.aws_ami.windows.id
  instance_type        = "t3.medium"
  subnet_id            = module.vpc.public_subnet_ids[0]
  security_group_ids   = [aws_security_group.windows_sg.id]
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name
}

module "ec2_linux" {
  source               = "./modules/ec2"
  name                 = "linux-ash-private"
  project_name         = "ashz_vpc"
  ami_id               = data.aws_ami.amazon_linux.id
  instance_type        = "t3.micro"
  subnet_id            = module.vpc.private_subnet_ids[0]
  security_group_ids   = [aws_security_group.linux_sg.id]
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name
}
