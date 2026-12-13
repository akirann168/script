# .anm 登録時の取り込み

`AI トランジション/` 内の `.anm` を GitHub の `main` に追加・更新した直後だけ、Windows のクローンに一度取り込みます。定期実行や常駐プロセスは使いません。

## 旧タスクを登録していた場合

以前の `AviUtl-AnmSync` は PC 内のコピーを実行するので、リポジトリを更新しても停止しません。Windows の PowerShell で次を一度実行すると、登録済みの場合だけ以降の定期実行を無効にできます。

```powershell
Get-ScheduledTask -TaskName 'AviUtl-AnmSync' -TaskPath '\' -ErrorAction SilentlyContinue |
    Disable-ScheduledTask
```

## 登録したコミットを一度だけ取り込む

Codex が Windows のクローンを操作できる場合は、プッシュ後にそこで実行します。クラウドから PC に接続できない場合は、Windows の PowerShell で実行してください。今回 GitHub に登録したコミット ID を入力します。

```powershell
Set-Location -LiteralPath 'C:\Users\user\Documents\application\aviutl110\script' -ErrorAction Stop
$commit = Read-Host 'コミット ID（7桁以上）'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\Sync-Anm.ps1 -Commit $commit
```

- 旧版のスクリプトを使用中で、対象の登録が `origin/main` の最新なら、初回は ID の入力行と `-Commit $commit` を省略して実行できます。更新後のスクリプトでも、省略時は `origin/main` の先頭が対象です。
- 取り込み先は `script` リポジトリです。指定のコミットまでの変更には `AI トランジション` 以外のファイルも含まれます。指定より後のコミットは取り込みません。
- 接続先は HTTPS の `github.com/akirann168/script` です。対象が `origin/main` に存在し、対象のコミット自体に `.anm` の追加・更新がある場合に限り、早送りで取り込みます。
- 別のブランチで作業中、未コミットの変更あり、履歴の分岐などの場合は作業内容を保持して停止します。自動再試行はありません。
