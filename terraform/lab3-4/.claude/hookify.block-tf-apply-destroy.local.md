---
name: block-tf-apply-destroy
enabled: true
event: bash
action: block
pattern: terraform\s+(apply|destroy)
---

`terraform apply`/`destroy` modifies real AWS resources. Require explicit user confirmation and display the plan beforehand.
