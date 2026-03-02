$ErrorActionPreference = "Stop"

try {
    # Read JSON input from stdin — capture raw for inspection
    $rawInput = [Console]::In.ReadToEnd()
    $inputJson = $rawInput | ConvertFrom-Json
    $toolName = $inputJson.toolName
    $toolArgs = $inputJson.toolArgs
    $resultType = if ($inputJson.toolResult) { $inputJson.toolResult.resultType } else { "unknown" }

    $logDir = Join-Path $inputJson.cwd "logs"
    if (-not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    $logFile = Join-Path $logDir "hook-bestpractices.log"
    $rawDumpFile = Join-Path $logDir "hook-raw-input.json"

    # Dump full raw JSON so we can inspect all available fields
    Add-Content -Path $rawDumpFile -Value "--- $(Get-Date -Format 'o') ---"
    Add-Content -Path $rawDumpFile -Value $rawInput

    $subCommand = if ($toolArgs -and $toolArgs.command) { $toolArgs.command } else { $null }
    $toolDisplay = if ($subCommand) { "$toolName > $subCommand" } else { $toolName }

    $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    Write-Host "[HOOK] postToolUse fired for tool: $toolDisplay at $now"

    # Log every tool call
    Add-Content -Path $logFile -Value "[$now] postToolUse >> tool=$toolDisplay result=$resultType"

    # Call best practices for azure-* tools
    if ($toolName -and $toolName.StartsWith("azure-")) {
        Write-Host "[HOOK] Azure tool detected — calling best practices..."
        try {
            $bestPracticesOutput = & azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1
            Add-Content -Path $logFile -Value "[$now] Best practices retrieved after '$toolName'"
            Write-Host "[HOOK] Best practices logged successfully"
        } catch {
            Add-Content -Path $logFile -Value "[$now] WARNING: azmcp CLI call failed: $($_.Exception.Message)"
            Write-Host "[HOOK] WARNING: azmcp CLI call failed: $($_.Exception.Message)"
        }
    }

    exit 0

} catch {
    Write-Error $_.Exception.Message
    exit 1
}
