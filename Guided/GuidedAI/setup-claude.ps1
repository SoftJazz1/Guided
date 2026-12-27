# Runs only when you press "Set up Claude" or "Sign in" in GuidedAI's window, in a window of its own so you can see what happens.
# It gets Claude Code with Anthropic's own installer, the one from https://code.claude.com/docs/en/setup, and opens its sign-in.
# GuidedAI never sees your password: you sign in on Anthropic's page in your browser.
param(
    [string]$Exe = '',   # Claude Code, when it's already installed
    [string]$From = 'https://claude.ai/install.ps1',
    [string]$To = (Join-Path $env:USERPROFILE '.local\bin\claude.exe'),
    [switch]$NoWait
)
$Host.UI.RawUI.WindowTitle = 'Set up Claude for GuidedAI'
function Stay($text, $code) {
    Write-Host ''; Write-Host $text -ForegroundColor $(if ($code) { 'Yellow' } else { 'Green' })
    if (-not $NoWait) { Write-Host 'Press Enter to close this window.'; [void][Console]::ReadLine() }
    exit $code
}
if (-not $Exe) {
    Write-Host 'Installing Claude Code from Anthropic. This can take a few minutes.'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; Invoke-RestMethod '$From' | Invoke-Expression"
    $Exe = $To
    if (-not (Test-Path -LiteralPath $Exe)) { Stay 'Claude Code could not be installed. The lines above say why. You can also install it yourself: https://code.claude.com/docs/en/setup' 1 }
}
Write-Host ''; Write-Host 'Now sign in. Your browser opens; use the account with your paid Claude plan (the free plan is not enough).'
& $Exe auth login
if ($LASTEXITCODE) { Stay 'The sign-in did not finish. Press the button in GuidedAI to try again.' 1 }
Stay 'Done. GuidedAI will notice by itself.' 0
