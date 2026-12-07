# 编译并打包崩溃测试模组
#
# 用法：
#   pwsh -File tool/crash_test_mod/build.ps1
#   pwsh -File tool/crash_test_mod/build.ps1 -InstallTo "data\versions\v8 Build 160.3\data"
param(
    [string]$JdkHome = '',
    [string]$MindustryJar = '',
    [string]$OutputJar = '',
    [string]$InstallTo = ''
)

$ErrorActionPreference = 'Stop'
$modRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Resolve-Path (Join-Path $modRoot '..\..')

function Find-Javac {
    if ($JdkHome) {
        $candidate = Join-Path $JdkHome 'bin\javac.exe'
        if (Test-Path $candidate) { return $candidate }
        throw "指定的 JDK 里没有 javac：$JdkHome"
    }
    if ($env:JAVA_HOME) {
        $candidate = Join-Path $env:JAVA_HOME 'bin\javac.exe'
        if (Test-Path $candidate) { return $candidate }
    }
    $fromPath = Get-Command javac.exe -ErrorAction SilentlyContinue
    if ($fromPath) { return $fromPath.Source }
    $fallbacks = @(
        'C:\Program Files\Java\jdk-23\bin\javac.exe',
        'C:\Program Files\Java\jdk-21\bin\javac.exe',
        'C:\Program Files\Java\jdk-17\bin\javac.exe'
    )
    foreach ($candidate in $fallbacks) {
        if (Test-Path $candidate) { return $candidate }
    }
    throw '找不到 javac，用 -JdkHome 指定一个 JDK 17 及以上版本'
}

function Find-MindustryJar {
    if ($MindustryJar) {
        if (!(Test-Path $MindustryJar)) { throw "游戏本体不存在：$MindustryJar" }
        return (Resolve-Path $MindustryJar).Path
    }
    # 优先 v160.3：模组按它编的；没有就拿最近改动的 v8 本体
    $jars = Get-ChildItem (Join-Path $repoRoot 'data\mindustrys') -Filter 'mindustry-*.jar' -ErrorAction SilentlyContinue
    if (!$jars) { throw 'data\mindustrys 下没有游戏本体，用 -MindustryJar 指定一个 v8 的 jar' }
    $preferred = $jars | Where-Object { $_.Name -like 'mindustry-v160.3*' } | Select-Object -First 1
    if ($preferred) { return $preferred.FullName }
    return ($jars | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
}

$javacPath = Find-Javac
$jdkBin = Split-Path -Parent $javacPath
$jarTool = Join-Path $jdkBin 'jar.exe'
if (!(Test-Path $jarTool)) {
    $fromPath = Get-Command jar.exe -ErrorAction SilentlyContinue
    if (!$fromPath) { throw '找不到 jar，用 -JdkHome 指定完整 JDK' }
    $jarTool = $fromPath.Source
}
$gameJar = Find-MindustryJar
$outJar = if ($OutputJar) { $OutputJar } else { Join-Path $modRoot 'build\copper-crash-lab.jar' }
$classesDir = Join-Path $modRoot 'build\classes'

Write-Output "JDK: $javacPath"
Write-Output "游戏本体: $gameJar"

if (Test-Path (Join-Path $modRoot 'build')) {
    Remove-Item (Join-Path $modRoot 'build') -Recurse -Force
}
New-Item -ItemType Directory -Path $classesDir -Force | Out-Null

$sources = Get-ChildItem (Join-Path $modRoot 'src') -Recurse -Filter '*.java' |
    ForEach-Object { $_.FullName }
& $javacPath --release 17 -encoding UTF-8 -cp $gameJar -d $classesDir $sources
if ($LASTEXITCODE -ne 0) { throw '编译失败' }

Copy-Item (Join-Path $modRoot 'mod.json') (Join-Path $classesDir 'mod.json') -Force
New-Item -ItemType Directory -Path (Split-Path -Parent $outJar) -Force | Out-Null
Remove-Item $outJar -ErrorAction SilentlyContinue
& $jarTool cf $outJar -C $classesDir .
if ($LASTEXITCODE -ne 0) { throw '打包失败' }
Write-Output "已生成: $outJar"

if ($InstallTo) {
    $modsDir = Join-Path $InstallTo 'mods'
    New-Item -ItemType Directory -Path $modsDir -Force | Out-Null
    Copy-Item $outJar (Join-Path $modsDir 'copper-crash-lab.jar') -Force
    Write-Output "已安装到: $modsDir"
    Write-Output '首次启动后改 mods\copper-crash-lab\crash-target.txt 选用例，见 README'
}
