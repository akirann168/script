# Windows PowerShell 5.1 以降。登録した .anm のコミットまで一度だけ取り込む。
[CmdletBinding()]
param(
    [ValidatePattern('^[0-9a-fA-F]{7,40}$')]
    [string]$Commit,
    [string]$GitPath = (Get-Command git -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
)

$ErrorActionPreference = 'Stop'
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
        return 'main 以外のため保留'
    }
    Invoke-Git fetch --quiet --no-tags --no-recurse-submodules origin refs/heads/main:refs/remotes/origin/main
    $remote = Invoke-Git rev-parse refs/remotes/origin/main
    $head = Invoke-Git rev-parse HEAD
    $target = $remote
    if ($Commit) {
        $target = Invoke-Git rev-parse --verify "$Commit^{commit}"
        if ((Invoke-Git merge-base $target $remote) -ne $target) {
            throw '指定のコミットは origin/main にありません。'
        }
    }
    $base = Invoke-Git merge-base $head $target
    if ($base -eq $target) { return "取り込み済み $target" }
    if ($base -ne $head) { throw 'ローカルのコミットがあるため保留' }

    # 対象外の更新や削除だけのコミットでは作業ツリーを進めない。
    $registration = Invoke-Git log -1 --first-parent --no-renames --diff-filter=AM --format=%H "$head..$target" '--' ':(glob)AI トランジション/**/*.anm'
    if ($registration -ne $target) { return '対象コミットに .anm の追加・更新なし' }
    if (Invoke-Git status --porcelain --untracked-files=normal) { return '未コミットの変更があるため保留' }
    if ((Invoke-Git branch --show-current) -ne 'main' -or (Invoke-Git rev-parse HEAD) -ne $head) {
        return '同期中にブランチまたはコミットが変わったため保留'
    }
    # pull --ff-only を取得と取り込みに分け、確認したコミットだけを使う。
    Invoke-Git merge --quiet --ff-only --no-autostash --no-overwrite-ignore $target
    if ((Invoke-Git rev-parse HEAD) -ne $target) { throw '取り込み後のコミットが一致しません。' }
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
