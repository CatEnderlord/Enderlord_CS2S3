#!/bin/bash

# Bootstrap & Destroy Terraform State
# Creates/destroys S3 bucket and DynamoDB table for remote state management

set -e

# Error handler: pause for 60 seconds if error occurs
error_handler() {
    echo ""
    echo "=== ERROR OCCURRED ==="
    echo "Waiting 60 seconds before closing (press Ctrl+C to exit immediately)"
    sleep 60
}

trap error_handler ERR

AWS_REGION=${AWS_REGION:-"us-east-1"}
PROJECT_NAME=${PROJECT_NAME:-"innovatech-dev-2025"}
ENVIRONMENT=${ENVIRONMENT:-"dev"}

BUCKET_NAME="${PROJECT_NAME}-terraform-state"
DYNAMODB_TABLE="${PROJECT_NAME}-terraform-locks"

# Bootstrap function: Create S3 bucket and DynamoDB table
bootstrap_state() {
    echo "=== Bootstrapping Terraform State ==="
    echo "AWS Region: $AWS_REGION"
    echo "S3 Bucket: $BUCKET_NAME"
    echo "DynamoDB Table: $DYNAMODB_TABLE"

    # Create S3 bucket if it doesn't exist
    echo "Creating S3 bucket..."
    if ! aws s3 ls s3://$BUCKET_NAME --region $AWS_REGION 2>/dev/null; then
        if [ "$AWS_REGION" == "us-east-1" ]; then
            aws s3api create-bucket \
                --bucket $BUCKET_NAME \
                --region $AWS_REGION
        else
            aws s3api create-bucket \
                --bucket $BUCKET_NAME \
                --region $AWS_REGION \
                --create-bucket-configuration LocationConstraint=$AWS_REGION
        fi
        echo "S3 bucket created: $BUCKET_NAME"
    else
        echo "S3 bucket already exists: $BUCKET_NAME"
    fi

    # Enable versioning on S3 bucket
    echo "Enabling versioning on S3 bucket..."
    aws s3api put-bucket-versioning \
        --bucket $BUCKET_NAME \
        --versioning-configuration Status=Enabled \
        --region $AWS_REGION

    # Enable encryption on S3 bucket
    echo "Enabling server-side encryption on S3 bucket..."
    aws s3api put-bucket-encryption \
        --bucket $BUCKET_NAME \
        --server-side-encryption-configuration '{
            "Rules": [{
                "ApplyServerSideEncryptionByDefault": {
                    "SSEAlgorithm": "AES256"
                }
            }]
        }' \
        --region $AWS_REGION

    # Block public access to S3 bucket
    echo "Blocking public access to S3 bucket..."
    aws s3api put-public-access-block \
        --bucket $BUCKET_NAME \
        --public-access-block-configuration \
        BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true \
        --region $AWS_REGION

    # Create DynamoDB table if it doesn't exist
    echo "Creating DynamoDB table for state locking..."
    if ! aws dynamodb describe-table --table-name $DYNAMODB_TABLE --region $AWS_REGION 2>/dev/null; then
        aws dynamodb create-table \
            --table-name $DYNAMODB_TABLE \
            --attribute-definitions AttributeName=LockID,AttributeType=S \
            --key-schema AttributeName=LockID,KeyType=HASH \
            --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
            --region $AWS_REGION
        echo "DynamoDB table created: $DYNAMODB_TABLE"
        
        # Wait for table to be created
        echo "Waiting for DynamoDB table to be created..."
        aws dynamodb wait table-exists --table-name $DYNAMODB_TABLE --region $AWS_REGION
    else
        echo "DynamoDB table already exists: $DYNAMODB_TABLE"
    fi

    echo "=== Terraform State Bootstrap Complete ==="
}

# Destroy function: Delete S3 bucket and DynamoDB table
destroy_state() {
    echo "=== WARNING: Destroying Terraform State Infrastructure ==="
    echo "AWS Region: $AWS_REGION"
    echo "S3 Bucket: $BUCKET_NAME"
    echo "DynamoDB Table: $DYNAMODB_TABLE"
    echo ""
    read -p "Are you sure you want to delete all Terraform state? This cannot be undone. Type 'yes' to confirm: " confirm
    
    if [ "$confirm" != "yes" ]; then
        echo "Destruction cancelled."
        return 0
    fi

    # Delete DynamoDB table
    echo "Deleting DynamoDB table..."
    if aws dynamodb describe-table --table-name $DYNAMODB_TABLE --region $AWS_REGION 2>/dev/null; then
        aws dynamodb delete-table \
            --table-name $DYNAMODB_TABLE \
            --region $AWS_REGION
        echo "DynamoDB table deletion initiated: $DYNAMODB_TABLE"
        
        # Wait for table to be deleted
        echo "Waiting for DynamoDB table to be deleted..."
        aws dynamodb wait table-not-exists --table-name $DYNAMODB_TABLE --region $AWS_REGION
        echo "DynamoDB table deleted successfully"
    else
        echo "DynamoDB table does not exist: $DYNAMODB_TABLE"
    fi

    # Empty and delete S3 bucket
    echo "Emptying S3 bucket..."
    if aws s3 ls s3://$BUCKET_NAME --region $AWS_REGION 2>/dev/null; then
        # Delete all object versions (including delete markers)
        aws s3api list-object-versions \
            --bucket $BUCKET_NAME \
            --region $AWS_REGION \
            --output json | \
        jq -r '.Versions[],.DeleteMarkers[] | "\(.Key)\t\(.VersionId)"' | \
        while IFS=$'\t' read -r key version; do
            aws s3api delete-object \
                --bucket $BUCKET_NAME \
                --key "$key" \
                --version-id "$version" \
                --region $AWS_REGION
        done
        echo "S3 bucket emptied"
        
        # Delete S3 bucket
        echo "Deleting S3 bucket..."
        aws s3 rb s3://$BUCKET_NAME --region $AWS_REGION
        echo "S3 bucket deleted: $BUCKET_NAME"
    else
        echo "S3 bucket does not exist: $BUCKET_NAME"
    fi

    echo "=== Terraform State Infrastructure Destroyed ==="
    echo "Your AWS account is now in default state (Terraform state cleaned up)"
}

# Main script logic
case "${1:-apply}" in
    apply)
        bootstrap_state
        echo ""
        echo "=== Bootstrap Completed Successfully ==="
        ;;
    destroy)
        destroy_state
        echo ""
        echo "=== Destroy Completed Successfully ==="
        ;;
    *)
        echo "Usage: $0 [apply|destroy]"
        echo ""
        echo "  apply      - Create S3 bucket and DynamoDB table for Terraform state (default)"
        echo "  destroy    - Delete S3 bucket and DynamoDB table for Terraform state"
        exit 1
        ;;
esac

echo ""
echo "=== Waiting 60 seconds before closing (press Ctrl+C to exit immediately) ==="
sleep 60
