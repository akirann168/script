# AviUtl スクリプトの自動同期

Windows で Git for Windows を使い、`akirann168/script` を HTTPS でクローンした環境向けです。タスクは登録したユーザーのログオン中に5分ごとに動作します。

## 初回登録

ローカルクローンの `main` で、PowerShell から次を実行します。最初の `pull` で認証を求められたら、GitHub にサインインしてください。

```powershell
Set-Location -LiteralPath 'C:\Users\user\Documents\application\aviutl110\script' -ErrorAction Stop
if ((git branch --show-current) -ne 'main') { throw 'main ブランチで実行してください。' }
git pull --ff-only origin main
if ($LASTEXITCODE -eq 0) {
    powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\Sync-Anm.ps1 -Install
}
```

登録時に一度同期し、以降はタスク スケジューラの `AviUtl-AnmSync` がバックグラウンドで実行します。`RemoteSigned` の指定は起動した PowerShell プロセスだけに適用されます。

`AI トランジション/` 配下の `.anm` に差分があると、通常の `git pull --ff-only` と同様、ほかのファイルも含めて `main` を最新に進めます。別ブランチで作業中の場合や、未コミットの変更、未追跡ファイル、ローカル独自のコミットがある場合は取り込みを保留します。作業内容を確認して解消すると、次の定期実行で再試行します。

## 確認と解除

```powershell
# すぐに同期を開始
Start-ScheduledTask -TaskName AviUtl-AnmSync

# 最終実行時刻・終了コードと、直近の同期結果を確認
Get-ScheduledTaskInfo -TaskName AviUtl-AnmSync
Get-Content -LiteralPath .\.git\AviUtl-AnmSync.log
```

登録を解除するには、次を実行します。

```powershell
Unregister-ScheduledTask -TaskName AviUtl-AnmSync
```

定期タスクは登録時のコピー `.git/Sync-Anm.ps1` を使用します。同期処理自体を更新したい場合は、登録を解除してから、最新版の内容を確認して再登録してください。
