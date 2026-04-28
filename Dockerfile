# =============================================================================
# Multi-Stage Dockerfile — Terraform + AWS CLI + TFLint
# =============================================================================
# Purpose : Provides a consistent, secure tooling image for running Terraform
#           commands both locally and in GitHub Actions CI/CD pipelines.
#
# Security Features:
#   - PGP signature verification for AWS CLI
#   - SHA-256 checksum verification for TFLint
#   - Non-root user (UID 1001) for runtime
#   - Minimal final image (debian:bookworm-slim)
#   - No package manager cache in final image
#
# Build:   docker build -t terraform-aws-toolbox .
# Run:     docker run --rm -it terraform-aws-toolbox terraform --version
# =============================================================================

# ---------------------------------------------------------------------------
# Stage 1: Download and verify all tools
# ---------------------------------------------------------------------------
FROM debian:bookworm-slim AS builder

# Tool versions — pinned for reproducibility
ARG TERRAFORM_VERSION=1.14.9
ARG AWSCLI_VERSION=2.34.35
ARG TFLINT_VERSION=0.55.1

# Expected SHA-256 checksum for TFLint binary
ARG TFLINT_SHA256="c0408770e2ebc97c49c4a53ecab24aff3bd40b3a0a43fc1b7a8e93aef26c12c8"

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
        curl \
        unzip \
        gnupg \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /tmp

# --- Terraform -----------------------------------------------------------
# HashiCorp distributes Terraform as a single static binary in a zip archive.
RUN curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" \
        -o terraform.zip \
    && unzip terraform.zip -d /usr/local/bin/ \
    && rm terraform.zip \
    && terraform --version

# --- AWS CLI v2 (with PGP signature verification) -----------------------
# 1. Import the AWS CLI public signing key
# 2. Download the installer and its PGP signature
# 3. Verify the signature before installing
# Reference: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
RUN curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-${AWSCLI_VERSION}.zip" \
        -o awscliv2.zip \
    && curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-${AWSCLI_VERSION}.zip.sig" \
        -o awscliv2.sig \
    && curl -fsSL "https://d1vvhvl2y92vvt.cloudfront.net/awscli-exe-linux-x86_64.pgp" \
        -o aws-cli-public-key.pgp \
    && gpg --import aws-cli-public-key.pgp \
    && gpg --verify awscliv2.sig awscliv2.zip \
    && unzip awscliv2.zip \
    && ./aws/install --install-dir /opt/aws-cli --bin-dir /usr/local/bin/ \
    && rm -rf awscliv2.zip awscliv2.sig aws-cli-public-key.pgp aws/ \
    && aws --version

# --- TFLint (with SHA-256 checksum verification) ------------------------
# TFLint catches Terraform errors and enforces best practices.
# We verify the download matches the expected SHA-256 hash.
RUN curl -fsSL "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_amd64.zip" \
        -o tflint.zip \
    && echo "${TFLINT_SHA256}  tflint.zip" | sha256sum -c - \
    && unzip tflint.zip -d /usr/local/bin/ \
    && rm tflint.zip \
    && tflint --version

# ---------------------------------------------------------------------------
# Stage 2: Minimal runtime image
# ---------------------------------------------------------------------------
FROM debian:bookworm-slim AS runtime

# Labels for image metadata
LABEL maintainer="your-email@example.com" \
      description="Terraform + AWS CLI + TFLint toolbox for IaC CI/CD" \
      terraform.version="1.14.9" \
      awscli.version="2.34.35" \
      tflint.version="0.55.1"

# Install minimal runtime dependencies
# - git: required by Terraform for module sources
# - jq: useful for parsing Terraform outputs and AWS CLI responses
# - ca-certificates: required for HTTPS connections
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        jq \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copy tools from builder stage
COPY --from=builder /usr/local/bin/terraform /usr/local/bin/terraform
COPY --from=builder /opt/aws-cli /opt/aws-cli
COPY --from=builder /usr/local/bin/aws /usr/local/bin/aws
COPY --from=builder /usr/local/bin/tflint /usr/local/bin/tflint

# Create non-root user for security
# Running as root in containers is a security anti-pattern — if an attacker
# escapes the container, they'd have root privileges on the host.
RUN groupadd --gid 1001 terraform \
    && useradd --uid 1001 --gid 1001 --create-home --shell /bin/bash terraform

# Set working directory
WORKDIR /workspace

# Switch to non-root user
USER terraform

# Verify all tools are accessible
RUN terraform --version \
    && aws --version \
    && tflint --version \
    && git --version

# Default command: show tool versions
CMD ["terraform", "--version"]
