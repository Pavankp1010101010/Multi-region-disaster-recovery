# budget-alert

Creates an AWS Budgets cost budget with email notifications at 50%, 80%, and 100% of actual (not forecasted) spend.

**This is a notification only, not a hard spending cap.** AWS does not stop resource creation or billing when a budget is exceeded — treat alert emails as a prompt to review and act, not an automatic safety net.

## Usage

Apply once per account, from a shared/global root module (not duplicated per region, since cost applies account-wide):

```hcl
module "budget_alert" {
  source = "../../modules/budget-alert"

  project_name         = "my-dr-project"
  monthly_limit_usd    = "100"
  notification_emails  = ["you@example.com"]
}
```
