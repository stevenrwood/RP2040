<#
  grbl-settings.ps1 - back up or restore a grblHAL controller's $-settings over telnet.

  Why this exists: a plain reflash preserves NVS, but any change that alters the NVS
  FINGERPRINT (e.g. N_AXIS 4->3) forces a migration that resets whole setting groups to
  firmware defaults - on 2026-11-28 that silently dropped the rapids/accels to the grbl
  floor (500 mm/min, 10 mm/sec^2) and wiped the $14 control-signal inverts. Compile
  defaults (CMakeLists) set a sane FLOOR, but they only apply on a reset and are provisional.
  A saved $$ dump replayed after a reflash restores the EXACT last-known-good config,
  fingerprint change or not, and independently of ioSender (whose connect-time machine-setup
  wizard has its own opinions about $20/$22/$23).

  Usage (PowerShell, from the repo):
    pwsh -File scripts\bench\grbl-settings.ps1 -Mode Backup  -File scripts\bench\cncbuild.settings
    pwsh -File scripts\bench\grbl-settings.ps1 -Mode Restore -File scripts\bench\cncbuild.settings

  The controller must be reachable on telnet (default 192.168.1.177:23) and nothing else may
  hold the single telnet slot - close ioSender first. Restore sends each $n=v line and checks
  the ack, reporting any that returned error:. It does NOT soft-reset; power-cycle or reset
  after a restore if a setting needs it.
#>
param(
    [ValidateSet('Backup','Restore')][Parameter(Mandatory=$true)][string]$Mode,
    [Parameter(Mandatory=$true)][string]$File,
    [string]$GrblHost = '192.168.1.177',
    [int]$Port = 23
)

function Connect-Grbl {
    param([string]$GrblHost, [int]$Port)
    $c = [System.Net.Sockets.TcpClient]::new()
    $iar = $c.BeginConnect($GrblHost, $Port, $null, $null)
    if (-not $iar.AsyncWaitHandle.WaitOne(3000)) { throw "connect timeout to ${GrblHost}:$Port (is ioSender still open?)" }
    $c.EndConnect($iar)
    $s = $c.GetStream(); $s.ReadTimeout = 1500
    Start-Sleep -Milliseconds 200          # let any connect banner arrive
    $buf = [byte[]]::new(2048)
    try { while ($s.DataAvailable) { [void]$s.Read($buf, 0, $buf.Length) } } catch {}
    return @{ Client = $c; Stream = $s }
}

# Send one line, read until an "ok" / "error:" ack or timeout. Returns the collected text.
function Send-Line {
    param($Stream, [string]$Line, [int]$TimeoutMs = 1500)
    $tx = [System.Text.Encoding]::ASCII.GetBytes($Line + "`r`n")
    $Stream.Write($tx, 0, $tx.Length); $Stream.Flush()
    $sb = [System.Text.StringBuilder]::new()
    $buf = [byte[]]::new(2048)
    $deadline = [DateTime]::UtcNow.AddMilliseconds($TimeoutMs)
    while ([DateTime]::UtcNow -lt $deadline) {
        try { $n = $Stream.Read($buf, 0, $buf.Length) } catch { break }
        if ($n -le 0) { break }
        for ($i = 0; $i -lt $n; $i++) {
            $b = $buf[$i]
            if ($b -eq 0xFF) { $i += 2; continue }
            if ($b -eq 13 -or $b -eq 10 -or ($b -ge 32 -and $b -le 126)) { [void]$sb.Append([char]$b) }
        }
        if ($sb.ToString() -match '(^|\n)(ok|error:\d+)\s*$') { break }
    }
    return $sb.ToString()
}

$conn = Connect-Grbl -GrblHost $GrblHost -Port $Port
try {
    if ($Mode -eq 'Backup') {
        $text = Send-Line -Stream $conn.Stream -Line '$$' -TimeoutMs 4000
        $lines = @($text -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\$\d+=' })
        if ($lines.Count -eq 0) { throw 'no $-settings read back - nothing written' }
        $header = @(
            "# grblHAL settings backup - $GrblHost - $([DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss'))",
            "# restore with: pwsh -File scripts\bench\grbl-settings.ps1 -Mode Restore -File <this file>"
        )
        Set-Content -Path $File -Value ($header + $lines) -Encoding ASCII
        Write-Output ("Backed up {0} settings to {1}" -f $lines.Count, $File)
    }
    else {
        if (-not (Test-Path $File)) { throw "settings file not found: $File" }
        $lines = @(Get-Content $File | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\$\d+=' })
        if ($lines.Count -eq 0) { throw "no `$n=v lines in $File" }
        $fail = @()
        foreach ($l in $lines) {
            $resp = Send-Line -Stream $conn.Stream -Line $l
            if ($resp -match 'error:(\d+)') { $fail += ("{0} -> error:{1}" -f $l, $Matches[1]) }
        }
        Write-Output ("Restored {0} settings from {1}" -f $lines.Count, $File)
        if ($fail.Count) {
            Write-Output "  the following were rejected (often read-only/unavailable on this build - usually harmless):"
            $fail | ForEach-Object { Write-Output ("    " + $_) }
        }
    }
}
finally { $conn.Client.Close() }
