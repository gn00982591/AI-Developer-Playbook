# 程式變更流程

從[工作流程總圖](Workflow.md)的規則載入、Apply 與 Verify 接續。本圖聚焦於程式變更的規則與測試。實作前置條件、契約變更、審查與歸檔依總圖處理。

```mermaid
flowchart TD
    A["讀取專案規則及實作依據"] --> B{"涉及 .NET 變更？"}
    B -->|是| C["載入 .NET 規則"]
    B -->|否| D["Apply：依已確認方案實作"]
    C --> D
    D --> E{"行為變更且既有測試不足？"}
    E -->|是| F["新增或更新回歸測試"]
    E -->|否| G["Verify：執行適用驗證並記錄證據"]
    F --> G
    G --> H{"必要驗證已通過？"}
    H -->|是| I["回總圖的 Review 或交付"]
    H -->|否| J["沿用總圖的修正重驗或受阻續作"]
```

參照 [Apply 規則](../agents/apply.md)、[.NET 開發規則](../agents/dotnet.md)及[驗證規則](../agents/testing.md)。
