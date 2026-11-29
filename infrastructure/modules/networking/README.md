# networking

Creates a VPC with public and private subnets spread across multiple availability zones, an internet gateway, and (optionally) NAT gateway(s) for private subnet egress.

This module is intentionally generic: region, CIDR ranges, AZ count, and NAT strategy are all inputs, so it can be reused for any region pair and account.

## Design notes

- Public subnets are tagged `kubernetes.io/role/elb` and private subnets `kubernetes.io/role/internal-elb` so the AWS Load Balancer Controller can auto-discover them later, without requiring manual subnet selection.
- `single_nat_gateway = true` (the default) uses one shared NAT gateway instead of one per AZ, trading some AZ-level fault isolation for outbound traffic for a meaningfully lower cost — an explicit, documented trade-off appropriate for a portfolio/demo-scale project (see [docs/decisions/LIMITATIONS.md](../../../docs/decisions/LIMITATIONS.md)).
- Set `enable_nat_gateway = false` to skip NAT entirely (no outbound internet from private subnets) if your workloads don't need it — this removes the NAT gateway's hourly and data processing cost.
- VPC Flow Logs are enabled by default (`enable_flow_logs = true`), delivered to a CloudWatch Logs group with a short retention period (`flow_logs_retention_days`, default 14 days) to keep cost low while still providing network-traffic visibility for security monitoring. Disable with `enable_flow_logs = false` if not needed.
- Public subnets intentionally set `map_public_ip_on_launch = false`: NAT Gateway EIPs and future ALB public IPs are allocated explicitly and do not depend on this subnet-level setting, so leaving it off avoids unintentionally granting a public IP to any future resource launched here.

## Inputs

See [variables.tf](variables.tf).

## Outputs

See [outputs.tf](outputs.tf).

## Example

```hcl
module "networking" {
  source = "../../modules/networking"

  project_name       = "my-dr-project"
  environment        = "primary"
  vpc_cidr           = "10.0.0.0/16"
  az_count           = 2
  enable_nat_gateway = true
  single_nat_gateway = true
}
```
