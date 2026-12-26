[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release',
    [string]$Version
)

$ErrorActionPreference = 'Stop'
$docsDirectory = $PSScriptRoot
$repoRoot = (Resolve-Path (Join-Path $docsDirectory '..\..')).Path
$artifactRoot = Join-Path $repoRoot 'artifacts\docs'
$workspaceRoot = Join-Path $artifactRoot 'workspace'
$outputRoot = Join-Path $artifactRoot 'adapter'
$articlesRoot = Join-Path $workspaceRoot 'articles'
$metadataSourceRoot = Join-Path $workspaceRoot 'metadata-source'
$manifestPath = Join-Path $outputRoot 'manifest.json'
. (Join-Path $PSScriptRoot 'source-links.ps1')
. (Join-Path $PSScriptRoot '../sdk-version-policy.ps1')
$Version = if ($Version) { Get-SdkReleaseVersion $Version } else { Get-SdkProjectReleaseVersion }

function Set-Utf8File {
    param(
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] [string]$Value
    )

    Set-Content -LiteralPath $Path -Value $Value -Encoding utf8NoBOM
}

function Invoke-Checked {
    param(
        [Parameter(Mandatory)] [string]$Command,
        [Parameter(Mandatory)] [string[]]$Arguments
    )

    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed with exit code $LASTEXITCODE`: $Command $($Arguments -join ' ')"
    }
}

if (-not (Test-Path (Join-Path $repoRoot 'README.md'))) {
    throw "Repository root was not detected: $repoRoot"
}

if (Test-Path $artifactRoot) {
    Remove-Item -LiteralPath $artifactRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $articlesRoot -Force | Out-Null
New-Item -ItemType Directory -Path $metadataSourceRoot -Force | Out-Null
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null

Push-Location $repoRoot
try {
    Invoke-Checked 'dotnet' @('restore', 'MirrorPulse.Adapter.sln', '--locked-mode')
    Invoke-Checked 'dotnet' @('build', 'MirrorPulse.Adapter.sln', '--configuration', $Configuration,
        '--no-restore', '--disable-build-servers', '-m:1', '-p:BuildAdapterReference=true')

    $sdkBuild = Join-Path $repoRoot "src/MirrorPulse.Adapter.Sdk/bin/$Configuration/net10.0-windows"
    foreach ($extension in @('dll', 'pdb', 'xml')) {
        Copy-Item -LiteralPath (Join-Path $sdkBuild "MirrorPulse.Adapter.Sdk.$extension") -Destination $metadataSourceRoot
    }

    $readmeText = Get-Content -LiteralPath (Join-Path $repoRoot 'README.md') -Raw
    $readmeText = $readmeText.Replace('](docs/','](articles/')
    $apiReference = 'https://mirrorpulse.github.io/adapter/api/MirrorPulse.Adapter.Sdk.html'
    $readmeText = $readmeText.Replace($apiReference, 'api/MirrorPulse.Adapter.Sdk.yml')
    $readmeText = $readmeText.Replace('](spec/worker-v2.md)','](https://github.com/mirrorpulse/adapter-sdk/blob/main/spec/worker-v2.md)')
    $readmeText = $readmeText.Replace('](global.json)','](https://github.com/mirrorpulse/adapter-sdk/blob/main/global.json)')
    $readmeText = $readmeText.Replace('](CONTRIBUTING.md)','](https://github.com/mirrorpulse/adapter-sdk/blob/main/CONTRIBUTING.md)')
    $readmeText = $readmeText.Replace('](SECURITY.md)','](https://github.com/mirrorpulse/adapter-sdk/blob/develop/SECURITY.md)')
    $readmeText = $readmeText.Replace('](LICENSE)','](https://github.com/mirrorpulse/adapter-sdk/blob/main/LICENSE)')
    Set-Utf8File (Join-Path $workspaceRoot 'index.md') $readmeText

    $sourceDocsRoot = Join-Path $repoRoot 'docs'
    foreach ($sourceFile in Get-ChildItem -LiteralPath $sourceDocsRoot -Recurse -File -Filter '*.md') {
        $relativePath = [System.IO.Path]::GetRelativePath($sourceDocsRoot, $sourceFile.FullName)
        $destination = Join-Path $articlesRoot $relativePath
        New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
        $content = Get-Content -LiteralPath $sourceFile.FullName -Raw
        $apiPath = [IO.Path]::GetRelativePath((Split-Path $destination -Parent), (Join-Path $workspaceRoot 'api/MirrorPulse.Adapter.Sdk.yml')).Replace('\', '/')
        Set-Utf8File $destination $content.Replace($apiReference, $apiPath)
    }

    $toc = @'
- name: Overview
  href: index.md
  items:
    - name: Documentation home
      href: articles/index.md
- name: Guides
  items:
    - name: Getting started
      href: articles/getting-started.md
    - name: 简体中文
      href: articles/zh-CN/getting-started.md
    - name: العربية
      href: articles/ar-SA/getting-started.md
    - name: Français
      href: articles/fr-FR/getting-started.md
    - name: Русский
      href: articles/ru-RU/getting-started.md
    - name: Español
      href: articles/es-ES/getting-started.md
    - name: Package configuration
      href: articles/package-configuration.md
    - name: Implement a Worker
      href: articles/implementing-a-worker.md
    - name: Test and publish an Adapter
      href: articles/test-and-publish.md
    - name: Original directory admission
      href: articles/original-directory-admission-wire.md
    - name: Original directory retirement
      href: articles/original-directory-retirement-wire.md
    - name: Atomic directory deletion
      href: articles/atomic-original-directory-deletion.md
    - name: SDK trusted publishing
      href: articles/nuget-publishing.md
- name: API reference
  href: api/toc.yml
'@
    Set-Utf8File (Join-Path $workspaceRoot 'toc.yml') $toc

    Push-Location $docsDirectory
    try {
        Invoke-Checked 'dotnet' @('tool', 'run', 'docfx', 'metadata', 'docfx.json')
        Invoke-Checked 'dotnet' @('tool', 'run', 'docfx', 'build', 'docfx.json')
    }
    finally {
        Pop-Location
    }

    if (-not (Test-Path (Join-Path $outputRoot 'index.html'))) {
        throw "DocFX did not produce $outputRoot\index.html"
    }

    # DocFX sees the staged integration tree rather than the repository's
    # authored files. Rewrite contribution links back to their real sources
    # before publishing the bundle; otherwise "Edit this page" points at the
    # non-existent artifacts/docs/workspace tree.
    foreach ($htmlFile in Get-ChildItem -LiteralPath $outputRoot -Recurse -File -Filter '*.html') {
        $htmlText = Get-Content -LiteralPath $htmlFile.FullName -Raw
        $rewritten = Convert-DocumentationSourceLinks $htmlText

        # Keep the return link beside the site brand in the shared navbar.
        $brandTag = '<a class="navbar-brand"'
        $homeLink = '<a class="mp-home-link" href="https://mirrorpulse.github.io/" aria-label="Back to MirrorPulse home" title="Back to MirrorPulse home"><span aria-hidden="true">MirrorPulse</span></a>'
        if ($rewritten.Contains($brandTag, [StringComparison]::Ordinal)) {
            $rewritten = $rewritten.Replace($brandTag, $homeLink + [Environment]::NewLine + '          ' + $brandTag)
        }

        # The modern template does not load a custom public/main.js by itself.
        # Load it from every generated page so breadcrumb repairs apply to
        # pages at the root and at arbitrary nested paths alike.
        $relativeDirectory = [System.IO.Path]::GetRelativePath($outputRoot, $htmlFile.DirectoryName).Replace('\', '/')
        if ($relativeDirectory -cmatch '^articles/(ar-SA|es-ES|fr-FR|ru-RU|zh-CN)$' -and $htmlFile.Name -ceq 'getting-started.html') {
            $locale = $Matches[1]
            $direction = if ($locale -ceq 'ar-SA') { 'rtl' } else { 'ltr' }
            $rewritten = $rewritten.Replace('<html>', ('<html lang="' + $locale + '">'))
            $rewritten = $rewritten.Replace('<article data-uid=', ('<article dir="' + $direction + '" data-uid='))
            if ($direction -ceq 'rtl') {
                $rewritten = $rewritten -creplace '<(code|pre)(?=\s|>)', '<$1 dir="ltr"'
            }
        }
        $depth = if ($relativeDirectory -eq '.') { 0 } else { ($relativeDirectory -split '/').Count }
        $publicPrefix = if ($depth -eq 0) { './' } else { ('../' * $depth) }
        $customScript = '      <script type="module" src="' + $publicPrefix + 'public/main.js"></script>'
        if ($rewritten -notlike '*public/main.js*') {
            $rewritten = $rewritten.Replace('</head>', "$customScript`r`n  </head>")
        }

        if ($rewritten -cne $htmlText) {
            Set-Utf8File -Path $htmlFile.FullName -Value $rewritten
        }
    }

    $docfxVersion = '2.81.0'
    $fileRecords = @(
        foreach ($file in Get-ChildItem -LiteralPath $outputRoot -Recurse -File) {
            if ($file.FullName -eq $manifestPath) {
                continue
            }
            $relative = [System.IO.Path]::GetRelativePath($outputRoot, $file.FullName).Replace('\','/')
            $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            [ordered]@{
                path = $relative
                bytes = $file.Length
                sha256 = $hash
            }
        }
    )

    $manifest = [ordered]@{
        schemaVersion = 1
        project = 'MirrorPulse Adapter SDK'
        sourceCommit = (& git -C $repoRoot rev-parse HEAD).Trim()
        generatedAtUtc = [DateTime]::UtcNow.ToString('o')
        generator = [ordered]@{
            name = 'DocFX'
            version = $docfxVersion
        }
        configuration = $Configuration
        sourceVersion = $Version
        contentRoot = 'adapter'
        files = @($fileRecords)
    }
    Set-Utf8File $manifestPath ($manifest | ConvertTo-Json -Depth 8)
    Write-Output "MirrorPulse Adapter SDK documentation generated: $outputRoot"
}
finally {
    Pop-Location
}
