# Playbook 現行工作流程

本圖整理目前 Playbook 的日常執行流程。Preset 提供主任務與建議順序，也可以直接指定 Stage；依本次需求選擇入口，不必每次走完整流程。

```mermaid
flowchart TD
    %% 所有入口先讀專案規則；涉及資料存取時完成相關來源核對。
    A["提出需求：Preset 或 Stage"] --> B["讀專案與必要規則；核對相關來源"]
    B --> C{"本次任務目標"}

    %% 需求分流沿用既有策略，不重建 Spec Engine 的同義產物。
    C -->|需求整理| D["requirement-intake：釐清目標、範圍、來源與影響，列出未確認事項及建議路徑"]
    D -->|僅委託需求整理| M
    D -->|任務包含實作| E
    C -->|新增功能或正式變更| T{"實作路徑是否已確認？"}
    T -->|已確認| U["沿用所選路徑的規格、方案與既有 Tasks"]
    T -->|需先釐清需求| D
    T -->|可直接分流| E{"依規模、不確定性與變更性質選擇路徑"}
    E -->|大型、新系統或不確定需求| F["Spec Kit：spec / plan / tasks"]
    E -->|既有系統正式變更| G["OpenSpec：Current Truth / Delta"]
    E -->|小型且明確| H["Lightweight：按需 explore / propose"]
    C -->|bug-fix| X["原因未明先 explore；確認根因與影響範圍"]
    C -->|sql-change| Y["確認資料與行為的影響範圍；位置不明先 explore，變更較大時 propose"]
    X --> T
    Y --> T
    C -->|已確認的直接 Stage| S["執行指定 Stage；核對該 Stage 的完成條件"]
    C -->|分析、交接或畫圖| I["system-design / diagram：文件與圖"]
    C -->|會議紀錄| P["meeting-minutes：來源整理與六大分類"]
    P --> Q["核對決議與待辦；匯出並檢查 PDF"]
    Q --> M

    %% 週報可單獨交付；合併任務共用專案進度更新流程。
    C -->|週報| W["確認報告期間與截止日，依指定範本或既有格式整理本期來源"]
    W --> WC{"週報期間、事實、格式與必填欄位已核對？"}
    WC -->|仍缺必要來源或驗證| WD["列出未核對項目，可先交付已確認內容的草稿"]
    WD -->|僅需週報| WS["保留週報草稿與未核對項目"]
    WS -->|範本或來源到位，依補件整理原稿| WC
    WD -->|本次也更新專案進度| PR
    WC -->|已核對| WT{"本次也更新專案進度？"}
    WT -->|否，交付正式週報| M
    WT -->|是| PR
    C -->|專案進度更新| PR["確認截止日，讀取進度來源、既有 MD 與追蹤表；缺少 Excel 時依範本補建"]
    PR --> PU["同步更新 MD 與 Excel，保留完成紀錄，列出進行中、待處理、待解問題與下一步"]
    PU --> PC{"兩份文件截止日及內容一致，工作簿可開啟且資料、公式、工作表與格式已核對？"}
    PC -->|缺漏或無法驗證| PG["列出未完成或未驗證項目，保留既有進度文件"]
    PG -->|只缺驗證，範本或工作簿已可讀| PC
    PG -->|補件確認內容需修改| PU
    PC -->|通過| PD["備妥 MD 與 Excel 配對交付，說明截止日、主要變化與待確認事項"]
    PD -->|僅更新進度| M
    PD -->|週報仍有未核對項目| PART["交付已驗證的 MD 與 Excel；週報保留草稿並列明缺漏"]
    PART -->|週報範本或所缺來源到位| RES["讀取指定範本與補齊的來源，接續週報草稿，沿用已交付且已驗證的 MD 與 Excel"]
    RES --> RC{"週報期間、事實、格式及必填欄位均已核對，且狀態與日期符合進度文件？"}
    RC -->|通過| RF["交付正式週報"]
    RC -->|週報有差異且來源足以確認| FIX["依範本及已確認來源修正週報"]
    FIX --> RC
    RC -->|仍缺資料或差異待釐清| HOLD["保留週報草稿，列明待確認項目"]
    HOLD -->|取得補充資料或確認結果| RES
    PD -->|週報已核對| PW{"週報與進度文件的狀態、日期一致？"}
    PW -->|是，三份文件一併交付| M
    PW -->|不一致| PX{"依來源判定需修正哪份文件？"}
    PX -->|僅週報| WR["修正週報並重核受影響內容"]
    WR --> PW
    PX -->|涉及 MD 或 Excel| PU
    PX -->|依據不足| WAIT["記錄有差異的項目、狀態或日期，以及待補的來源"]
    WAIT -->|取得來源或確認結果| PX

    C -->|review-lite| V["審查 Diff 或指定產物，列出 Findings，必要時局部驗證"]
    V -->|交付複查結果| M
    V -->|需修正且已授權，切換 bug-fix| X
    U --> J
    F --> J["apply / sql：實作與 MD 同步"]
    G --> J
    H --> J
    J --> K["verify：必要 Build / Test / Diff"]
    K --> R
    S --> R{"本次任務或 Preset 要求接續 Review？"}
    I --> R
    R -->|是| L["review：Findings"]
    R -->|否| M

    %% 保留同一任務 Context；只修正已授權且與任務相關的內容。
    L --> M{"本次目標與完成條件已滿足？"}
    M -->|需修正，且已授權| C
    M -->|資料或驗證不足| N["列出缺漏、待確認與未執行項目"]
    M -->|是| O["交付；需要時 archive"]
```

## 圖中步驟的執行條件

- **需求先分流：**大型、新系統或不確定需求優先 Spec Kit；既有系統正式變更優先 OpenSpec；小型且明確變更採 Lightweight Flow。不要求兩套 Spec Engine 同時執行，也不複製它們的正式產物。Requirement Workspace 只在需要時保存來源與分析；已完成需求整理時沿用既有結論。
- **Stage 入口可調整：**已有 Findings、Spec 或 Diff 時直接沿用，只補讀必要來源。分析任務可在取得 Findings 後交付；圖中的文件與 Review 路徑依需求選用。
- **規則按需載入：**Stage 引用既有 Rule Module；畫圖時選 Diagram Profile，Modifier 調整本次輸出。需要時查 Registry 與 Data References。
- **資料存取先核對：**由 Project 總索引與各資料庫索引，定位 ContextProcedures 的介面／實作、參數、Result，以及 SP／Function 本體與必要 Table／View；核對後才決定沿用、最小修改、EF Core 完整查詢或新增 SP。MD 負責定位，程式與 SQL 負責判定；來源缺漏時只進行不依賴缺漏資訊的工作。
- **效能與多資料庫：**阻擋逐筆補查、完整候選取回後篩選，以及可由資料庫完成卻拆成多次查詢的 C# 拼接。必要的跨資料庫 Service 整合須限定範圍、批次取得，記錄理由、交易與一致性。
- **程式與文件一起同步：**產生、重新產生或修改資料存取程式時，同一變更更新所屬資料庫 MD；跨資料庫流程有異動才同步相關流程文件。此規範尚未提供自動索引生成器。
- **Verify / Review：**驗證與本次變更相關的結果、權限及查詢成本；Review 以 Diff 或指定產物為主。已證實的禁止模式列為必修，未修正不得判定通過；無環境或來源不足時明列限制。純 Review 不自行修改。
- **歸檔與輸出：**archive 沿用所選 Engine 的產物生命週期；Lightweight 按需整理方案、Diff 與驗證，Playbook 自身待辦依 Backlog 完成規則。一次性產物集中於 `.ai-output/`；正式文件確認後放入 `docs/`。

同一任務切換 Stage 保留 Context，不重掃 Repository，也不重新執行 PowerShell。第一次導入、特殊同步或舊 Snapshot 相容模式請參閱 [Installation](Installation.md)。

## 開發資安檢查

| 階段 | 執行與記錄 |
| --- | --- |
| 需求／Explore | 辨識變更入口、資料、操作者與外部依賴，按需載入[開發資安索引](security/README.md)的對應主題。 |
| Propose | 在既有 Spec Engine 產物或 Lightweight 方案記錄適用控制、驗收條件與待確認事項。 |
| Apply／SQL | 沿用專案控制，實作已確認的措施。影響範圍變動時補查相關條件。 |
| Verify／Review | 依適用主題核對 Diff、執行驗收，記錄實際環境、結果與缺口。 |
| 交付／部署 | 涉及發布時核對產物和正式設定。涉及重要寫入、雲端或 AI 時，依方案核對適用的復原、責任及監測安排。 |

三條需求分流共用此檢查。直接呼叫 Stage 時，沿用已有的判斷與證據，缺漏時按當前任務範圍補查。

## 來源

本圖依以下現行文件整理；詳細規則與完成條件以來源文件為準。

- [Spec Strategy](Spec_Strategy.md) 與 [Requirement Intake](../presets/requirement-intake.md)：需求入口與 Spec Engine 分流。
- [Usage](Usage.md)：日常入口、流程選擇與 Stage 串接。
- [Stage Execution](Stage_Execution.md)：同一任務的 Context 延續與規則載入。
- [Architecture Definitions](Architecture_Definitions.md)：Preset、Workflow、Stage、Rule Module、Profile、Modifier 與產物責任。
- [Data Access](Data_Access.md) 與 [Data Access Rules](../agents/data-access.md)：資料存取前置檢查、效能阻擋、多資料庫及 MD 同步。
- [OPSX Workflow](OPSX_Workflow.md) 與 [Archive Rules](../agents/archive.md)：變更規格、實作與歸檔。
- [System Design Preset](../presets/system-design.md) 與 [Diagramming Rules](../agents/diagramming.md)：分析文件範圍與 Mermaid 圖表規則。

## 會議紀錄流程

會議紀錄需求 → 讀取逐字稿或筆記 → 依六大分類整理 → 核對決議、待辦與待確認事項 → 匯出並逐頁檢查 PDF → 交付。分類、缺漏標示、檔名與完成條件統一由 [Meeting Minutes Rules](../agents/meeting-minutes.md) 定義。可獨立執行，不要求進入 Spec Engine 或程式實作流程。

## 專案進度更新流程

建立／接續專案 → 讀取既有 MD、Excel 與進度來源 → 依規則選用追蹤表範本 → 缺少 Excel 時複製範本補建 → 整理截至當下的已完成、進行中、待處理、待解問題與下一步 → 同步更新 MD 與 `.xlsx` → 核對一致性與工作簿 → 配對交付。

每個專案均須建立並維護對應 Excel；進度更新保留已完成紀錄，涵蓋目前全部狀態，不只更新本次完成事項。未另有適用的指定範本時，使用儲存庫內的 [紅色抬頭追蹤表範本](../templates/project-progress.xlsx)。詳細欄位、未知資訊與完成條件統一由 [Project Progress Rules](../agents/project-progress.md) 定義。此流程可獨立執行；專案進度更新須在交付前完成文件同步。

## 週報流程

確認報告期間與指定範本、整理本期資料，再依 [Weekly Report Rules](../agents/weekly-report.md) 核對後交付。若同時更新專案進度，即使週報指定範本無法讀取，仍依進度來源同步更新 MD 與 Excel。兩份進度文件驗證通過即可配對交付，週報保留草稿並列明缺漏；補齊後再核對週報與進度文件的狀態及日期。
