# Contributing to Terraform for AWS

First off, thanks for taking the time to contribute! Every bit helps, whether it's fixing a typo, suggesting a better approach, or adding new infrastructure examples.

## How Can I Contribute?

### Reporting Issues

- Use the [Bug Report](.github/ISSUE_TEMPLATE/bug-report.yml) template for bugs
- Use the [Feature Request](.github/ISSUE_TEMPLATE/feature-request.yml) template for ideas
- Check existing issues first to avoid duplicates

### Suggesting Improvements

Open a **Discussion** (Q&A or Ideas category) if you're not sure whether something is a bug or a feature.

### Submitting Changes

1. **Fork** the repository
2. **Create a branch** from `master` (`git checkout -b feature/my-improvement`)
3. **Make your changes** — keep commits focused and descriptive
4. **Test locally** — run `terraform validate` and `terraform fmt -check`
5. **Open a Pull Request** — describe what you changed and why

### What Makes a Good PR?

- One logical change per PR
- Terraform code passes `terraform fmt` and `terraform validate`
- No hardcoded credentials or personal data
- Updated comments/docs if behavior changes

## Code Style

- **Terraform:** Follow [HashiCorp's style conventions](https://developer.hashicorp.com/terraform/language/style)
- **YAML/Workflows:** 2-space indentation
- **Comments:** Explain *why*, not just *what*

## Questions?

Open a Discussion — no question is too basic.
