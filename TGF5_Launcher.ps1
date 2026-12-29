#Requires -Version 5.1
# Keep parameters and the launcher's exit status intact, including non-interactive previews.
param(
    [ValidateSet("GUI", "CLI")]
    [string]$Mode = "GUI",

    [ValidateSet("en", "de")]
    [string]$Language = "de",

    [string]$ApplyProfile,
    [string]$Profile,
    [Alias('DryRun')][switch]$Preview,
    [switch]$CheckCatalog,
    [switch]$Json,
    [switch]$Inspect,
    [switch]$SelfTest,
    [string]$PlanPath,
    [switch]$ApplyPlan,
    [string]$ExpectedHash,
    [switch]$DnsBenchmark,
    [ValidateSet('A','AAAA')][string]$Record='A',
    [switch]$Diagnostics,
    [string]$NetworkTest,
    [ValidateRange(5,40)][int]$Count = 10,
    [ValidateSet('Before','After','Manual')][string]$Benchmark,
    [ValidateSet(1,3,5)][int]$Runs = 1,
    [ValidateRange(1,64)][int]$CpuWorkers = [Math]::Min(8,[Environment]::ProcessorCount),
    [switch]$Warmup,
    [switch]$Compare,
    [ValidatePattern('^[a-zA-Z0-9_-]+(,[a-zA-Z0-9_-]+)*$')][string]$Selection,
    [ValidatePattern('^[a-zA-Z0-9_-]+(,[a-zA-Z0-9_-]+)*$')][string]$UndoSelection,

    [switch]$SkipDisclaimer,

    [Alias('Guide')][switch]$BeginnerMode
)

$launcher = Join-Path $PSScriptRoot 'src\launcher.ps1'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw "Missing $launcher" }
& $launcher @PSBoundParameters
exit $LASTEXITCODE
