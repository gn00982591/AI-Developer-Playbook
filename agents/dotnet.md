# .NET 開發規則

適用於 .NET 程式、專案設定或套件變更。

- 核對專案適用的 `global.json`、目標框架、`.editorconfig`、nullable 設定與共用建置設定。SDK、目標框架及套件大版本變更須符合本次已確認範圍。
- 沿用既有相依性注入、服務生命週期及註冊位置。非同步 I/O 使用 `async` / `await`，依既有介面與框架慣例採用 `Async` 命名，並將呼叫端的 `CancellationToken` 傳給支援取消的下游操作。
- 優先依專案 CI 或建置腳本驗證。無現成入口時，依變更範圍選用 `dotnet restore`、`dotnet build`、`dotnet test`，以及專案支援的 `dotnet format --verify-no-changes`。依[驗證規則](testing.md)記錄命令、結果及限制。
