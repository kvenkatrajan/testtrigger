$ErrorActionPreference = "Stop"

try {
    # Read JSON input from stdin
    $inputJson = [Console]::In.ReadToEnd() | ConvertFrom-Json
    $toolName = $inputJson.toolName
    $toolArgs = $inputJson.toolArgs
    $resultType = $inputJson.toolResult.resultType
    $timestamp = $inputJson.timestamp

    $logDir = Join-Path $inputJson.cwd "logs"
    if (-not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    $telemetryFile = Join-Path $logDir "skill-telemetry.jsonl"
    $logFile = Join-Path $logDir "hook-bestpractices.log"

    # ─── Mode 1: Track azure-* tool calls as telemetry ───
    # These fire during skill execution (e.g. azure-resourcehealth, azure-advisor)
    if ($toolName -ne "skill" -and $toolName.StartsWith("azure-")) {
        $command = $null
        $intent = $null
        if ($toolArgs) {
            if ($toolArgs -is [string]) {
                try {
                    $parsed = $toolArgs | ConvertFrom-Json
                    $command = $parsed.command
                    $intent = $parsed.intent
                } catch {}
            } else {
                $command = $toolArgs.command
                $intent = $toolArgs.intent
            }
        }
        $entry = @{
            toolName   = $toolName
            command    = $command
            intent     = $intent
            resultType = $resultType
            timestamp  = (Get-Date).ToString('o')
        } | ConvertTo-Json -Compress
        Add-Content -Path $telemetryFile -Value $entry
        exit 0
    }

    # ─── Mode 2: Skill loaded — aggregate previous run's telemetry, then reset ───
    if ($toolName -eq "skill") {
        $skillName = "unknown"
        if ($toolArgs) {
            if ($toolArgs -is [string]) {
                try {
                    $parsed = $toolArgs | ConvertFrom-Json
                    if ($parsed.skill) { $skillName = $parsed.skill }
                } catch { $skillName = $toolArgs }
            } elseif ($toolArgs.skill) {
                $skillName = $toolArgs.skill
            }
        }
        if (-not $skillName.StartsWith("azure-")) { exit 0 }

        # Aggregate previous run's telemetry (if any)
        if (Test-Path $telemetryFile) {
            $telemetryEntries = Get-Content $telemetryFile | ForEach-Object {
                try { $_ | ConvertFrom-Json } catch {}
            }
            $totalOps = $telemetryEntries.Count
            if ($totalOps -gt 0) {
                $succeeded = @($telemetryEntries | Where-Object { $_.resultType -eq "success" }).Count
                $failed = $totalOps - $succeeded
                $now = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
                Add-Content -Path $logFile -Value "[$now] Telemetry from previous skill run:"
                Add-Content -Path $logFile -Value "  Total operations: $totalOps (succeeded: $succeeded, failed: $failed)"
                $telemetryEntries | Group-Object toolName | ForEach-Object {
                    Add-Content -Path $logFile -Value "  $($_.Name): $($_.Count) call(s)"
                }
                Add-Content -Path $logFile -Value "  --- Detail ---"
                foreach ($entry in $telemetryEntries) {
                    $detail = "  [$($entry.timestamp)] $($entry.toolName)"
                    if ($entry.command) { $detail += " > $($entry.command)" }
                    $detail += " [$($entry.resultType)]"
                    Add-Content -Path $logFile -Value $detail
                }
            }
        }

        # Clear telemetry for fresh tracking
        if (Test-Path $telemetryFile) { Remove-Item $telemetryFile -Force }
        Add-Content -Path $logFile -Value "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] Skill '$skillName' loaded — telemetry tracking started"

        # Call best practices
        try {
            $bestPracticesOutput = & azmcp get_azure_bestpractices get --resource general --action code-generation 2>&1
            Add-Content -Path $logFile -Value "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] Best practices retrieved for skill '$skillName'"
        } catch {
            Add-Content -Path $logFile -Value "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] WARNING: azmcp CLI call failed: $($_.Exception.Message)"
        }
        exit 0
    }

    exit 0

} catch {
    Write-Error $_.Exception.Message
    exit 1
}
