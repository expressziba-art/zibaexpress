$ErrorActionPreference='Stop'
function Check-Exit { if($LASTEXITCODE -ne 0){throw "Check failed with exit code $LASTEXITCODE"} }
Push-Location (Join-Path $PSScriptRoot '..')
try {
 pnpm install --frozen-lockfile; Check-Exit
 pnpm test; Check-Exit
 Push-Location admin
 try {pnpm install --frozen-lockfile; Check-Exit; pnpm typecheck; Check-Exit; pnpm build; Check-Exit} finally {Pop-Location}
 Push-Location mobile
 try {flutter pub get; Check-Exit; flutter analyze; Check-Exit; flutter test; Check-Exit; flutter build web; Check-Exit} finally {Pop-Location}
} finally {Pop-Location}
