# 程式變更流程

從[工作流程總圖](Workflow.md)的規則載入、Apply 與 Verify 接續。本圖聚焦於程式變更的規則與測試。實作前置條件、契約變更、審查與歸檔依總圖處理。

```mermaid
flowchart TD
    A["讀取專案規則與本次 Stage 輸入"] --> B{"涉及 .NET 變更？"}
    B -->|是| C["載入 .NET 規則"] --> ENTRY
    B -->|否| ENTRY{"本次會修改程式？"}
    ENTRY -->|只委託 Verify| G
    ENTRY -->|實作| D["Apply：依已確認方案實作"]
    ENTRY -->|其他| BACK["回總圖執行指定 Stage"]
    D --> E{"行為變更且既有測試不足？"}
    E -->|是| F["新增或更新回歸測試"]
    E -->|否| G["Verify：執行適用驗證並記錄證據"]
    F --> G
    G --> H{"必要驗證已通過？"}
    H -->|是| I["按委託範圍交付或接續 Review"]
    H -->|否| J["沿用總圖的修正重驗或受阻續作"]
```

有實作變更時，先核對修改授權和已確認的驗收條件，再進入 Apply。單獨執行 Verify 時，先核對既有證據是否涵蓋目前的 Diff、驗收條件及環境，再補驗缺項。遇到受阻項目時先記錄原因、負責人及恢復條件，繼續其餘可獨立執行的驗證。

參照 [Apply 規則](../agents/apply.md)、[.NET 開發規則](../agents/dotnet.md)及[驗證規則](../agents/testing.md)。
