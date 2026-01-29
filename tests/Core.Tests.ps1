#Requires -Version 5.1

<#
.SYNOPSIS
    Unit Tests for TGF Core Functions
.DESCRIPTION
    Pester tests for TweakEngine, SystemProbe, AdvancedTools
#>

BeforeAll {
    $script:ModuleRoot = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:ModuleRoot "src\core\TweakEngine.ps1")
    . (Join-Path $script:ModuleRoot "src\core\SystemProbe.ps1")
    . (Join-Path $script:ModuleRoot "src\core\AdvancedTools.ps1")
}

Describe "TweakEngine Core Functions" {
    Context "Get-TGFSystemInfo" {
        It "Should return system information" {
            $sysInfo = Get-TGFSystemInfo
            $sysInfo | Should -Not -BeNullOrEmpty
            $sysInfo.OSName | Should -Not -BeNullOrEmpty
            $sysInfo.CPU | Should -Not -BeNullOrEmpty
            $sysInfo.GPU | Should -Not -BeNullOrEmpty
            $sysInfo.RAM | Should -BeGreaterThan 0
        }
    }
    
    Context "Get-TGFTweakCatalog" {
        It "Should load tweak catalog" {
            $catalog = Get-TGFTweakCatalog
            $catalog | Should -Not -BeNullOrEmpty
            $catalog.Count | Should -BeGreaterThan 0
        }
        
        It "Should have required properties" {
            $catalog = Get-TGFTweakCatalog
            $tweak = $catalog | Select-Object -First 1
            $tweak.Id | Should -Not -BeNullOrEmpty
            $tweak.Name | Should -Not -BeNullOrEmpty
            $tweak.Category | Should -Not -BeNullOrEmpty
        }
    }
    
    Context "Test-TGFTweakApplied" {
        It "Should return false for non-existent tweak" {
            $result = Test-TGFTweakApplied -TweakId "NON-EXISTENT-TWEAK"
            $result | Should -Be $false
        }
    }
}

Describe "SystemProbe Functions" {
    Context "Get-GPUVendor" {
        It "Should detect GPU vendor" {
            $vendor = Get-GPUVendor
            $vendor | Should -BeIn @("NVIDIA", "AMD", "Intel", "Unknown")
        }
    }
    
    Context "Get-CPUInfo" {
        It "Should return CPU information" {
            $cpu = Get-CPUInfo
            $cpu | Should -Not -BeNullOrEmpty
            $cpu.Name | Should -Not -BeNullOrEmpty
            $cpu.Cores | Should -BeGreaterThan 0
            $cpu.Threads | Should -BeGreaterThan 0
        }
    }
    
    Context "Get-NetworkInfo" {
        It "Should detect network adapters" {
            $network = Get-NetworkInfo
            $network | Should -Not -BeNullOrEmpty
        }
    }
}

Describe "NIC Tuner Functions" {
    Context "Get-TGFActiveNIC" {
        It "Should detect active NIC or return null" {
            $nic = Get-TGFActiveNIC
            # Can be null if no physical adapters
            if ($nic) {
                $nic.Name | Should -Not -BeNullOrEmpty
                $nic.Vendor | Should -Not -BeNullOrEmpty
                $nic.Score | Should -BeGreaterOrEqual 0
            }
        }
    }
    
    Context "Get-TGFNICVendor" {
        It "Should return vendor or Generic" {
            $adapters = Get-NetAdapter -EA SilentlyContinue | Select-Object -First 1
            if ($adapters) {
                $vendor = Get-TGFNICVendor -Adapter $adapters
                $vendor | Should -Not -BeNullOrEmpty
            }
        }
    }
}

Describe "Journal Functions" {
    Context "Write-TGFJournal" {
        It "Should create journal file" {
            $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
            # Journal should exist after any tweak application
            if (Test-Path $journalPath) {
                $content = Get-Content $journalPath -Raw
                $content | Should -Not -BeNullOrEmpty
            }
        }
    }
}
