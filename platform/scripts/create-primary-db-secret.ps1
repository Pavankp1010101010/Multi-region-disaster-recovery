param(
    [Parameter(Mandatory = $true)][string]$Region,
    [Parameter(Mandatory = $true)][string]$Context,
    [Parameter(Mandatory = $true)][string]$ConnectionSecretName,
    [string]$Namespace = "default",
    [string]$KubernetesSecretName = "dr-demo-db-credentials"
)

$ErrorActionPreference = "Stop"

$connectionJson = aws secretsmanager get-secret-value --region $Region --secret-id $ConnectionSecretName --query SecretString --output text
if ($LASTEXITCODE -ne 0) { throw "Could not read the primary database connection secret." }
$connection = $connectionJson | ConvertFrom-Json

if ([string]::IsNullOrWhiteSpace($connection.host) -or
    [string]::IsNullOrWhiteSpace([string]$connection.port) -or
    [string]::IsNullOrWhiteSpace($connection.database) -or
    [string]::IsNullOrWhiteSpace($connection.username) -or
    [string]::IsNullOrWhiteSpace($connection.password)) {
    throw "Primary database connection details are incomplete."
}

$secret = @{
    apiVersion = "v1"
    kind       = "Secret"
    metadata   = @{ name = $KubernetesSecretName; namespace = $Namespace }
    type       = "Opaque"
    stringData = @{
        host     = [string]$connection.host
        port     = [string]$connection.port
        database = [string]$connection.database
        username = [string]$connection.username
        password = [string]$connection.password
    }
}

$secret | ConvertTo-Json -Depth 4 -Compress | kubectl --context $Context create -f -
if ($LASTEXITCODE -ne 0) { throw "Could not create the primary Kubernetes Secret." }
