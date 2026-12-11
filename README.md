# LLM Gateway on AWS Bedrock

A self-service LLM platform: one OpenAI-compatible API in front of AWS Bedrock models, with per-team API keys, budgets, rate limits, model fallback, and Bedrock Guardrails for PII protection. Infrastructure is managed with Terraform.

## Why

When many teams start using LLMs, each one ends up holding cloud credentials, picking models on its own, and nobody knows who is spending what. A gateway puts one controlled entry point in front of the models:

| Problem | How the gateway solves it |
|---|---|
| Every team needs AWS credentials | Only the gateway holds them; teams get scoped API keys |
| No cost visibility | Spend tracked per key and per team, in USD |
| One team can burn the budget | Monthly budget and requests/min limit per team |
| Model outage or throttling | Automatic fallback to a second model |
| Sensitive data sent to models | Bedrock Guardrail masks emails, blocks SSNs and card numbers |
| Apps locked to one vendor | OpenAI-compatible API; swap the model behind an alias without app changes |

## Architecture

```
  App / developer  (OpenAI SDK, team API key)
          |
          v
  +-------------------------+       +-----------+
  |  LiteLLM proxy :4000    |<----->| Postgres  |  keys, teams, spend
  |  auth, budgets, limits, |       +-----------+
  |  routing, fallback      |
  +-------------------------+
          |  IAM user: bedrock:InvokeModel only
          v
  +-------------------------+
  |  AWS Bedrock            |  Claude Haiku 5.5, Nova Lite, Llama 3.1 8B
  |  + Guardrail (PII)      |
  +-------------------------+
  AWS Budgets alert at 80% of monthly limit
```

## Tech
LiteLLM, AWS Bedrock, Bedrock Guardrails, Terraform, IAM least privilege, AWS Budgets, Docker Compose, PostgreSQL, Python (OpenAI SDK).

## Setup

### 1. Enable Bedrock models
AWS Console -> Bedrock -> Model catalog (region us-east-1). Open Claude Haiku 5.5, Nova Lite and Llama 3.1 8B and run a test in the playground. Anthropic models ask for a one-time use-case form.

### 2. Terraform
```bash
cd terraform
terraform init
terraform apply -var="alert_email=you@example.com"
```
Creates: IAM user with Bedrock-invoke-only policy, a monthly budget alert, and a Bedrock Guardrail.

Create the access key yourself (keeps the secret out of terraform state):
```bash
aws iam create-access-key --user-name llm-gateway-svc
```

### 3. Configure and start
```bash
cp .env.example .env      # fill in keys
docker compose up -d
docker compose logs -f litellm
```
Admin UI: http://localhost:4000/ui (login with the master key).

### 4. Create teams and keys
```bash
./scripts/setup_teams.sh
```
| Team | Models | Budget | Rate limit |
|---|---|---|---|
| platform-team | claude-haiku, nova-lite, llama-8b | $5 / 30 days | 30 req/min |
| data-team | nova-lite | $1 / 30 days | 10 req/min |

### 5. Test
```bash
pip install openai
python scripts/test_call.py <platform-key> claude-haiku "Explain SLO vs SLA in two lines"
python scripts/test_call.py <data-key> claude-haiku "hi"     # denied: model not allowed for team
./scripts/load_test.sh <data-key> nova-lite 15               # 429 after 10 req/min
./scripts/spend_report.sh <platform-team-id> <data-team-id>
```

### 6. Guardrails (phase 2)
Put `terraform output guardrail_id` / `guardrail_version` in `.env`, uncomment the `guardrails` block in `config.yaml`, then `docker compose restart litellm`.
```bash
python scripts/test_call.py <key> nova-lite "My SSN is 123-45-6789, summarize my profile"   # blocked
```

## Cleanup

## Latency and cost tuning

| Test | Latency | Output tokens |
|---|---|---|
| gemini-flash, default thinking | 46.9s | 512 |
| gemini-flash, `reasoning_effort: low` (set in gateway config) | 8.6s – 11.0s | 55 – 64 |
| Direct call to Gemini API (no gateway) | 16.3s | - |
| gemini-flash-lite | 0.9s | 25 |

What I found:
- The thinking model was spending most of its tokens on hidden reasoning. Setting `reasoning_effort: low` in the gateway cut output tokens about 8x with no change to the answer quality, and no client code changes.
- I timed the provider directly to separate gateway overhead from provider latency. Gateway overhead was negligible; the 45s outliers came from free-tier variance on the provider side.
- Decision: route simple tasks to `gemini-flash-lite` (sub-second), keep `gemini-flash` for harder prompts.

## Screenshots

**Teams with budgets and model access**
![Teams](docs/screenshots/teams.png)

**Virtual keys per team**
![Virtual keys](docs/screenshots/Key.png)

```bash
docker compose down -v
cd terraform && terraform destroy -var="alert_email=you@example.com"
```
Delete the IAM access key first if terraform reports the user still has keys.

## What I'd add for production
- Run LiteLLM on EKS/ECS behind an ALB, 2+ replicas, RDS Postgres, Redis for shared rate limits
- IAM role (IRSA / task role) instead of an access key
- Secrets in AWS Secrets Manager
- Logs and traces to an observability tool (Langfuse / OpenTelemetry), alerts on error rate and p95 latency
- Deployment through GitHub Actions + ArgoCD
