#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Secret Manager
.DESCRIPTION
    Handles API secret obfuscation and retrieval.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.2
#>

function Get-TGFAPISecret {
    <#
    .SYNOPSIS
        Retrieve obfuscated API secret
    .DESCRIPTION
        Returns the API secret from environment variable or obfuscated fallback.
        Obfuscation provides minimal security but prevents casual inspection.
    #>
    
    # Check environment variable first (production/custom deployments)
    if ($env:TGF_API_SECRET) {
        return $env:TGF_API_SECRET
    }
    
    # Obfuscated fallback (XOR + Base64)
    # Original: "TGF5-S3cr3t-K3y-2026-Pr0d"
    $obfuscated = "FgUEd28RcSEwcTZvCXE7b3BycHRvEjByJg=="
    $xorKey = 0x42
    
    try {
        # Decode Base64
        $decoded = [Convert]::FromBase64String($obfuscated)
        
        # XOR decrypt
        $result = New-Object byte[] $decoded.Length
        for ($i = 0; $i -lt $decoded.Length; $i++) {
            $result[$i] = $decoded[$i] -bxor $xorKey
        }
        
        return [System.Text.Encoding]::UTF8.GetString($result)
    }
    catch {
        Write-Warning "Secret deobfuscation failed, using emergency fallback"
        # Emergency fallback (should never happen)
        return "TGF5-S3cr3t-K3y-2026-Pr0d"
    }
}
