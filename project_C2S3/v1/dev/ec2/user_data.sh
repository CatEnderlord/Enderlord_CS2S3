#!/bin/bash

# CI/CD Runner Bootstrap Script
# Installs Terraform, Docker, AWS CLI, and other required tools

set -e

echo "=== Starting CI/CD Runner Bootstrap ==="

# Update system
apt-get update
apt-get upgrade -y

# Install dependencies
apt-get install -y \
    curl \
    wget \
    git \
    unzip \
    python3 \
    python3-pip \
    jq

# Install AWS CLI
echo "Installing AWS CLI..."
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
./aws/install
rm -rf aws awscliv2.zip

# Install Terraform
echo "Installing Terraform..."
TERRAFORM_VERSION="1.5.0"
wget https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip
unzip terraform_${TERRAFORM_VERSION}_linux_amd64.zip -d /usr/local/bin
rm terraform_${TERRAFORM_VERSION}_linux_amd64.zip

# Install Docker
echo "Installing Docker..."
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh
rm get-docker.sh

# Add ubuntu user to docker group
usermod -aG docker ubuntu

# Install git runner (for GitHub Actions self-hosted runner)
echo "Installing GitHub Actions Runner..."
cd /home/ubuntu
mkdir -p actions-runner
cd actions-runner

RUNNER_VERSION=$(curl -s https://api.github.com/repos/actions/runner/releases/latest | grep -E '"tag_name":' | awk '{print $2}' | tr -d '"v,')
curl -o actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz -L https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz
tar xzf actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz
rm actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz

# Install dependencies for runner
./bin/installdependencies.sh

# Change ownership
chown -R ubuntu:ubuntu /home/ubuntu/actions-runner

echo "=== CI/CD Runner Bootstrap Complete ==="
echo "Next steps: Configure and register the GitHub Actions runner"
