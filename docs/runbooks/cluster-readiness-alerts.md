# Kubernetes readiness alerts

The regional `NodesReady` alarm indicates at least one node is not Ready or
the verifier stopped publishing. `DeploymentReady` indicates the configured
application deployment has not observed its current generation, has fewer
ready, available, or updated replicas than desired, or still has old replicas
during a rollout. Missing metrics breach
both alarms. A scheduling, image pull, Kubernetes API, IAM, or CloudWatch
failure can therefore alert even when the workload is healthy.

1. Select the affected cluster and region. Check `kubectl get nodes` and
   `kubectl -n <namespace> get deployment <deployment>`.
2. Inspect conditions, pods, events, and rollout status with `kubectl describe`
   and `kubectl rollout status`. Restore failed dependencies or capacity.
3. Check the readiness CronJob and its latest Jobs and logs. Verify the
   service account's Kubernetes permissions, IRSA role, regional connectivity,
   and CloudWatch metric dimensions.
4. Confirm fresh values of 1 and alarm recovery. A healthy metric does not
   prove database writes, data replication, or failover readiness.

Do not promote a database or switch traffic based on this alarm alone. Follow
the disaster declaration and recovery runbooks when those are established.
