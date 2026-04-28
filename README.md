# Terraform for AWS — Infrastructure as Code with CI/CD

> **Fair Warning: ⚠️ AI Slop! 🤖** This entire repo - code, comments, README, even this disclaimer was lovingly mass-produced by an AI. The human mostly just hit "approve" and sipped coffee. If you spot something that reads like a robot trying too hard to sound helpful... that's because it is. Proceed with healthy skepticism, a sense of humor, and maybe a `terraform plan` before you `terraform apply` anything. You've been warned.

[![Terraform](https://img.shields.io/badge/Terraform-1.14.9-7B42BC?logo=terraform)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Provider%20~%3E%206.0-FF9900?logo=amazonaws)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A complete, production-ready setup for managing AWS infrastructure using **Terraform** with **GitHub Actions CI/CD**. This repository documents the journey from zero to a fully automated infrastructure pipeline — designed to be educational, secure, and easy to follow.

**What does this project do?** It provisions and manages AWS resources (S3 buckets, IAM roles, EC2 instances, etc.) using Terraform, with all changes validated and deployed through GitHub Actions. Authentication between GitHub and AWS uses **OIDC federation** — no long-lived AWS access keys needed. Every infrastructure change goes through a code review process: open a PR → see the plan → merge → manually apply.

---

## Architecture

![Terraform AWS CI/CD Architecture](docs/architecture.png)

**Flow summary:**
1. **Developer** pushes code to the **GitHub Repository**
2. **GitHub Actions** workflows trigger based on the event (PR, push to master, manual dispatch)
3. Workflows run inside a custom **Docker image** (pulled from Docker Hub) with Terraform, AWS CLI & TFLint
4. **OIDC token exchange** — GitHub Actions presents a JWT to AWS STS (no long-lived secrets!)
5. AWS **IAM roles** (Plan = read-only, Apply = scoped write) grant temporary credentials
6. Terraform reads/writes **state** in S3 and manages **infrastructure** (EC2, IAM, etc.)

---

## Repository Structure

```
terraform-for-aws/
├── .github/
│   ├── FUNDING.yml                 # Sponsor button config (fill in your links)
│   ├── ISSUE_TEMPLATE/
│   │   ├── bug-report.yml          # Bug report form
│   │   ├── feature-request.yml     # Feature request form
│   │   └── config.yml              # Issue template chooser
│   ├── PULL_REQUEST_TEMPLATE.md    # PR checklist
│   ├── dependabot.yml.example      # Auto-update config (rename to enable)
│   └── workflows/
│       ├── docker-publish.yml      # Build & push Docker toolbox image (disabled)
│       ├── terraform.yml           # Validate + Plan (disabled)
│       └── terraform-apply.yml     # Manual Apply (disabled)
├── docs/
│   ├── architecture.png            # Architecture diagram
│   └── social-preview.png          # GitHub social preview image
├── terraform-environments/         # Root module — "what" to deploy
│   ├── versions.tf                 # Terraform + provider version pins
│   ├── variables.tf                # Input variables with validation
│   ├── main.tf                     # Module calls + demo EC2 instance
│   ├── outputs.tf                  # Output values (ARNs, IPs, etc.)
│   └── terraform.tfvars.example    # Template for your variable values
├── terraform-modules/              # Reusable modules — "how" to deploy
│   ├── state-backend/              # S3 bucket + DynamoDB for state
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── iam-github-oidc/            # OIDC provider + IAM roles
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
├── Dockerfile                      # Multi-stage build: Terraform + AWS CLI + TFLint
├── Makefile                        # Build/test/push/scan helpers
├── CODE_OF_CONDUCT.md              # Community standards
├── CONTRIBUTING.md                 # How to contribute
├── SECURITY.md                     # Vulnerability reporting policy
├── .gitignore                      # Terraform + Docker + IDE ignores
├── .dockerignore                   # Keep Docker build context small
├── LICENSE                         # MIT License
└── README.md                       # You are here
```

---

## Prerequisites

### Accounts

| Service | What you need | Cost |
|---------|--------------|------|
| **AWS** | AWS account with admin access (for initial setup) | Free Tier eligible |
| **GitHub** | GitHub account with a repository | Free |
| **Docker Hub** | Docker Hub account (for storing the toolbox image) | Free (1 private repo) |

### Local Tools

| Tool | Version | Purpose |
|------|---------|---------|
| **Terraform** | >= 1.14.0 | Infrastructure as Code |
| **AWS CLI** | v2 | AWS authentication + configuration |
| **Docker** | >= 20.0 | Build the toolbox container image |
| **Git** | >= 2.0 | Version control |

---

## Quick Start

### Step 1: Clone the Repository

```bash
git clone https://github.com/YOUR_GITHUB_USERNAME/terraform-for-aws.git
cd terraform-for-aws
```

### Step 2: Configure AWS Credentials Locally

```bash
# Configure your AWS CLI with admin credentials (for initial bootstrap only)
aws configure
# Enter your Access Key ID, Secret Access Key, region (us-east-1), and output format (json)
```

> **Why admin access?** The initial bootstrap creates IAM roles and an OIDC provider, which requires IAM write permissions. After setup, all changes go through the scoped CI/CD roles.

### Step 3: Set Your Variables

```bash
cd terraform-environments
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your values:

```hcl
aws_region        = "us-east-1"
state_bucket_name = "tf-state-demo-xxxxx"      # Must be globally unique!
github_repo       = "YOUR_GITHUB_USERNAME/terraform-for-aws"
environment       = "dev"
```

### Step 4: Build the Docker Toolbox Image

```bash
# From the repository root
make build DOCKER_REPO=your-dockerhub-username
make test DOCKER_REPO=your-dockerhub-username
make push DOCKER_REPO=your-dockerhub-username
```

### Step 5: Bootstrap Infrastructure (First Run)

```bash
cd terraform-environments

# Initialize Terraform (downloads providers)
terraform init

# Preview what will be created
terraform plan

# Create all resources (S3 bucket, DynamoDB table, OIDC provider, IAM roles, demo EC2)
terraform apply
```

### Step 6: Migrate State to S3 (Optional but Recommended)

After the S3 bucket is created, migrate your local state to remote storage:

1. Open `terraform-environments/versions.tf`
2. Uncomment the `backend "s3"` block
3. Update the bucket name to match your `state_bucket_name`
4. Run the migration:

```bash
terraform init -migrate-state
```

Terraform will ask: *"Do you want to copy existing state to the new backend?"* — answer **yes**.

### Step 7: Configure GitHub Repository

After `terraform apply`, the outputs tell you exactly what to configure:

```bash
# View the outputs
terraform output github_secrets
terraform output github_variables
```

**Add Secrets** (Settings → Secrets and variables → Actions → Secrets):

| Secret | Value |
|--------|-------|
| `AWS_PLAN_ROLE_ARN` | ARN from `terraform output plan_role_arn` |
| `AWS_APPLY_ROLE_ARN` | ARN from `terraform output apply_role_arn` |
| `DOCKERHUB_USERNAME` | Your Docker Hub username |
| `DOCKERHUB_TOKEN` | Your Docker Hub personal access token |

**Add Variables** (Settings → Secrets and variables → Actions → Variables):

| Variable | Value |
|----------|-------|
| `DOCKERHUB_USERNAME` | Your Docker Hub username |
| `TF_VAR_github_repo` | `YOUR_GITHUB_USERNAME/terraform-for-aws` |
| `TF_VAR_state_bucket_name` | Your S3 bucket name |

> **Why both secret and variable for DOCKERHUB_USERNAME?** The secret is used for Docker Hub login (authentication). The variable is used for the image tag reference (non-sensitive, visible in logs).

### Step 8: Push and Verify

```bash
git add .
git commit -m "Initial infrastructure setup"
git push origin master
```

The GitHub Actions workflows should now trigger. Check the Actions tab to verify everything works.

---

## Components in Detail

### Docker Toolbox Image

The Dockerfile creates a consistent tooling environment with:

| Tool | Version | Purpose |
|------|---------|---------|
| Terraform | 1.14.9 | Infrastructure as Code engine |
| AWS CLI v2 | 2.34.35 | AWS API interaction |
| TFLint | 0.55.1 | Terraform linting and best practices |
| Git | (system) | Module fetching |
| jq | (system) | JSON processing |

**Security features:**

- **Multi-stage build** — build dependencies don't end up in the final image
- **PGP signature verification** — AWS CLI binary is cryptographically verified
- **SHA-256 checksum verification** — TFLint binary integrity is verified
- **Non-root user (UID 1001)** — containers run as an unprivileged user
- **Minimal base image** — `debian:bookworm-slim` reduces attack surface

**Why a custom image instead of official Terraform image?** The official `hashicorp/terraform` image only includes Terraform. We need AWS CLI for authentication and TFLint for linting. A custom image bundles everything, ensuring version consistency across all CI/CD runs.

---

### Terraform Modules

#### `state-backend` — Remote State Storage

**What it creates:**

| Resource | Purpose |
|----------|---------|
| S3 Bucket | Stores `.tfstate` files with versioning, encryption, and public access blocks |
| DynamoDB Table | Legacy state locking table (kept for compatibility; S3-native locking is preferred) |

**Why remote state?** Local state files (on your laptop) have problems:
- They can be lost (laptop crash, accidental deletion)
- They can't be shared (team collaboration)
- They can't be locked (concurrent modifications corrupt state)

S3 backend solves all of these. With `use_lockfile = true`, Terraform creates `.tflock` files directly in S3 for state locking — no DynamoDB needed.

**Why keep DynamoDB if we don't use it?** Backward compatibility. If you ever need to revert to an older Terraform version that doesn't support `use_lockfile`, the DynamoDB table is ready. The table uses PROVISIONED billing with 2 RCU / 2 WCU to stay within the Free Tier.

#### `iam-github-oidc` — OIDC Authentication

**What it creates:**

| Resource | Purpose |
|----------|---------|
| OIDC Provider | Tells AWS to trust GitHub Actions identity tokens |
| Plan Role | Read-only IAM role for `terraform plan` |
| Apply Role | Scoped write IAM role for `terraform apply` |

See the [OIDC Authentication](#oidc-authentication) and [IAM Role Permissions](#iam-role-permissions) sections below for details.

---

### GitHub Actions Workflows

#### 1. `terraform.yml` — Validate & Plan

**Triggers:** PRs and pushes to `master` (when terraform files change)

**What it does:**

1. **Validate job:** Checks formatting (`terraform fmt`), syntax (`terraform validate`), and best practices (`tflint`)
2. **Plan job:** Runs `terraform plan` to show what would change. On PRs, posts the plan as a comment with AWS account IDs sanitized.

**Why sanitize account IDs?** AWS account IDs aren't exactly secret, but exposing them in public PR comments is unnecessary. The regex `s/[0-9]\{12\}/***ACCOUNT_ID***/g` replaces all 12-digit numbers.

#### 2. `terraform-apply.yml` — Manual Apply

**Triggers:** Manual only (`workflow_dispatch`)

**What it does:**

1. Requires typing "apply" as confirmation
2. Runs `terraform plan` and saves the plan file as an artifact
3. Downloads the plan file and runs `terraform apply` using that exact plan

**Why manual instead of auto-apply on merge?** Infrastructure changes should be intentional. Auto-apply means a merged typo could destroy resources. Manual apply gives you one last chance to verify.

**Why not GitHub Environments with required reviewers?** GitHub Environments with protection rules (required reviewers) requires **GitHub Pro** for private repos. Since this project targets personal accounts that may use GitHub Free, we use `workflow_dispatch` as the gate instead.

#### 3. `docker-publish.yml` — Build & Push Docker Image

**Triggers:** Push to `master` (when Dockerfile or Makefile changes)

**What it does:** Builds the Docker toolbox image and pushes it to Docker Hub with both `latest` and SHA-tagged versions.

---

### OIDC Authentication

OIDC (OpenID Connect) is the modern way to authenticate GitHub Actions with AWS. Here's how it works step by step:

```mermaid
sequenceDiagram
    participant GH as GitHub Actions
    participant GHOIDC as GitHub OIDC Provider
    participant STS as AWS STS
    participant IAM as IAM OIDC Provider
    participant AWS as AWS Resources

    GH->>GHOIDC: 1. Request OIDC token (JWT)
    GHOIDC-->>GH: Token with claims (repo, branch, event)

    GH->>STS: 2. AssumeRoleWithWebIdentity (token + role ARN)

    STS->>IAM: 3. Validate token signature
    IAM-->>STS: Token is valid

    Note over STS: 4. Check trust policy:<br/>✓ Audience = sts.amazonaws.com<br/>✓ Subject = repo:owner/name:ref:...<br/>✓ Branch/event matches conditions

    STS-->>GH: 5. Temporary credentials (1 hour TTL)

    GH->>AWS: 6. API calls with temporary credentials
    AWS-->>GH: Results

    Note over GH,AWS: Credentials auto-expire after 1 hour.<br/>No secrets stored. No rotation needed.
```

**Why OIDC instead of access keys?**

| Feature | Access Keys | OIDC |
|---------|------------|------|
| Credential lifetime | Permanent until rotated | 1 hour (auto-expire) |
| Secret management | Must store in GitHub Secrets | No secrets needed |
| Rotation | Manual | Automatic (every run gets fresh creds) |
| Blast radius | Unlimited until revoked | Limited to session duration |
| Audit trail | Hard to attribute to specific run | Each token identifies the exact workflow, repo, branch, and event |

---

### Security Model — 7 Layers of Defense in Depth

| Layer | What | How |
|-------|------|-----|
| **1. OIDC federation** | No permanent credentials | GitHub Actions gets fresh, 1-hour credentials per run |
| **2. Repository-scoped trust** | Only YOUR repo can assume the roles | Trust policy checks `repo:owner/name` in the OIDC subject claim |
| **3. Branch-scoped trust** | Apply limited to master branch | Apply role trust requires `ref:refs/heads/master` — PRs and feature branches can only plan |
| **4. Least-privilege roles** | Plan can't modify, Apply can't escalate | Two separate IAM roles with different permission sets |
| **5. Explicit IAM deny** | Prevent privilege escalation | Apply role explicitly denies `iam:CreateUser`, `iam:AttachRolePolicy`, `iam:PassRole`, etc. |
| **6. State encryption** | Protect sensitive values in state | S3 bucket uses KMS encryption + TLS-only access |
| **7. Manual apply gate** | Human in the loop | `workflow_dispatch` requires someone to deliberately trigger apply |

---

### IAM Role Permissions

#### Plan Role (read-only)

| Permission | Why |
|-----------|-----|
| `s3:Get*`, `s3:List*` on state bucket | Read current state file |
| `s3:PutObject`, `s3:DeleteObject` on state bucket | Create/release `.tflock` lock files |
| `dynamodb:GetItem/PutItem/DeleteItem` | Legacy state lock operations |
| `ec2:Describe*` | Read EC2 resources for plan |
| `s3:GetBucket*` (general) | Read S3 bucket configurations for plan |
| `iam:Get*`, `iam:List*` | Read IAM resources for plan |
| `dynamodb:Describe*`, `dynamodb:ListTagsOfResource` | Read DynamoDB configurations |
| `kms:DescribeKey`, `kms:GetKeyPolicy` | Read KMS key configurations |
| `ssm:GetParameter*` | Resolve AMI IDs via SSM parameters |

**What this role CANNOT do:** Create, modify, or delete any infrastructure. Even if a plan workflow is compromised, the attacker can only see (not change) your resources.

#### Apply Role (scoped write)

Has everything the Plan role has, PLUS:

| Permission | Why |
|-----------|-----|
| `ec2:*` | Create/modify/delete EC2 resources |
| `s3:CreateBucket`, `s3:PutBucket*`, etc. | Manage S3 buckets (state-backend module) |
| `dynamodb:UpdateItem/UpdateTable/TagResource` | Manage DynamoDB tables |
| `kms:CreateGrant`, `kms:Encrypt/Decrypt` | Use KMS keys for encryption |

**What this role CANNOT do (explicit deny):**

| Denied Action | Why |
|--------------|-----|
| `iam:CreateUser` | Prevent creating backdoor users |
| `iam:CreateAccessKey` | Prevent creating permanent credentials |
| `iam:AttachRolePolicy` / `iam:PutRolePolicy` | Prevent privilege escalation |
| `iam:UpdateAssumeRolePolicy` | Prevent modifying trust policies |
| `iam:CreateRole` / `iam:DeleteRole` | Prevent role manipulation |
| `iam:PassRole` | Prevent assigning roles to other services |
| `organizations:*` / `account:*` | Prevent org-level changes |

---

## How to Add Your Own Infrastructure

The demo EC2 instance shows the pattern. Here's how to add your own resources:

### Example: Add an S3 Bucket

**1. Add a variable** in `terraform-environments/variables.tf`:

```hcl
variable "my_bucket_name" {
  description = "Name of my custom S3 bucket."
  type        = string
  default     = "my-app-data-bucket"
}
```

**2. Add the resource** in `terraform-environments/main.tf`:

```hcl
resource "aws_s3_bucket" "my_bucket" {
  bucket = var.my_bucket_name

  tags = {
    Name        = var.my_bucket_name
    Environment = var.environment
  }
}
```

**3. Add an output** in `terraform-environments/outputs.tf`:

```hcl
output "my_bucket_arn" {
  description = "ARN of my custom S3 bucket."
  value       = aws_s3_bucket.my_bucket.arn
}
```

**4. Preview and apply:**

```bash
cd terraform-environments
terraform plan    # See what will be created
terraform apply   # Create it (or push to trigger CI/CD)
```

> **Tip:** For new AWS service types, you may need to add permissions to the Plan and Apply IAM roles in the `iam-github-oidc` module.

---

## State Migration Guide (Local → S3)

If you started with local state and want to migrate to S3:

```bash
cd terraform-environments

# 1. Verify current state is healthy
terraform plan   # Should show "No changes"

# 2. Uncomment the backend "s3" block in versions.tf
#    Update the bucket name to your actual bucket

# 3. Run migration
terraform init -migrate-state

# 4. Terraform will ask:
#    "Do you want to copy existing state to the new backend?"
#    Answer: yes

# 5. Verify migration succeeded
terraform plan   # Should still show "No changes"

# 6. (Optional) Delete the local state file
#    Only after confirming remote state works!
rm terraform.tfstate terraform.tfstate.backup
```

---

## Troubleshooting

### "Error: No valid credential sources found"

**Cause:** OIDC authentication failed — AWS couldn't validate the GitHub token.

**Solutions:**
1. Verify the OIDC provider exists: `aws iam list-open-id-connect-providers`
2. Check the trust policy matches your repo name exactly
3. Ensure `id-token: write` permission is set in the workflow
4. For the apply workflow, verify you're running from the `master` branch

### "Error: Error acquiring the state lock"

**Cause:** A previous Terraform run crashed without releasing the lock.

**Solutions:**
```bash
# If using S3-native locking (use_lockfile = true):
# Delete the .tflock file from the S3 bucket
aws s3 rm s3://your-bucket-name/terraform.tfstate.tflock

# If using DynamoDB locking (legacy):
terraform force-unlock LOCK_ID
```

### "Error: S3 bucket already exists"

**Cause:** S3 bucket names are globally unique. Someone else has this name.

**Solution:** Change `state_bucket_name` to a unique value. Include random characters, e.g., `tf-state-myproject-a1b2c3`.

### "Error: insufficient permissions"

**Cause:** The IAM role doesn't have the required permissions for the resource you're managing.

**Solution:** Add the necessary permissions to the Plan or Apply role in `terraform-modules/iam-github-oidc/main.tf`. Remember:
- Read permissions → Plan role
- Write permissions → Apply role

### Docker image pull fails in CI

**Cause:** The Docker toolbox image hasn't been pushed to Docker Hub yet.

**Solutions:**
1. Run `make build && make push` locally first
2. Or trigger the `docker-publish.yml` workflow manually

### Plan succeeds but Apply fails with "role cannot be assumed"

**Cause:** The Apply role trust policy is more restrictive than the Plan role. Apply requires `ref:refs/heads/master` — it won't work from PRs or other branches.

**Solution:** Ensure you're running the apply workflow from the `master` branch (which is the default for `workflow_dispatch`).

---

## References

- [Terraform Documentation](https://developer.hashicorp.com/terraform/docs)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS IAM OIDC Identity Providers](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_roles_providers_create_oidc.html)
- [GitHub Actions — Configuring OIDC in AWS](https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [Terraform S3 Backend](https://developer.hashicorp.com/terraform/language/backend/s3)
- [TFLint](https://github.com/terraform-linters/tflint)
- [Docker Multi-Stage Builds](https://docs.docker.com/build/building/multi-stage/)
- [GitHub Actions — Workflow Syntax](https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions)

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.

You are free to use this as a template for your own AWS infrastructure. If you find it helpful, a star on the repo would be appreciated!
