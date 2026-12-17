$ErrorActionPreference = 'Stop'
Add-Type -ReferencedAssemblies System.Drawing -Path "$PSScriptRoot/Rig.cs"
[Rig]::Build($PSScriptRoot)
