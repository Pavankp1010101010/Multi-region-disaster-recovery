# External readiness alerts

The Route 53 health checks request `/readyz` on each configured service
endpoint. This verifies that a responding application instance can reach its
database, but it does not check every pod, write capability, replication,
object storage, image availability, or recovery capacity.

1. Identify the affected endpoint and inspect the health-check status and
   CloudWatch history in `us-east-1`. Missing health-check data also triggers
   the alarm.
2. From an independent location, check the endpoint's `/healthz` and
   `/readyz`. Investigate load balancer target health, Kubernetes deployment
   and pod readiness, and database availability and credentials.
3. If an ingress was replaced, update the configured endpoint hostname. Check
   that the health checkers are allowed to reach the endpoint.
4. Restore the dependency if safe and verify the check returns to healthy.
   Escalate persistent failures; do not promote the replica or switch traffic
   solely because of this alert.

Route 53 health-check metrics, alarms and these notifications are centralized
in `us-east-1`. An outage of that region can prevent monitoring or alerts even
when the recovery service is available. Use independent checks during a
regional incident.
