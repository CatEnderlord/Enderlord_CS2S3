#!/bin/bash

# Terraform Orchestration Script
# Runs terraform init, plan, and apply across all modules
# Also handles teardown of resources in reverse order
# Includes AWS_DEFAULT_REGION to prevent region mismatches

# Get script directory and calculate paths
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$(cd "$DEV_DIR/../.." && pwd)"

# Set AWS region environment variables to ensure consistency
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-"us-east-1"}
export AWS_REGION=${AWS_REGION:-"us-east-1"}
export ENVIRONMENT=${ENVIRONMENT:-"dev"}
export TF_VAR_environment=${ENVIRONMENT}
export TF_VAR_aws_region=${AWS_REGION}

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging functions (must be defined before use)
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Pre-flight check: Verify AWS credentials
if ! aws sts get-caller-identity &>/dev/null; then
    log_error "AWS credentials not configured. Run 'aws configure' first."
    exit 1
fi
log_info "AWS Account: $(aws sts get-caller-identity --query Account --output text)"
log_info "AWS Region: $AWS_DEFAULT_REGION"

# Track module status
FAILED_MODULES=()
SKIPPED_MODULES=()
CURRENT_MODULE=""

# Error handler: log error and ask to continue
error_handler() {
    local module=$1
    local command=$2
    echo ""
    echo "╔═══════════════════════════════════════════════════════╗"
    echo "║ ERROR OCCURRED                                        ║"
    echo "╚═══════════════════════════════════════════════════════╝"
    echo "Module: $module"
    echo "Command: $command"
    echo ""
    
    if [ "$CI" = "true" ]; then
        echo "Running in CI mode. Exiting on error."
        FAILED_MODULES+=("$module:error")
        exit 1
    fi
    
    read -p "Continue with next module? (yes/no/retry): " action
    case "$action" in
        retry)
            return 0 # Signal to retry
            ;;
        no)
            FAILED_MODULES+=("$module:error")
            return 1 # Continue to next module
            ;;
        *)
            FAILED_MODULES+=("$module:error")
            return 1 # Continue to next module on yes
            ;;
    esac
}

trap 'error_handler "$CURRENT_MODULE" "${BASH_COMMAND}"' ERR

# Cleanup and exit with 200-second grace period
cleanup_and_exit() {
    local exit_code=$1
    
    echo ""
    echo "╔═══════════════════════════════════════════════════════╗"
    echo "║ SCRIPT EXECUTION COMPLETE                             ║"
    echo "╚═══════════════════════════════════════════════════════╝"
    
    if [ ${#FAILED_MODULES[@]} -gt 0 ]; then
        log_error "Failed modules:"
        for failed in "${FAILED_MODULES[@]}"; do
            echo "  ✗ $failed"
        done
        exit_code=1
    fi
    
    if [ ${#SKIPPED_MODULES[@]} -gt 0 ]; then
        log_warn "Skipped modules:"
        for skipped in "${SKIPPED_MODULES[@]}"; do
            echo "  ⊘ $skipped"
        done
    fi
    
    if [ "$CI" = "true" ]; then
        exit $exit_code
    fi

    echo ""
    echo "Waiting 20000 seconds before closing (press Ctrl+C to exit immediately)"
    sleep 20000
    exit $exit_code
}

trap 'cleanup_and_exit 1' EXIT

# Modules to deploy in order (respecting dependencies)
MODULES=(
    "vpc"
    "subnet"
    "iam"
    "gateway"
    "ecr"
    "codebuild"
    "database"
    "alb"
    "soar"
    "monitoring"
    "sns"
    "grafana"
    "route53"
    "vpn"
    "lambda"
    "ec2"
)

# Reverse for teardown
MODULES_REVERSE=()
i=$((${#MODULES[@]} - 1))
while [ $i -ge 0 ]; do
    MODULES_REVERSE+=("${MODULES[$i]}")
    i=$((i - 1))
done

terraform_init() {
    local module=$1
    log_info "Initializing Terraform for module: $module"
    cd "$DEV_DIR/$module"
    terraform init
}

terraform_plan() {
    local module=$1
    log_info "Planning Terraform for module: $module"
    cd "$DEV_DIR/$module"
    terraform plan -var-file=../terraform.tfvars -input=false -out=tfplan
}

terraform_apply() {
    local module=$1
    log_info "Applying Terraform for module: $module"
    cd "$DEV_DIR/$module"
    
    # Check if tfplan exists, if not create it
    if [ ! -f tfplan ]; then
        log_warn "No tfplan found, creating plan first..."
        terraform plan -var-file=../terraform.tfvars -input=false -out=tfplan || return 1
    fi
    
    terraform apply -auto-approve tfplan || return 1
    log_info "✓ Successfully applied $module"
}

terraform_destroy() {
    local module=$1
    log_warn "Destroying resources for module: $module"
    cd "$DEV_DIR/$module"
    terraform destroy -auto-approve
    log_warn "✓ Successfully destroyed $module"
}

case "${1:-apply}" in
    init)
        log_info "Initializing all modules..."
        for module in "${MODULES[@]}"; do
            CURRENT_MODULE="$module"
            terraform_init "$module" || log_error "Failed to initialize $module"
        done
        log_info "All modules initialized!"
        ;;
    plan)
        log_info "Planning all modules..."
        log_warn "NOTE: Modules with remote state dependencies require those dependencies to be applied first."
        log_warn "Consider using 'tf.sh apply no' for full deployment instead of just planning."
        echo ""
        for module in "${MODULES[@]}"; do
            CURRENT_MODULE="$module"
            terraform_init "$module" || log_error "Failed to initialize $module"
            
            # Check if module has remote state data sources
            if grep -q "data \"terraform_remote_state\"" "$DEV_DIR/$module"/*.tf 2>/dev/null; then
                # Check if dependency modules have been applied by looking for state files
                has_dependencies=false
                for state_module in "${MODULES[@]}"; do
                    [ "$state_module" = "$module" ] && break
                    if [ -f "$DEV_DIR/$state_module/terraform.tfstate" ]; then
                        has_dependencies=true
                        break
                    fi
                done
                
                if [ "$has_dependencies" = false ]; then
                    log_warn "Skipping plan for $module - dependencies not yet applied. Apply a module that has state first."
                    SKIPPED_MODULES+=("$module:dependencies-not-applied")
                    continue
                fi
            fi
            
            terraform_plan "$module" || log_error "Failed to plan $module"
        done
        log_info "All eligible modules planned!"
        ;;
    apply)
        INTERACTIVE=${2:-"yes"}
        log_info "Applying all modules in sequence..."
        log_info "AWS Region: $AWS_DEFAULT_REGION"
        echo ""
        
        module_count=0
        for module in "${MODULES[@]}"; do
            module_count=$((module_count + 1))
            CURRENT_MODULE="$module"
            
            if [ "$INTERACTIVE" = "yes" ]; then
                echo ""
                echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                echo "Module [$module_count/${#MODULES[@]}]: $module"
                echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                read -p "Apply $module? (yes/no/all): " apply_choice
                
                case "$apply_choice" in
                    all)
                        INTERACTIVE="no"
                        ;;
                    skip)
                        SKIPPED_MODULES+=("$module")
                        log_warn "Skipped $module"
                        continue
                        ;;
                    no)
                        SKIPPED_MODULES+=("$module")
                        log_warn "Skipped $module"
                        continue
                        ;;
                    *)
                        ;;
                esac
            fi
            
            terraform_init "$module" || { FAILED_MODULES+=("$module:init"); continue; }
            terraform_plan "$module" || { FAILED_MODULES+=("$module:plan"); continue; }
            terraform_apply "$module" || { FAILED_MODULES+=("$module:apply"); continue; }
            log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        done
        
        # Summary
        echo ""
        echo "╔═══════════════════════════════════════════════════════╗"
        if [ ${#FAILED_MODULES[@]} -eq 0 ]; then
            log_info "✓ All modules deployed successfully!"
        else
            log_error "Some modules failed:"
            for failed in "${FAILED_MODULES[@]}"; do
                echo "  ✗ $failed"
            done
        fi
        
        if [ ${#SKIPPED_MODULES[@]} -gt 0 ]; then
            log_warn "Skipped modules:"
            for skipped in "${SKIPPED_MODULES[@]}"; do
                echo "  ⊘ $skipped"
            done
        fi
        echo "╚═══════════════════════════════════════════════════════╝"
        ;;
    destroy)
        log_warn "DESTROYING ALL RESOURCES!"
        log_warn "This action cannot be undone."
        echo ""
        
        echo ""
        module_count=0
        for module in "${MODULES_REVERSE[@]}"; do
            module_count=$((module_count + 1))
            CURRENT_MODULE="$module"
            echo ""
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
            echo "Destroying [$module_count/${#MODULES_REVERSE[@]}]: $module"
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
            
            log_warn "Destroying..."
            terraform_destroy "$module" || { FAILED_MODULES+=("$module:destroy"); continue; }
        done
        
        # Summary
        echo ""
        echo "╔═══════════════════════════════════════════════════════╗"
        if [ ${#FAILED_MODULES[@]} -eq 0 ]; then
            log_warn "✓ All resources destroyed!"
        else
            log_error "Some modules failed to destroy:"
            for failed in "${FAILED_MODULES[@]}"; do
                echo "  ✗ $failed"
            done
        fi
        echo "╚═══════════════════════════════════════════════════════╝"
        ;;
    *)
        echo "Usage: $0 {init|plan|apply [yes/no]|destroy}"
        echo ""
        echo "Examples:"
        echo "  $0 plan              # Plan all modules"
        echo "  $0 apply             # Interactive mode (confirm each module)"
        echo "  $0 apply no          # Non-interactive mode (deploy all without prompts)"
        echo "  $0 destroy           # Destroy all resources (no prompts)"
        exit 1
        ;;
esac
