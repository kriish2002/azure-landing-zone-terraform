# Backend bootstrap safety

The Bash bootstrap creates billable Azure storage resources when run normally. Review the subscription and cost before executing it. For an offline preview that does not invoke Azure CLI, run from the repository root:

```bash
bash scripts/init-backend.sh dev eastus "" --dry-run
```

Accepted environments: dev, staging, prod. The generated storage account name uses a randomized eight-character hexadecimal suffix. A dry-run name is illustrative and may differ on a future execution.

The normal path passes the resolved subscription explicitly to every Azure CLI operation instead of switching the user's active CLI subscription. The script does not check name availability during dry-run.

Syntax check: `bash -n scripts/init-backend.sh`.
