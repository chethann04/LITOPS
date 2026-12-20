$ErrorActionPreference = "Stop"

$env:PATH = "$env:USERPROFILE\.cargo\bin;$env:PATH"
$ndkRoot = "$env:LOCALAPPDATA\Android\Sdk\ndk\28.2.13676358"
$toolchainBin = "$ndkRoot\toolchains\llvm\prebuilt\windows-x86_64\bin"

if (-not (Test-Path $toolchainBin)) {
    throw "Android NDK LLVM toolchain not found at: $toolchainBin"
}

$crateDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$jniLibs = Join-Path $crateDir "..\..\android\app\src\main\jniLibs"

$targets = @(
    @{ Triple = "aarch64-linux-android";    Abi = "arm64-v8a";    Linker = "$toolchainBin\aarch64-linux-android24-clang.cmd" },
    @{ Triple = "armv7-linux-androideabi";  Abi = "armeabi-v7a";  Linker = "$toolchainBin\armv7a-linux-androideabi24-clang.cmd" },
    @{ Triple = "x86_64-linux-android";     Abi = "x86_64";       Linker = "$toolchainBin\x86_64-linux-android24-clang.cmd" }
)

$env:CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER   = $targets[0].Linker
$env:CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER = $targets[1].Linker
$env:CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER    = $targets[2].Linker

Push-Location $crateDir
try {
    foreach ($t in $targets) {
        Write-Host "Building liblitops_core.so for $($t.Abi) ($($t.Triple))..." -ForegroundColor Cyan
        cargo build --release --target $t.Triple
        if ($LASTEXITCODE -ne 0) {
            throw "cargo build failed for $($t.Triple)"
        }
        $outDir = Join-Path $jniLibs $t.Abi
        New-Item -ItemType Directory -Force -Path $outDir | Out-Null
        $srcSo = Join-Path $crateDir "target\$($t.Triple)\release\liblitops_core.so"
        $dstSo = Join-Path $outDir "liblitops_core.so"
        Copy-Item -Path $srcSo -Destination $dstSo -Force
        $sizeKB = [math]::Round((Get-Item $dstSo).Length / 1KB, 1)
        Write-Host "  -> $dstSo ($sizeKB KB)" -ForegroundColor Green
    }
} finally {
    Pop-Location
}
