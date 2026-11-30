param(
    [Parameter(Mandatory = $true)][string]$RecoveryRegion,
    [Parameter(Mandatory = $true)][string]$RecoveryContext,
    [Parameter(Mandatory = $true)][string]$PrimarySecretName,
    [Parameter(Mandatory = $true)][string]$RecoverySecretName,
    [string]$Namespace = "default",
    [string]$KubernetesSecretName = "dr-demo-db-credentials"
)

$ErrorActionPreference = "Stop"

$primaryJson = aws secretsmanager get-secret-value --region $RecoveryRegion --secret-id $PrimarySecretName --query SecretString --output text
if ($LASTEXITCODE -ne 0) { throw "Could not read the replicated primary secret in the recovery region." }
$primary = $primaryJson | ConvertFrom-Json

$recoveryJson = aws secretsmanager get-secret-value --region $RecoveryRegion --secret-id $RecoverySecretName --query SecretString --output text
if ($LASTEXITCODE -ne 0) { throw "Could not read the recovery connection secret." }
$recovery = $recoveryJson | ConvertFrom-Json

if ([string]::IsNullOrWhiteSpace($primary.password) -or
    [string]::IsNullOrWhiteSpace($recovery.host) -or
    [string]::IsNullOrWhiteSpace([string]$recovery.port) -or
    [string]::IsNullOrWhiteSpace($recovery.database) -or
    [string]::IsNullOrWhiteSpace($recovery.username) -or
    $primary.username -ne $recovery.username -or
    $primary.database -ne $recovery.database) {
    throw "Recovery connection details are missing or inconsistent with the replicated primary secret."
}

$secret = @{
    apiVersion = "v1"
    kind       = "Secret"
    metadata   = @{ name = $KubernetesSecretName; namespace = $Namespace }
    type       = "Opaque"
    stringData = @{
        host     = [string]$recovery.host
        port     = [string]$recovery.port
        database = [string]$recovery.database
        username = [string]$recovery.username
        password = [string]$primary.password
    }
}

$secret | ConvertTo-Json -Depth 4 -Compress | kubectl --context $RecoveryContext create -f -
if ($LASTEXITCODE -ne 0) { throw "Could not create the recovery Kubernetes Secret." }
