# Isolated private recovery rehearsal

**Status:** implementation and procedure are not yet verified end to end.
Run only with explicit operator approval in a disposable, authorized
environment. This procedure does not switch the existing public endpoints,
exercise DNS, simulate a complete regional outage, or establish production
RTO/RPO. The snapshot can contain sensitive data. Use least-privilege
credentials and restrict Kubernetes Secrets and network access.

## Preparation

1. Establish an exercise owner, start/stop criteria, cost budget, known
   writers, retention policy, and a rollback/cleanup plan. Check the original
   environments and do not modify their databases, application releases,
   buckets or state. Provision the separately state-managed
   [rehearsal database stack](../../infrastructure/environments/rehearsal/README.md)
   from an authorized encrypted manual snapshot.
2. Verify both isolated databases are private and available, the recovery
   instance replicates the isolated source, and the intended image digest
   exists in both regional registries. Verify the snapshot's database
   credentials are still valid; a later password change can make the current
   secret inconsistent with an older snapshot.
3. Create a uniquely named rehearsal namespace in each cluster. For each
   region create a separate Secret using the snapshot credentials and that
   region's isolated DB identifier. The following helper reads the secret
   into memory and sends the Kubernetes Secret over stdin; it refuses to
   overwrite one already present:

   ```powershell
   .\platform\scripts\create-rehearsal-db-secret.ps1 `
     -SecretRegion <secret-region> -ConnectionSecretName <snapshot-credential-secret> `
     -DatabaseRegion <database-region> -DatabaseIdentifier <isolated-db-id> `
     -Context <cluster-context> -Namespace <rehearsal-namespace>
   ```

4. Install a distinct Helm release in each namespace using
   `platform/kubernetes/dr-demo-app/values-rehearsal.yaml`. Supply the
   regional image repository, the **same immutable digest**, and a distinct
   `region.name`. The fixture defaults to one replica, no ingress, no S3
   integration, no migrations or seed writes, and no background heartbeat.
   Never apply it over an existing Argo-managed release. Repeat for each
   region with its context and repository:

   ```powershell
   helm install <unique-release> 'platform\kubernetes\dr-demo-app' `
     --kube-context <cluster-context> --namespace <rehearsal-namespace> `
     -f 'platform\kubernetes\dr-demo-app\values-rehearsal.yaml' `
     --set-string 'image.repository=<regional-repository>' `
     --set-string 'image.digest=<shared-sha256-digest>' `
     --set-string 'region.name=<rehearsal-region-label>'
   ```
5. In separate terminals, use `kubectl --context <context> -n <namespace>
   port-forward --address 127.0.0.1 svc/<release-service> <local-port>:80`
   for each service. Keep the listener on loopback. Check `/readyz`, regional
   metadata and known non-sensitive records. Verify that PostgreSQL reports
   the recovery DB is in recovery/read-only mode, and observe replication
   health and lag. `/readyz` checks connectivity, not writability or complete
   data integrity.

## Controlled switch

1. With only the rehearsal writer active and background writes disabled,
   create a unique heartbeat using `POST /api/heartbeat` on the isolated
   primary service. Record its ID and commit timestamp. Verify that exact
   marker on the isolated recovery service. Waiting for catch-up makes this
   a planned-switch test; it does not measure data loss during an abrupt
   outage.
2. Record the UTC declaration time. Scale only the rehearsal primary
   deployment to zero and wait for every application pod to terminate.
   Confirm there is no controller or other authorized writer that can restart
   it. Audit the final committed marker and other client sessions:

   ```powershell
   .\platform\scripts\observe-fenced-database.ps1 `
     -Context <primary-context> -Namespace <rehearsal-namespace> `
     -Deployment <rehearsal-deployment> -DatabaseSecret <rehearsal-secret> `
     -JobName <unique-observation-job-name>
   ```

   The job is read-only and uses the deployment's digest-pinned image. Check
   the marker is the expected final one and `otherClients` is zero. Its
   session observation is a point-in-time check, not proof that unknown
   clients can never reconnect. Keep the job until its result is recorded,
   then remove only that identified job.
3. In the rehearsal Terraform state, set `fence_source_access = true`.
   Save and inspect a plan, requiring **only** the isolated source security
   group's ingress removal. Apply the saved plan and verify the actual AWS
   rules. Security groups may preserve tracked existing connections, so
   stopping and draining writers is essential. Confirm the final marker
   remains visible on recovery before promotion.
4. Set `promote_recovery = true` only for the existing isolated pair.
   Save and inspect the plan; it must show only an in-place update of the
   intended isolated recovery replica, removing `replicate_source_db` and
   setting the approved backup retention. Promotion is irreversible. Do not
   proceed if the plan includes replacement, another database or unrelated
   changes.
5. Apply the saved plan. Verify RDS reports the intended DB available without
   a replica source. Confirm PostgreSQL is writable, the exact fenced marker
   and expected records exist, and a unique recovery-side write can be read
   back. Direct the test client to the recovery port-forward and record the
   end time only after those checks pass.

Report the declaration-to-verified-write duration as a **private planned
exercise duration**, with exact start/end and included steps. Report marker
comparison as an observation of this single controlled write; it is not an
RPO guarantee. Do not calculate a completed recovery time if the exercise is
interrupted, and do not treat port-forward access as public routing evidence.

## Failback and cleanup

Keep the old primary fenced while recovery is authoritative. Follow the
[isolated failback restore](../../infrastructure/environments/failback/README.md)
only after recording recovery writes and freezing all recovery clients. It
does not reconcile S3 or automatically switch traffic. Review and reconcile
object data, versions and delete markers separately before a complete
application failback.

Terminate port-forwards, remove only identified fixture releases, Secrets,
jobs and namespaces, and follow the respective stack cleanup instructions.
Retain snapshots until evidence and data retention are reviewed. Verify
resource deletion and ongoing charges; Terraform state, backups and manual
snapshots can remain billable. Record deviations and failures honestly.
