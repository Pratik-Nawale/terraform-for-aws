# =============================================================================
# IAM GitHub OIDC Module — Main Configuration
# =============================================================================
# Sets up passwordless authentication between GitHub Actions and AWS using
# OpenID Connect (OIDC). This is the recommended way to authenticate — no
# long-lived access keys needed.
#
# Resources created:
#   1. OIDC Provider — tells AWS to trust GitHub's identity tokens
#   2. Plan Role     — read-only role for terraform plan (PR checks)
#   3. Apply Role    — scoped write role for terraform apply (deployments)
#
# How OIDC works (simplified):
#   1. GitHub Actions workflow requests an OIDC token from GitHub
#   2. Workflow presents this token to AWS STS (AssumeRoleWithWebIdentity)
#   3. AWS validates the token against the OIDC provider configuration
#   4. AWS checks the trust policy conditions (repo, branch, event)
#   5. If everything matches, AWS issues temporary credentials (1 hour)
#
# Security: Two separate roles implement least-privilege:
#   - Plan role: can READ infrastructure state but cannot MODIFY anything
#   - Apply role: can MODIFY infrastructure but has explicit DENY on
#     dangerous IAM operations (preventing privilege escalation)
# =============================================================================

# Get the current AWS account ID for use in ARN construction
data "aws_caller_identity" "current" {}

# ---------------------------------------------------------------------------
# OIDC Provider — GitHub's Identity Provider
# ---------------------------------------------------------------------------
# This tells AWS: "Trust identity tokens issued by GitHub Actions."
# The thumbprint_list is GitHub's TLS certificate thumbprint — AWS uses it
# to verify the authenticity of incoming OIDC tokens.
resource "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"

  # The "audience" claim — who the token is intended for
  client_id_list = ["sts.amazonaws.com"]

  # GitHub Actions OIDC thumbprint
  # AWS uses this to verify the TLS certificate of the OIDC provider
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]

  tags = var.tags
}

# ---------------------------------------------------------------------------
# Plan Role — Read-Only Access for CI
# ---------------------------------------------------------------------------
# This role is assumed during `terraform plan` in pull requests and pushes.
# It can READ state and infrastructure but cannot MODIFY anything.
#
# Trust policy allows:
#   - Push events to master branch
#   - Pull request events (for PR plan comments)

# Trust policy: who can assume this role
data "aws_iam_policy_document" "plan_trust" {
  statement {
    sid     = "AllowGitHubOIDCPlan"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    # Verify the audience claim
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Restrict to specific repo AND specific events:
    #   - ref:refs/heads/master — push to master branch
    #   - pull_request — PR events (for plan comments)
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:ref:refs/heads/master",
        "repo:${var.github_repo}:pull_request",
      ]
    }
  }
}

resource "aws_iam_role" "github_actions_plan" {
  name               = "github-actions-plan"
  assume_role_policy = data.aws_iam_policy_document.plan_trust.json
  tags               = var.tags
}

# Permissions: what this role can do
data "aws_iam_policy_document" "plan_permissions" {
  # S3 state bucket access — read + write (PutObject for .tflock, DeleteObject for .tflock release)
  statement {
    sid    = "S3StateAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetBucketLocation",
      "s3:ListBucket",
      "s3:ListBucketVersions",
      "s3:GetObjectVersion",
      "s3:PutObject",    # Required for S3-native lock file creation
      "s3:DeleteObject",  # Required for S3-native lock file release
    ]
    resources = [
      var.state_bucket_arn,
      "${var.state_bucket_arn}/*",
    ]
  }

  # DynamoDB access — for legacy state locking
  statement {
    sid    = "DynamoDBLockAccess"
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable",
    ]
    resources = [var.dynamodb_table_arn]
  }

  # EC2 read-only — for planning EC2 resources
  statement {
    sid    = "EC2ReadOnly"
    effect = "Allow"
    actions = [
      "ec2:Describe*",
    ]
    resources = ["*"]
  }

  # S3 read-only (general) — for planning S3 resources
  statement {
    sid    = "S3ReadOnly"
    effect = "Allow"
    actions = [
      "s3:GetBucket*",
      "s3:GetObject*",
      "s3:ListBucket*",
      "s3:GetEncryptionConfiguration",
      "s3:GetAccelerateConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:GetBucketPolicy",
      "s3:GetBucketVersioning",
      "s3:GetBucketPublicAccessBlock",
      "s3:GetBucketAcl",
      "s3:GetBucketLogging",
      "s3:GetBucketObjectLockConfiguration",
      "s3:GetBucketTagging",
    ]
    resources = ["*"]
  }

  # IAM read-only — for planning IAM resources
  statement {
    sid    = "IAMReadOnly"
    effect = "Allow"
    actions = [
      "iam:GetRole",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListPolicyVersions",
      "iam:GetOpenIDConnectProvider",
      "iam:ListOpenIDConnectProviders",
      "iam:GetRolePolicy",
    ]
    resources = ["*"]
  }

  # DynamoDB read-only (general) — for planning DynamoDB resources
  statement {
    sid    = "DynamoDBReadOnly"
    effect = "Allow"
    actions = [
      "dynamodb:DescribeTable",
      "dynamodb:DescribeContinuousBackups",
      "dynamodb:DescribeTimeToLive",
      "dynamodb:ListTagsOfResource",
    ]
    resources = ["*"]
  }

  # KMS read-only — for planning encrypted resources
  statement {
    sid    = "KMSReadOnly"
    effect = "Allow"
    actions = [
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:GetKeyRotationStatus",
      "kms:ListAliases",
    ]
    resources = ["*"]
  }

  # SSM read-only — for resolving AMI IDs via SSM parameters
  statement {
    sid    = "SSMReadOnly"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_actions_plan" {
  name   = "github-actions-plan-policy"
  role   = aws_iam_role.github_actions_plan.id
  policy = data.aws_iam_policy_document.plan_permissions.json
}

# ---------------------------------------------------------------------------
# Apply Role — Scoped Write Access for Deployments
# ---------------------------------------------------------------------------
# This role is assumed during `terraform apply` (manual workflow_dispatch).
# It has everything the plan role has PLUS write permissions for the
# resources we actually manage (EC2, S3, etc.).
#
# Trust policy is MORE restrictive — only master branch pushes, no PRs.
# This ensures only code that has been merged can modify infrastructure.

# Trust policy: only master branch
data "aws_iam_policy_document" "apply_trust" {
  statement {
    sid     = "AllowGitHubOIDCApply"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # ONLY master branch — no pull_request, no other branches
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:ref:refs/heads/master",
      ]
    }
  }
}

resource "aws_iam_role" "github_actions_apply" {
  name               = "github-actions-apply"
  assume_role_policy = data.aws_iam_policy_document.apply_trust.json
  tags               = var.tags
}

# Permissions: everything plan has + scoped write access
data "aws_iam_policy_document" "apply_permissions" {
  # S3 state bucket — full access for state management
  statement {
    sid    = "S3StateFullAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetBucketLocation",
      "s3:ListBucket",
      "s3:ListBucketVersions",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = [
      var.state_bucket_arn,
      "${var.state_bucket_arn}/*",
    ]
  }

  # DynamoDB — full access for legacy lock management
  statement {
    sid    = "DynamoDBLockFullAccess"
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:DeleteItem",
      "dynamodb:DescribeTable",
      "dynamodb:DescribeContinuousBackups",
      "dynamodb:DescribeTimeToLive",
      "dynamodb:ListTagsOfResource",
      "dynamodb:UpdateItem",
      "dynamodb:UpdateTable",
      "dynamodb:TagResource",
      "dynamodb:UntagResource",
    ]
    resources = [var.dynamodb_table_arn]
  }

  # EC2 — full access for managing compute resources
  statement {
    sid    = "EC2FullAccess"
    effect = "Allow"
    actions = [
      "ec2:*",
    ]
    resources = ["*"]
  }

  # S3 — bucket management for state-backend module
  statement {
    sid    = "S3BucketManagement"
    effect = "Allow"
    actions = [
      "s3:CreateBucket",
      "s3:DeleteBucket",
      "s3:GetBucket*",
      "s3:GetObject*",
      "s3:ListBucket*",
      "s3:PutBucket*",
      "s3:PutObject*",
      "s3:DeleteObject*",
      "s3:GetEncryptionConfiguration",
      "s3:PutEncryptionConfiguration",
      "s3:GetAccelerateConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:PutLifecycleConfiguration",
      "s3:GetReplicationConfiguration",
      "s3:GetBucketPolicy",
      "s3:PutBucketPolicy",
      "s3:DeleteBucketPolicy",
      "s3:GetBucketVersioning",
      "s3:PutBucketVersioning",
      "s3:GetBucketPublicAccessBlock",
      "s3:PutBucketPublicAccessBlock",
      "s3:GetBucketAcl",
      "s3:PutBucketAcl",
      "s3:GetBucketLogging",
      "s3:PutBucketLogging",
      "s3:GetBucketObjectLockConfiguration",
      "s3:GetBucketTagging",
      "s3:PutBucketTagging",
    ]
    resources = ["*"]
  }

  # IAM read-only — can read IAM resources but NOT modify them
  statement {
    sid    = "IAMReadOnly"
    effect = "Allow"
    actions = [
      "iam:GetRole",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:ListPolicyVersions",
      "iam:GetOpenIDConnectProvider",
      "iam:ListOpenIDConnectProviders",
      "iam:GetRolePolicy",
    ]
    resources = ["*"]
  }

  # KMS — for managing encrypted resources
  statement {
    sid    = "KMSAccess"
    effect = "Allow"
    actions = [
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:GetKeyRotationStatus",
      "kms:ListAliases",
      "kms:CreateGrant",
      "kms:Decrypt",
      "kms:Encrypt",
      "kms:GenerateDataKey",
    ]
    resources = ["*"]
  }

  # SSM — for resolving AMI IDs
  statement {
    sid    = "SSMAccess"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
    ]
    resources = ["*"]
  }

  # =========================================================================
  # EXPLICIT DENY — Dangerous IAM Operations
  # =========================================================================
  # Even though this role has broad permissions, we explicitly deny dangerous
  # IAM operations to prevent privilege escalation. If the apply pipeline is
  # compromised, an attacker CANNOT:
  #   - Create new IAM users or access keys
  #   - Attach admin policies
  #   - Modify trust policies to grant themselves permanent access
  #   - Disable security features
  statement {
    sid    = "DenyDangerousIAMActions"
    effect = "Deny"
    actions = [
      "iam:CreateUser",
      "iam:CreateAccessKey",
      "iam:CreateLoginProfile",
      "iam:AttachUserPolicy",
      "iam:AttachGroupPolicy",
      "iam:PutUserPolicy",
      "iam:PutGroupPolicy",
      "iam:AddUserToGroup",
      "iam:UpdateAssumeRolePolicy",
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:AttachRolePolicy",
      "iam:PutRolePolicy",
      "iam:DetachRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:CreatePolicy",
      "iam:DeletePolicy",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:CreateServiceLinkedRole",
      "iam:PassRole",
      "iam:UpdateRole",
      "iam:UpdateRoleDescription",
      "organizations:*",
      "account:*",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_actions_apply" {
  name   = "github-actions-apply-policy"
  role   = aws_iam_role.github_actions_apply.id
  policy = data.aws_iam_policy_document.apply_permissions.json
}
