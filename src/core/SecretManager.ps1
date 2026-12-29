#Requires -Version 5.1
# Only authenticated submissions need a configured credential. Never ship one in the client.
function Get-TGFAPISecret {
    if ([string]::IsNullOrWhiteSpace($env:TGF_API_SECRET)) {
        throw 'Uploads require a configured TGF_API_SECRET. Local features are available without it.'
    }
    return $env:TGF_API_SECRET
}
