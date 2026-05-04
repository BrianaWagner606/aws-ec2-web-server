# AWS EC2 Web Server — Load Balanced + Auto Scaling

A production-style compute setup built with Terraform. Deploys a fleet of EC2 instances behind an Application Load Balancer, managed by an Auto Scaling Group. Builds on the `aws-vpc-from-scratch` networking layer.

## Architecture

```
Internet
    │
    ▼
[ALB] — public subnets (us-east-1a, us-east-1b)
    │       alb-sg: 80/443 from 0.0.0.0/0
    │
    ├──▶ EC2 Instance (us-east-1a)  ─┐
    └──▶ EC2 Instance (us-east-1b)  ─┘  private app subnets
              ec2-sg: port 80 from alb-sg only
              IAM role: SSM + CloudWatch
              User data: nginx bootstrap script

Auto Scaling Group
    min: 2 | desired: 2 | max: 4
    CPU Tracking Policy → target 50% CPU
    Health check type: ELB (replaces unhealthy instances)
```

## What This Demonstrates

- Application Load Balancer (ALB) vs Network Load Balancer (NLB)
- Launch Templates (the modern replacement for Launch Configurations)
- Auto Scaling Groups with CPU target tracking
- User data scripts for zero-touch instance bootstrapping
- EC2 IAM roles — SSM for remote access (no SSH keys needed)
- Security group chaining: ALB SG → EC2 SG
- Health checks: how the ALB and ASG detect and replace unhealthy instances

## Technologies

![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=flat&logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-FF9900?style=flat&logo=amazon-aws&logoColor=white)
![EC2](https://img.shields.io/badge/EC2-FF9900?style=flat&logo=amazon-aws&logoColor=white)

## Prerequisites

- `aws-vpc-from-scratch` deployed — you need the VPC ID and subnet IDs
- Terraform >= 1.5.0
- AWS CLI configured (`aws configure`)

## Deploy

**Step 1:** Get your VPC outputs from the previous lab:
```bash
cd ../aws-vpc-from-scratch/terraform
terraform output vpc_id
terraform output public_subnet_ids
terraform output private_app_subnet_ids
```

**Step 2:** Create a `terraform.tfvars` file in the `terraform/` folder:
```hcl
vpc_id                 = "vpc-xxxxxxxxxxxxxxxxx"
public_subnet_ids      = ["subnet-xxxxxxxx", "subnet-yyyyyyyy"]
private_app_subnet_ids = ["subnet-aaaaaaaa", "subnet-bbbbbbbb"]
```

**Step 3:** Deploy:
```bash
cd terraform/
terraform init
terraform plan
terraform apply
```

**Step 4:** Get the ALB URL and open it in your browser:
```bash
terraform output alb_dns_name
```

Reload the page a few times — the ALB will route to different instances and you'll see different Instance IDs.

## Tear Down

```bash
terraform destroy
```

## Key Concepts

### ALB vs NLB

| | Application Load Balancer (ALB) | Network Load Balancer (NLB) |
|---|---|---|
| OSI Layer | Layer 7 (HTTP/HTTPS) | Layer 4 (TCP/UDP) |
| Routing | Path-based, host-based, header-based | IP + port only |
| Use case | Web apps, microservices, APIs | High-performance, low latency, non-HTTP |
| WebSockets | Yes | Yes |
| Static IP | No (DNS name only) | Yes |

**Rule of thumb:** Use ALB for web traffic. Use NLB for everything else (game servers, IoT, databases over TCP).

### Launch Templates vs Launch Configurations

Launch Configurations are **deprecated**. Always use Launch Templates.

| | Launch Configuration | Launch Template |
|---|---|---|
| Versioning | No | Yes — multiple versions |
| Spot instances | Limited | Full support |
| Mixed instance types | No | Yes |
| Updates | Must replace entirely | Create new version |

### Auto Scaling Policies

| Policy Type | How It Works |
|---|---|
| Target Tracking | Maintain a metric at a target value (e.g. CPU at 50%) — recommended |
| Step Scaling | Scale by a fixed amount when a CloudWatch alarm fires |
| Simple Scaling | Like step, but waits for cooldown period before next action |
| Scheduled | Scale up/down at specific times (e.g. 9am weekdays) |

### User Data

Runs **once** on first boot. Used to:
- Install software (`yum install -y nginx`)
- Configure the instance
- Pull app code from S3 or CodeDeploy

The Instance Metadata Service (IMDS) at `169.254.169.254` lets instances discover their own instance ID, AZ, region, and more — no hardcoding needed.

### Why No SSH Keys?

Instead of SSH key pairs, this lab uses **AWS Systems Manager (SSM) Session Manager**:
- No key files to manage or lose
- No port 22 open (smaller attack surface)
- Audit trail: all sessions logged to CloudWatch
- Works even if the instance has no public IP

To open a shell: `aws ssm start-session --target <instance-id>`

## Key Concepts Learned

- **ALB** = Layer 7 load balancer; routes HTTP/HTTPS; use for web apps
- **Target Group** = pool of instances; ALB sends traffic here; health checks happen here
- **Launch Template** = the blueprint for new EC2 instances; versioned
- **ASG** = manages the fleet; replaces unhealthy instances; scales in/out
- **User data** = bootstrap script; runs once on first boot
- **SSM** = remote access without SSH; no key pairs, no port 22
- **CPU Target Tracking** = simplest auto-scaling; set a target, AWS handles the rest
