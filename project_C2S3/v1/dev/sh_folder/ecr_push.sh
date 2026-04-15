#!/bin/bash

# ECR Push Script
# Builds and pushes SOAR Docker images to ECR

set -e

# Error handler: pause for 60 seconds if error occurs
error_handler() {
    echo ""
    echo "=== ERROR OCCURRED ==="
    echo "Waiting 60 seconds before closing (press Ctrl+C to exit immediately)"
    sleep 60
}

trap error_handler ERR

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOAR_APP_DIR="$PROJECT_ROOT/v1/soar-app"

export AWS_REGION=${AWS_REGION:-"us-east-1"}
export AWS_ACCOUNT_ID=${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}

# Services to build and push
SERVICES=("event-listener" "rule-engine")

echo "=== Building and Pushing SOAR Docker Images ==="
echo "AWS Region: $AWS_REGION"
echo "AWS Account ID: $AWS_ACCOUNT_ID"
echo "ECR Registry: $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"

# Login to ECR
echo "Logging in to Amazon ECR..."
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com

# Build and push each service
for service in "${SERVICES[@]}"; do
    echo ""
    echo "--- Processing service: $service ---"
    
    SERVICE_DIR="$SOAR_APP_DIR/$service"
    if [ ! -d "$SERVICE_DIR" ]; then
        echo "ERROR: Service directory not found: $SERVICE_DIR"
        exit 1
    fi
    
    # Repository name
    REPO_NAME="$service"
    ECR_URI="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$REPO_NAME"
    
    # Create ECR repository if it doesn't exist
    echo "Creating ECR repository if needed..."
    aws ecr describe-repositories --repository-names $REPO_NAME --region $AWS_REGION 2>/dev/null || \
        aws ecr create-repository --repository-name $REPO_NAME --region $AWS_REGION
    
    # Build image
    echo "Building Docker image for $service..."
    docker build -t $ECR_URI:latest \
                 -t $ECR_URI:$(date +%Y%m%d-%H%M%S) \
                 $SERVICE_DIR
    
    # Push image
    echo "Pushing Docker image to ECR..."
    docker push $ECR_URI:latest
    docker push $ECR_URI:$(date +%Y%m%d-%H%M%S)
    
    echo "✓ Successfully pushed $service"
done

echo ""
echo "=== ECR Push Complete ==="
echo ""
echo "=== Waiting 60 seconds before closing (press Ctrl+C to exit immediately) ==="
sleep 60
