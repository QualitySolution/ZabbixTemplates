# rdp_monitor.ps1 - helper for Zabbix UserParameters (QS Windows by Zabbix agent NEW)
# Usage: powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File rdp_monitor.ps1 -Metric cert|grace|reboot
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('cert', 'grace', 'reboot')]
    [string]$Metric
)
$ErrorActionPreference = 'SilentlyContinue'

switch ($Metric) {

    # Days until the certificate used by RDP-Tcp expires; -1 if it cannot be found
    'cert' {
        $cert = $null
        $hash = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp').SSLCertificateSHA1Hash
        if ($hash) {
            $thumb = ($hash | ForEach-Object { $_.ToString('X2') }) -join ''
            $cert = Get-ChildItem Cert:\LocalMachine -Recurse |
                Where-Object { $_.Thumbprint -eq $thumb } |
                Select-Object -First 1
        }
        if (-not $cert) {
            $cert = Get-ChildItem 'Cert:\LocalMachine\Remote Desktop' |
                Sort-Object NotAfter -Descending |
                Select-Object -First 1
        }
        if ($cert) { [int][math]::Floor(($cert.NotAfter - (Get-Date)).TotalDays) } else { -1 }
    }

    # Days left in the RDS licensing grace period; -1 if unavailable
    'grace' {
        $setting = Get-CimInstance -Namespace 'root\cimv2\terminalservices' -ClassName Win32_TerminalServiceSetting
        if ($setting) {
            $res = Invoke-CimMethod -InputObject $setting -MethodName GetGracePeriodDays
            if ($res -and $null -ne $res.DaysLeft) { [int]$res.DaysLeft } else { -1 }
        } else { -1 }
    }

    # 1 if Windows waits for a reboot, otherwise 0
    'reboot' {
        $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
                   (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
        if ($pending) { 1 } else { 0 }
    }
}
