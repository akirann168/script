# Windows PowerShell 5.1 以降。-Install で定期実行を登録、引数なしで一度だけ同期。
param(
    [switch]$Install,
    [string]$GitPath = (Get-Command git -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
)

$ErrorActionPreference = 'Stop'
$taskName = 'AviUtl-AnmSync'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $repo
if (-not (Test-Path -LiteralPath '.git' -PathType Container)) {
    throw 'script リポジトリ内の tools から実行してください。'
}

function Invoke-Git {
    $output = & $GitPath @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args[0]) が失敗しました ($LASTEXITCODE)。" }
    $output
}

function Sync-Anm {
    $env:GIT_TERMINAL_PROMPT = '0'
    $env:GCM_INTERACTIVE = 'never'
    if ((Invoke-Git remote get-url origin) -notmatch '^https://github\.com/akirann168/script(\.git)?/?$') {
        throw 'origin が対象の GitHub リポジトリと一致しません。'
    }
    if ((Invoke-Git branch --show-current) -ne 'main') {
        if ($Install) { throw 'main ブランチで登録してください。' }
        return 'main 以外のため保留'
    }
    Invoke-Git fetch --quiet --no-tags --no-recurse-submodules origin refs/heads/main:refs/remotes/origin/main
    $target = Invoke-Git rev-parse refs/remotes/origin/main
    $head = Invoke-Git rev-parse HEAD
    if ($head -eq $target) { return "同期済み $head" }
    if (-not (Invoke-Git diff --name-only $head $target '--' ':(glob)AI トランジション/**/*.anm')) {
        return '対象の .anm に変更なし'
    }
    if ((Invoke-Git merge-base $head $target) -ne $head) { throw 'ローカルのコミットがあるため保留' }
    if (Invoke-Git status --porcelain --untracked-files=normal) { return '未コミットの変更があるため保留' }
    if ((Invoke-Git branch --show-current) -ne 'main' -or (Invoke-Git rev-parse HEAD) -ne $head) {
        return '同期中にブランチまたはコミットが変わったため保留'
    }
    # pull --ff-only を取得と取り込みに分け、確認したコミットだけを使う。
    Invoke-Git merge --quiet --ff-only --no-autostash --no-overwrite-ignore $target
    "更新完了 $target"
}

$log = Join-Path $repo '.git/AviUtl-AnmSync.log'
try {
    $result = Sync-Anm
    "$(Get-Date -Format s) $result" | Set-Content -LiteralPath $log -Encoding UTF8
    Write-Output $result
} catch {
    "$(Get-Date -Format s) $_" | Set-Content -LiteralPath $log -Encoding UTF8
    throw
}

if ($Install) {
    # 取り込んだファイルが定期タスクの実行内容を自動で変更しないようにする。
    $worker = Join-Path $repo '.git/Sync-Anm.ps1'
    if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
        throw "$taskName は登録済みです。"
    }
    Copy-Item -LiteralPath $PSCommandPath -Destination $worker
    $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $arguments = '-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "{0}" -GitPath "{1}"' -f $worker, $GitPath
    $action = New-ScheduledTaskAction -Execute $powershell -Argument $arguments -WorkingDirectory $repo
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)
    $user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 4)
    Register-ScheduledTask -TaskName $taskName -Principal $principal -Action $action -Trigger $trigger -Settings $settings -Description 'AviUtl の .anm 更新を5分ごとに確認し、main を早送りで同期します。'
}
