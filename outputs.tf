output "vpc_id" {
  value = module.vpc.vpc_id
}

output "windows_public_ip" {
  description = "Connect to Windows via RDP using this IP"
  value       = module.ec2_windows.public_ip
}

output "linux_private_ip" {
  description = "Connect to Linux from Windows via RDP/SSH using this IP"
  value       = module.ec2_linux.private_ip
}

output "s3_bucket_arn" {
  value = module.s3.bucket_arn
}
