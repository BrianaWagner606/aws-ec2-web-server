#!/bin/bash
# ==============================================================
# USER DATA SCRIPT
# This runs automatically on first boot of each EC2 instance.
# The ASG uses this to bootstrap every new instance identically.
# ==============================================================

# Update all packages
yum update -y

# Install nginx web server
yum install -y nginx

# Write a simple HTML page that shows which instance served the request.
# The instance ID and AZ are fetched from the EC2 Instance Metadata Service (IMDS).
INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)
AVAILABILITY_ZONE=$(curl -s http://169.254.169.254/latest/meta-data/placement/availability-zone)

cat > /usr/share/nginx/html/index.html <<EOF
<!DOCTYPE html>
<html>
<head>
  <title>AWS EC2 Web Server Lab</title>
  <style>
    body { font-family: Arial, sans-serif; background: #f4f4f4; display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; }
    .card { background: white; padding: 2rem 3rem; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); text-align: center; }
    h1 { color: #FF9900; }
    .meta { color: #555; font-size: 0.9rem; margin-top: 1rem; }
  </style>
</head>
<body>
  <div class="card">
    <h1>It works!</h1>
    <p>This request was served by:</p>
    <p><strong>Instance ID:</strong> ${INSTANCE_ID}</p>
    <p><strong>Availability Zone:</strong> ${AVAILABILITY_ZONE}</p>
    <p class="meta">Reload to see the ALB route to a different instance.</p>
  </div>
</body>
</html>
EOF

# Start nginx and enable it to start on reboot
systemctl start nginx
systemctl enable nginx
