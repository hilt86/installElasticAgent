$AgentURL = 'https://artifacts.elastic.co/downloads/beats/elastic-agent/elastic-agent-9.4.4-windows-x86_64.zip'
# Elastic publishes a SHA512 sidecar file alongside every artifact using this naming convention
$AgentHashURL = "$AgentURL.sha512"
# Fill these in before running
$enrollmentToken = ''
$fleetUrl = ''
$logFile = Join-Path $env:TEMP 'installElasticAgent.log'

function Write-Log {
    param([string]$Message)
    $timestamped = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $Message
    Add-Content -Path $logFile -Value $timestamped
}

$elasticRunning = Get-Service | where {($_.Name -like "Elastic*") -and ($_.Status -eq "Running")}
If ($elasticRunning -eq $null)
{
    Write-Log 'Installing Elastic Agent'
    $randomString = -join ((65..90) + (97..122) | Get-Random -Count 15 | % {[char]$_})
    $tempDir = $env:TEMP + "\" + $randomString
    mkdir $tempDir
    $zipFile = $tempDir + "\" + "elastic-agent.zip"
    $hashFile = $tempDir + "\" + "elastic-agent.zip.sha512"
    Write-Log $zipFile

    Start-BitsTransfer -Source $AgentURL -Destination $zipFile
    Start-BitsTransfer -Source $AgentHashURL -Destination $hashFile

    # The sidecar file has the format "<sha512hex>  <filename>"
    $expectedHash = ((Get-Content -Path $hashFile -Raw) -split '\s+')[0].Trim()
    $actualHash = (Get-FileHash -Path $zipFile -Algorithm SHA512).Hash

    if ([string]::IsNullOrWhiteSpace($expectedHash) -or ($actualHash -ne $expectedHash))
    {
        Write-Log "HASH VERIFICATION FAILED for $zipFile"
        Write-Log "Expected: $expectedHash"
        Write-Log "Actual:   $actualHash"
        Write-Log 'Halting installation - downloaded Elastic Agent archive will NOT be extracted or executed.'
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        throw "Elastic Agent hash verification failed. See $logFile for details."
    }

    Write-Log "Hash verification succeeded ($actualHash)"

    Expand-Archive -LiteralPath $zipFile -DestinationPath $tempDir
    $exeFile = $tempDir + "\" + "elastic-agent-9.4.4-windows-x86_64" + "\" + "elastic-agent.exe"
    Start-Process -FilePath $exeFile -ArgumentList "install","-f","--url=$fleetUrl","--enrollment-token=$enrollmentToken"
}
else
{
    Write-Log 'Elastic agent is already running, skipping'
}
