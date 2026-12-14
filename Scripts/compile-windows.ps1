# Windows family: see Scripts/compile.sh (runs in Git Bash with the Swift toolchain's clang and llvm-lib).
$ErrorActionPreference = 'Stop'
bash Scripts/compile.sh windows
if ($LASTEXITCODE -ne 0) { throw "compile.sh failed" }
