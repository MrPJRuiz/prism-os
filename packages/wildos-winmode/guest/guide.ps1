# Show the sysVoid OS guide on managed Windows desktops only.
# Use the public desktop because the personal desktop is shared with Linux.
# Do not recreate a removed shortcut or replace an existing user shortcut.
$ErrorActionPreference = 'Stop'

$version = '1'
$state = 'C:\ProgramData\WildOS'
$marker = "$state\guide-shortcut"

# The help centre's languages, by folder; English is at the top level.
$byCulture = @{ 'pt-BR' = 'pt-br'; 'zh-CN' = 'zh-cn'; 'zh-SG' = 'zh-cn'; 'zh-TW' = 'zh-tw'; 'zh-HK' = 'zh-tw'; 'zh-MO' = 'zh-tw' }
$byLanguage = 'de', 'fr', 'es', 'it', 'pt', 'nl', 'pl', 'cs', 'sv', 'ro', 'hu', 'el', 'uk', 'ru', 'tr', 'ja', 'ko', 'id', 'vi', 'hi', 'ar'
$ui = [Globalization.CultureInfo]::InstalledUICulture
$folder = $byCulture[$ui.Name]
if (-not $folder -and $byLanguage -contains $ui.TwoLetterISOLanguageName) { $folder = $ui.TwoLetterISOLanguageName }
$url = 'https://www.sysvoid.com/guide/' + $(if ($folder) { "$folder/" } else { '' }) + 'windows/'

$desktop = [Environment]::GetFolderPath('CommonDesktopDirectory')
$link = Join-Path $desktop 'sysVoid OS guide.url'
if ((Test-Path -LiteralPath $link) -and -not (Test-Path -LiteralPath $marker)) {
    return
}
if ((Test-Path $marker) -and -not (Test-Path $link)) {
    'guide removed by its owner, left so'
    return
}
New-Item -ItemType Directory -Force -Path $state | Out-Null
$shell32 = "$env:SystemRoot\System32\shell32.dll"
Set-Content -Encoding ASCII -Path $link -Value @(
    '[InternetShortcut]'
    "URL=$url"
    "IconFile=$shell32"
    'IconIndex=23'
)
Set-Content -Encoding ASCII -Path $marker -Value $version
"guide on the desktop: $url"
