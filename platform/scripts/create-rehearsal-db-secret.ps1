param(
    [Parameter(Mandatory = $true)][string]$SecretRegion,
    [Parameter(Mandatory = $true)][string]$ConnectionSecretName,
    [Parameter(Mandatory = $true)][string]$DatabaseRegion,
    [Parameter(Mandatory = $true)][string]$DatabaseIdentifier,
    [Parameter(Mandatory = $true)][string]$Context,
    [Parameter(Mandatory = $true)][string]$Namespace,
    [string]$KubernetesSecretName = "dr-rehearsal-db-credentials"
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($Namespace) -or $Namespace -in @("default", "kube-system", "argocd")) {
    throw "Use a separate rehearsal namespace."
}

$dbJson = aws rds describe-db-instances --region $DatabaseRegion --db-instance-identifier $DatabaseIdentifier --output json
if ($LASTEXITCODE -ne 0) { throw "Could not read the rehearsal database." }
$db = ($dbJson | ConvertFrom-Json).DBInstances[0]
if ($db.DBInstanceStatus -ne "available" -or $db.PubliclyAccessible -or
    [string]::IsNullOrWhiteSpace($db.Endpoint.Address)) {
    throw "The rehearsal database must be available, private, and have an endpoint."
}

$connectionJson = aws secretsmanager get-secret-value --region $SecretRegion --secret-id $ConnectionSecretName --query SecretString --output text
if ($LASTEXITCODE -ne 0) { throw "Could not read the snapshot's database connection secret." }
$connection = $connectionJson | ConvertFrom-Json
if ([string]::IsNullOrWhiteSpace($connection.database) -or
    [string]::IsNullOrWhiteSpace($connection.username) -or
    [string]::IsNullOrWhiteSpace($connection.password) -or
    -not $db.Endpoint.Port) {
    throw "Database endpoint or snapshot credential details are incomplete."
}

$secret = @{
    apiVersion = "v1"
    kind       = "Secret"
    metadata   = @{ name = $KubernetesSecretName; namespace = $Namespace }
    type       = "Opaque"
    stringData = @{
        host     = [string]$db.Endpoint.Address
        port     = [string]$db.Endpoint.Port
        database = [string]$connection.database
        username = [string]$connection.username
        password = [string]$connection.password
    }
}

$secret | ConvertTo-Json -Depth 4 -Compress | kubectl --context $Context create -f -
if ($LASTEXITCODE -ne 0) { throw "Could not create the rehearsal Kubernetes Secret." }
