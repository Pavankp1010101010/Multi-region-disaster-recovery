param(
    [Parameter(Mandatory = $true)][string]$Context,
    [Parameter(Mandatory = $true)][string]$Namespace,
    [Parameter(Mandatory = $true)][string]$Deployment,
    [Parameter(Mandatory = $true)][string]$DatabaseSecret,
    [Parameter(Mandatory = $true)][string]$JobName
)

$ErrorActionPreference = "Stop"
$image = kubectl --context $Context -n $Namespace get deployment $Deployment -o jsonpath='{.spec.template.spec.containers[0].image}'
if ($LASTEXITCODE -ne 0) { throw "Could not read the rehearsal application image." }
if ($image -notmatch '@sha256:[a-f0-9]{64}$') { throw "The rehearsal image must be pinned by digest." }

$program = @'
const db = require('./src/db/pool');
(async () => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN READ ONLY');
    const marker = await client.query('SELECT id::text AS id, created_at FROM dr_heartbeats ORDER BY dr_heartbeats.id DESC LIMIT 1');
    const sessions = await client.query("SELECT count(*)::int AS other_clients FROM pg_stat_activity WHERE datname = current_database() AND backend_type = 'client backend' AND pid <> pg_backend_pid()");
    const observed = await client.query('SELECT clock_timestamp() AS observed_at');
    await client.query('COMMIT');
    console.log(JSON.stringify({latest: marker.rows[0] || null, otherClients: sessions.rows[0].other_clients, observedAt: observed.rows[0].observed_at}));
  } finally {
    client.release();
    await db.close();
  }
})().catch(err => { console.error(err.message); process.exitCode = 1; });
'@

$environment = @(
    @{ name = "PGHOST"; key = "host" },
    @{ name = "PGPORT"; key = "port" },
    @{ name = "PGDATABASE"; key = "database" },
    @{ name = "PGUSER"; key = "username" },
    @{ name = "PGPASSWORD"; key = "password" }
) | ForEach-Object {
    @{ name = $_.name; valueFrom = @{ secretKeyRef = @{ name = $DatabaseSecret; key = $_.key } } }
}
$environment = @($environment) + @(@{ name = "DB_SSL"; value = "true" })
$job = @{
    apiVersion = "batch/v1"
    kind       = "Job"
    metadata   = @{ name = $JobName; namespace = $Namespace }
    spec       = @{
        backoffLimit          = 0
        activeDeadlineSeconds = 120
        template              = @{
            spec = @{
                restartPolicy                = "Never"
                automountServiceAccountToken = $false
                securityContext              = @{ runAsNonRoot = $true; runAsUser = 10001; seccompProfile = @{ type = "RuntimeDefault" } }
                containers                   = @(@{
                    name            = "observer"
                    image           = $image
                    command         = @("node", "-e", $program)
                    env             = $environment
                    securityContext = @{ allowPrivilegeEscalation = $false; readOnlyRootFilesystem = $true; capabilities = @{ drop = @("ALL") } }
                    resources       = @{ requests = @{ cpu = "50m"; memory = "64Mi" }; limits = @{ cpu = "250m"; memory = "256Mi" } }
                })
            }
        }
    }
}

$job | ConvertTo-Json -Depth 20 -Compress | kubectl --context $Context create -f -
if ($LASTEXITCODE -ne 0) { throw "Could not create the observation job." }
kubectl --context $Context -n $Namespace wait --for=condition=complete "job/$JobName" --timeout=150s
if ($LASTEXITCODE -ne 0) {
    kubectl --context $Context -n $Namespace logs "job/$JobName"
    throw "The observation job did not complete successfully."
}
kubectl --context $Context -n $Namespace logs "job/$JobName"
if ($LASTEXITCODE -ne 0) { throw "Could not read the observation result." }
