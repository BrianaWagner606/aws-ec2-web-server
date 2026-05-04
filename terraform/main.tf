# ==============================================================
# SECURITY GROUP: APPLICATION LOAD BALANCER
# The ALB faces the internet — accepts HTTP/HTTPS from anywhere.
# ==============================================================
resource "aws_security_group" "alb" {
  name        = "${var.project_name}-alb-sg"
  description = "ALB: allow HTTP and HTTPS from the internet"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound (to reach EC2 instances)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-alb-sg"
  }
}

# ==============================================================
# SECURITY GROUP: EC2 INSTANCES
# EC2 only accepts traffic from the ALB — never from the internet directly.
# This is the SG chaining pattern from the VPC lab.
# ==============================================================
resource "aws_security_group" "ec2" {
  name        = "${var.project_name}-ec2-sg"
  description = "EC2 instances: allow HTTP only from the ALB SG"
  vpc_id      = var.vpc_id

  ingress {
    description     = "HTTP from ALB only — SG reference, not CIDR"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Allow all outbound (for yum updates, etc.)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-ec2-sg"
  }
}

# ==============================================================
# APPLICATION LOAD BALANCER (ALB)
# Lives in the public subnets. Routes incoming requests to the
# Target Group, which contains the EC2 instances.
# ALB = Layer 7 (HTTP/HTTPS). NLB = Layer 4 (TCP/UDP).
# Use ALB when you need host/path-based routing or HTTP features.
# ==============================================================
resource "aws_lb" "main" {
  name               = "${var.project_name}-alb"
  internal           = false          # internet-facing
  load_balancer_type = "application"  # ALB, not NLB
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.public_subnet_ids  # must be in public subnets

  # Deletion protection: set to true in production to prevent accidents
  enable_deletion_protection = false

  tags = {
    Name = "${var.project_name}-alb"
  }
}

# ==============================================================
# TARGET GROUP
# The ALB sends traffic here. The target group health-checks
# each EC2 instance and only routes to healthy ones.
# ==============================================================
resource "aws_lb_target_group" "web" {
  name     = "${var.project_name}-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = "/"           # hit the root path
    protocol            = "HTTP"
    matcher             = "200"         # expect HTTP 200 back
    interval            = 30            # check every 30 seconds
    timeout             = 5             # fail if no response in 5s
    healthy_threshold   = 2             # 2 healthy checks = healthy
    unhealthy_threshold = 2             # 2 failed checks = unhealthy
  }

  tags = {
    Name = "${var.project_name}-tg"
  }
}

# ==============================================================
# ALB LISTENER
# Listens on port 80, forwards all traffic to the target group.
# In production: add HTTPS listener on 443 + ACM cert, redirect 80→443.
# ==============================================================
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

# ==============================================================
# IAM ROLE FOR EC2
# EC2 instances need an IAM role to call AWS APIs (e.g. SSM for
# remote access without SSH keys, CloudWatch for logs).
# Never use access keys — attach a role via instance profile.
# ==============================================================
resource "aws_iam_role" "ec2_role" {
  name        = "${var.project_name}-ec2-role"
  description = "Role for EC2 web server instances"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# SSM policy: allows Systems Manager access — remote shell without SSH keys
resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# CloudWatch agent policy: allows instances to push logs and metrics
resource "aws_iam_role_policy_attachment" "ec2_cloudwatch" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

# Instance profile: wrapper that lets EC2 actually use the role
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

# ==============================================================
# LAUNCH TEMPLATE
# Defines everything about the EC2 instances the ASG will launch:
# AMI, instance type, security group, IAM profile, user data.
# Launch Templates replace the older Launch Configurations.
# ==============================================================
resource "aws_launch_template" "web" {
  name_prefix   = "${var.project_name}-lt-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  # Attach the IAM role
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  # Attach the EC2 security group
  vpc_security_group_ids = [aws_security_group.ec2.id]

  # User data: bootstrap script that runs on first boot
  # base64encode() is required — AWS expects user data as base64
  user_data = base64encode(file("${path.module}/../scripts/user_data.sh"))

  # Do not include a key pair — use SSM Session Manager for remote access instead
  # key_name = "your-key" ← don't do this in production

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.project_name}-instance"
    }
  }

  lifecycle {
    create_before_destroy = true  # Create new LT version before deleting old one
  }
}

# ==============================================================
# AUTO SCALING GROUP (ASG)
# Manages a fleet of EC2 instances. Automatically launches new
# instances if one becomes unhealthy, and scales in/out based
# on demand (or schedules).
# ==============================================================
resource "aws_autoscaling_group" "web" {
  name                = "${var.project_name}-asg"
  min_size            = var.asg_min_size
  max_size            = var.asg_max_size
  desired_capacity    = var.asg_desired_capacity

  # Spread instances across private app subnets (one per AZ)
  vpc_zone_identifier = var.private_app_subnet_ids

  # Register new instances with the ALB target group
  target_group_arns = [aws_lb_target_group.web.arn]

  # Use ELB health checks — ASG will replace instances the ALB marks unhealthy
  health_check_type         = "ELB"
  health_check_grace_period = 60  # Give new instances 60s to start before health checks

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  # Wait for instances to pass health checks before marking the ASG healthy
  wait_for_capacity_timeout = "5m"

  tag {
    key                 = "Name"
    value               = "${var.project_name}-asg-instance"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================
# AUTO SCALING POLICY: CPU TRACKING
# Automatically adjusts instance count to keep average CPU at 50%.
# If CPU goes above 50% across all instances, ASG adds more.
# If CPU drops, ASG removes instances (down to min_size).
# ==============================================================
resource "aws_autoscaling_policy" "cpu_tracking" {
  name                   = "${var.project_name}-cpu-tracking"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50.0  # Scale to keep CPU at 50%
  }
}
