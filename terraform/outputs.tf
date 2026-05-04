output "alb_dns_name" {
  description = "DNS name of the ALB — paste this in your browser to see the web server"
  value       = aws_lb.main.dns_name
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.main.arn
}

output "target_group_arn" {
  description = "ARN of the ALB target group"
  value       = aws_lb_target_group.web.arn
}

output "asg_name" {
  description = "Name of the Auto Scaling Group"
  value       = aws_autoscaling_group.web.name
}

output "launch_template_id" {
  description = "ID of the EC2 Launch Template"
  value       = aws_launch_template.web.id
}

output "ec2_instance_profile_name" {
  description = "IAM instance profile attached to EC2 instances"
  value       = aws_iam_instance_profile.ec2_profile.name
}

output "alb_security_group_id" {
  description = "Security group ID of the ALB"
  value       = aws_security_group.alb.id
}

output "ec2_security_group_id" {
  description = "Security group ID of the EC2 instances"
  value       = aws_security_group.ec2.id
}
