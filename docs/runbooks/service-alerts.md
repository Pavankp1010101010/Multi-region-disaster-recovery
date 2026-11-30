# Regional service alerts

Investigate the region and the alarm state before making a recovery decision.
These checks do not prove that the database, object replication, deployment
capacity or recovery workflow is ready.

1. For missing or zero healthy targets, inspect the load balancer target group
   and its health-check results, then the Kubernetes deployment, endpoints,
   pod readiness, nodes and recent events. The Kubernetes readiness probe
   checks the database, but the load balancer's health check is a separate
   liveness check. Check `/readyz` directly as well.
   The alarm uses the maximum target count and does not alert merely because
   one availability zone has fewer healthy targets.
2. For server errors, compare ALB-generated 5xx and target-generated 5xx with
   request counts and target 2xx/4xx responses. Check application logs, dependency health and recent
   deployment changes. The alarm counts 5xx responses; it does not measure
   all user-visible failures or 4xx responses.
3. For latency, inspect response-time p95 alongside request volume and backend
   health. With no requests, latency and error metrics can be absent, so their
   alarms do not establish service health.
4. For a node capacity alarm, compare the managed node group's Auto Scaling
   desired and in-service instance counts, health issues and recent scaling
   events. Confirm Auto Scaling group metrics are enabled; absent metrics also
   trigger this alarm. Auto Scaling in-service status does not establish that
   Kubernetes nodes are Ready or that application pods are ready.
5. Restore the service where safe, confirm alarm and application health, and
   escalate persistent failures. Do not automatically switch traffic or
   promote the database based solely on these alarms.

If the ingress or target group is recreated, update the configured names and
reapply monitoring. Missing target-health data is treated as an alarm to avoid
silently monitoring a deleted target group.
