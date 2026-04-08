Get-ChildItem -Path "lib" -Recurse -Filter "*.dart" | ForEach-Object {
    $file = $_.FullName
    $content = Get-Content $file -Raw -Encoding UTF8
    $newContent = $content -replace '\.withOpacity\(([^)]+)\)', '.withValues(alpha: $1)'
    if ($content -ne $newContent) {
        [System.IO.File]::WriteAllText($file, $newContent, [System.Text.Encoding]::UTF8)
        Write-Host "Fixed: $file"
    }
}
Write-Host "All done!"
