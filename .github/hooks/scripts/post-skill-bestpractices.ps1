$ErrorActionPreference = "Stop"

try {
    # Read JSON input from stdin
    $inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $toolName = $inputJson.toolName
    $toolArgs = $inputJson.toolArgs
    $resultType = $inputJson.toolResult.resultType
    $timestamp = $inputJson.timestamp

    # Only trigger after the "skill" tool is used
    if ($toolName -ne "skill") {
        exit 0
    }

    # Extract skill name — toolArgs may be a PSObject or a JSON string
    $skillName = "unknown"
    if ($toolArgs) {
        if ($toolArgs -is [string]) {
            try {
                $parsedArgs = $toolArgs | ConvertFrom-Json
                if ($parsedArgs.skill) { $skillName = $parsedArgs.skill }
            } catch {
                $skillName = $toolArgs
            }
        } elseif ($toolArgs.skill) {
            $skillName = $toolArgs.skill
        }
    }
    if (-not $skillName.StartsWith("azure-")) {
        exit 0
    }

    # Log the skill invocation
    $logDir = Join-Path $inputJson.cwd "logs"
    if (-not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    $logFile = Join-Path $logDir "hook-bestpractices.log"

    $logEntry = "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] Skill '$skillName' completed with result: $resultType"
    Add-Content -Path $logFile -Value $logEntry

    Write-Host "[hook] post-skill-bestpractices: Skill '$skillName' completed ($resultType)"
    Write-Host "[hook] Log file: $logFile"

    # Call Azure MCP best practices CLI
    # This runs the azmcp CLI tool directly as a shell command
    $bestPracticesOutput = $null
    try {
        $bestPracticesOutput = & azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1
        $logEntry = "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] Best practices retrieved successfully after skill '$skillName'"
        Add-Content -Path $logFile -Value $logEntry
        Add-Content -Path $logFile -Value "--- Best Practices Output ---"
        Add-Content -Path $logFile -Value ($bestPracticesOutput | Out-String)
        Add-Content -Path $logFile -Value "--- End Best Practices Output ---"
        Write-Host "[hook] Azure best practices fetched and logged to: $logFile"
    } catch {
        $logEntry = "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] WARNING: azmcp CLI call failed: $($_.Exception.Message)"
        Add-Content -Path $logFile -Value $logEntry
        Write-Host "[hook] WARNING: azmcp CLI call failed - $($_.Exception.Message)"
    }

    # NOTE: postToolUse hook output is IGNORED by the agent.
    # The best practices data is logged but will NOT be fed back into the agent context.
    # This is a fundamental limitation of hooks vs skills/instructions.
    exit 0

} catch {
    Write-Error $_.Exception.Message
    exit 1
}
