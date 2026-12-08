# Playbook 現行工作流程

本圖整理目前 Playbook 的日常執行流程。Preset 提供主任務與建議順序，也可以直接指定 Stage；依本次需求選擇入口，不必每次走完整流程。

程式變更的規則載入、回歸測試與驗證接續見[程式變更流程](Code_Change_Workflow.md)。

```mermaid
flowchart TD
    %% 所有入口先讀專案規則；涉及資料存取時完成相關來源核對。
    A["提出任務，按需指定 Preset 或 Stage"] --> B["讀專案與必要規則；核對相關來源"]
    B --> C{"本次任務目標"}

    %% 需求分流沿用既有策略，不重建 Spec Engine 的同義產物。
    C -->|需求整理| D["requirement-intake：釐清目標、範圍、來源與影響，列出未確認事項及建議路徑"]
    D -->|僅委託需求整理| M
    D -->|含實作，路徑已確認| U
    D -->|含實作，尚未選定路徑且可分流| E
    D -->|實作分流仍缺必要依據| N
    C -->|新增功能或正式變更| T{"實作路徑是否已確認？"}
    T -->|已確認| U["接續所選路徑既有的規格、Tasks 或方案"]
    T -->|需先釐清需求| D
    T -->|可直接分流| E{"依規模、不確定性與變更性質選擇路徑"}
    E -->|大型、新系統或不確定需求| F["Spec Kit：spec / plan / tasks"]
    E -->|既有系統正式變更| G["OpenSpec：Current Truth / Delta"]
    E -->|小型且明確| H["Lightweight：按需 explore / propose"]
    C -->|bug-fix| X["原因未明先 explore；確認根因與影響範圍"]
    C -->|sql-change| Y["確認資料與行為的影響範圍；位置不明先 explore，變更較大時 propose"]
    X -->|根因與範圍已確認| T
    Y -->|影響範圍已確認| T
    X -->|缺必要診斷依據| N
    Y -->|缺必要資料來源| N
    C -->|直接指定 Stage| DS{"本次 Stage 會修改實作？"}
    DS -->|apply 或 sql 含實作| DG{"已確認實作依據、驗收條件及修改授權？"}
    DG -->|已齊，含適用的規格審查、UI 確認與資料定義| S["核對輸入，執行指定 Stage 並檢查結果"]
    DG -->|本次可補齊依據與驗收條件| DP["依既有路徑補齊規格、Tasks 或方案與驗收條件"]
    DP --> DG
    DG -->|缺必要來源、決策或授權| N
    DS -->|只委託 Verify| K
    DS -->|其他 Stage 或唯讀工作| S
    C -->|分析、交接或畫圖| I["依需求整理 Findings、文件或圖"]
    C -->|維護功能規格| SPEC["按功能拆檔，核對原編號、索引與舊連結"]
    C -->|整理工作紀錄| LOG["按工單或期間保存事件與證據，更新索引"]
    SPEC --> M
    LOG --> M
    C -->|會議紀錄| P["meeting-minutes：來源整理與六大分類"]
    P --> Q["核對決議與待辦；匯出並檢查 PDF"]
    Q --> M

    %% 週報可單獨交付；合併任務共用專案進度更新流程。
    C -->|週報| W["確認期間與截止日，依週報規則選用格式、整理本期來源"]
    W --> WC{"週報期間、事實、格式與必填欄位已核對？"}
    WC -->|有來源可直接修正| W
    WC -->|仍缺必要來源或驗證| WD["列出未核對項目，可先交付已確認內容的草稿"]
    WD -->|僅需週報，或有效的進度文件已交付| WS["保留週報草稿與未核對項目"]
    WS -->|範本或來源到位，依補件整理原稿| WC
    WD -->|進度文件仍須更新或驗證| PR
    WD -->|本版進度文件已驗證、待交付| PART
    WC -->|已核對| WT{"本次也更新專案進度？"}
    WT -->|否，交付正式週報| M
    WT -->|是，進度文件仍須更新或驗證| PR
    WT -->|是，可沿用本次已驗證的進度文件| PW
    C -->|專案進度更新| PR["確認截止日、進度來源與範本"]
    PR -->|Markdown 有依據可更新| PU["先更新 Markdown，按月歸檔完成的整項或子項，未結父項留待辦"]
    PR -->|Markdown 正確，只需補表| ROWS
    PR -->|兩份已更新，只待驗證| SCOPE
    PR -->|缺必要進度來源| PG
    PU --> ROWS["按工作表與項次找候選列，以原編號核實，舊項加核名稱"]
    ROWS -->|已定位、有權維護且判定依據齊備的欄位| SAVE["彙整同列差異，批次寫入 Excel 並儲存"]
    ROWS -->|資料已相符| PC
    ROWS -->|全批受阻、工作簿鎖定或缺範本| PG
    SAVE -->|已存檔| PC{"讀回先核對事項身分，再驗資料及工作簿，均通過？"}
    SAVE -->|存檔受阻| PG
    PC -->|候選列身分不符，保留原值| LOC["按原編號重新定位，歷史項併核項次及名稱"]
    LOC -->|唯一對照，更新對照後續驗| PC
    LOC -->|仍有歧義| PG
    PC -->|資料已核對，公式或格式未通過| BOOK["回報工作簿驗收待處理，列出位置、預期與處理人"]
    BOOK -->|維護者修復後，確認修復處與受影響範圍| SCOPE
    PC -->|Markdown 需修正| PU
    PC -->|Excel 有可由 Agent 修正的差異| ROWS
    PC -->|部分必要值已核對，其餘已存待驗或待補| PARTIAL["回報部分回填，分列已核對及待補事項"]
    PARTIAL -->|已存待驗且恢復可讀| SCOPE{"續驗時，本批既驗資料的異動範圍？"}
    SCOPE -->|確認未變，只讀待驗值| PC
    SCOPE -->|可定位，加驗異動及相依結果| PC
    SCOPE -->|範圍不明，重驗本批| PC
    PARTIAL -->|待定位、補依據或人工處理| PG
    PC -->|人工改值待釐清，保留原值| PG
    PC -->|尚無必要值核對通過| PG["記下受阻編號、欄位、原因及待驗項目"]
    PG -->|對照已釐清或工作簿可寫，Markdown 已正確| ROWS
    PG -->|人工欄位已修正或只待驗證，資料可讀| SCOPE
    PG -->|取得必要來源，Markdown 需補建或更正| PR
    PC -->|資料與工作簿均通過| PD["進度 MD 與 Excel 已驗證，備妥交付"]
    PD -->|僅更新進度，配對交付| M
    PD -->|週報仍有未核對項目| PART["交付已驗證的 MD 與 Excel；週報保留草稿並列明缺漏"]
    PART -->|週報範本或所缺來源到位| RES["讀取補件、接續原稿，引用已交付的進度文件"]
    RES --> WC
    PD -->|週報已核對| PW{"週報與進度文件的狀態、日期一致？"}
    PW -->|一致，本版進度文件已交付| RF["備妥正式週報，引用已交付的進度文件"]
    RF --> M
    PW -->|一致，本版進度文件隨週報一併交付| M
    PW -->|不一致| PX{"依來源判定需修正哪份文件？"}
    PX -->|僅週報| WR["修正週報原稿"]
    WR --> WC
    PX -->|Markdown 有誤| PU
    PX -->|只有 Excel 有誤| ROWS
    PX -->|依據不足| WAIT["記錄有差異的項目、狀態或日期，以及待補的來源"]
    WAIT -->|取得來源或確認結果| PW

    C -->|review-lite| V["審查 Diff 或指定產物，列出 Findings，必要時局部驗證"]
    V -->|交付複查結果| M
    V -->|需修正且已授權，切換 bug-fix| X
    U --> AC
    F --> AC{"所選路徑的實作依據與驗收條件已齊備？"}
    G --> AC
    H --> AC
    AC -->|已齊且本次實作新功能| SR{"本版規格或方案審查結果？"}
    SR -->|待審| PEND["記下審查負責人與下一步"] --> N
    SR -->|需修正| REV["修正原規格或方案並重新送審"] --> SR
    SR -->|已通過| NF{"本次有使用者畫面？"}
    NF -->|有| UI["UI First：產出核心畫面與操作流程"]
    UI --> CONF{"UI Confirm：需求方確認畫面與操作流程？"}
    CONF -->|需調整| UICHANGE{"是否改變已核准的操作行為、驗收條件或資料契約？"}
    UICHANGE -->|否，僅微調版面且符合原方案| LAYOUT["調整版面"]
    UICHANGE -->|否，畫面或實作偏離原方案| UIFIX["保留 Tasks 原預期值，依原驗收條件修正並重驗"]
    UIFIX -->|通過| UIBACK
    UIFIX -->|仍未符合且可修正| UIFIX
    UIFIX -->|受阻| ITEMBLOCKUI
    UICHANGE -->|是，變更已核准要求| UIPROP["回原方案提出變更並送審"]
    UIPROP --> UIVOTE{"方案變更審查結果？"}
    UIVOTE -->|待審或缺授權| ITEMBLOCKUI{"本次確認入口？"}
    ITEMBLOCKUI -->|重新確認| ITEMBLOCK
    ITEMBLOCKUI -->|首次| N
    UIVOTE -->|需修訂| UIPROP
    UIVOTE -->|已通過且已授權| UIEXPECT["更新受影響 Tasks 的預期結果與待驗項目，依新版方案調整展示"]
    UIVOTE -->|不採用| UIKEEP["記錄決議，保留原方案與 Tasks 預期值"]
    UIKEEP -->|原方案可續行且已授權| UIBACK
    UIKEEP -->|無法續行或缺授權| ITEMBLOCKUI
    LAYOUT --> UIBACK{"依 Tasks 記錄回到本次確認入口"}
    UIEXPECT --> UIBACK
    UIBACK -->|首次| UI
    UIBACK -->|重新確認| REUI
    CONF -->|待回覆| N
    CONF -->|已確認| BUILD
    NF -->|無| BUILD["Apply：依 Tasks 逐步執行並回寫證據"]
    BUILD --> DB["Table → SP：核對定義，只改差異"]
    DB --> PRESENT{"本次含查詢畫面？"}
    PRESENT -->|是| SHOW["查詢呈現：用已完成的元件接實際查詢，核對資料與空結果"]
    PRESENT -->|否| EQ
    SHOW --> EQ{"本次需要 Entity Update？"}
    EQ -->|是| ENT["Entity Update：依 Tasks 執行並驗證模型映射、資料寫回或兩者"] --> K
    EQ -->|否| K
    AC -->|已齊且本次實作其他變更| J["apply / sql：實作，涉及資料存取時同步相關 MD"]
    AC -->|本次可補齊| PREP["依所選路徑補齊規格、Tasks 或方案與驗收條件"]
    PREP --> AC
    AC -->|缺必要來源、決策或授權| N
    J --> K["Verify：逐項核對 Tasks 與有效證據，補驗缺項"]
    K -->|全部必要驗證通過| R
    K -->|未受阻項目失敗且已定位修正方向| CONTRACT{"修正仍符合已核准方案？"}
    CONTRACT -->|是且已授權| FIX
    CONTRACT -->|是但缺修正授權| ITEMBLOCK["在 Tasks 記錄該項受阻原因、負責人與恢復條件（含所需授權）"]
    ITEMBLOCK --> K
    CONTRACT -->|否| CHANGE["回原方案提出契約變更並送審"]
    CHANGE --> CR{"本版方案審查結果？"}
    CR -->|待審或缺授權| ITEMBLOCK
    CR -->|需修訂| CHANGE
    CR -->|不採用變更| KEEP["記錄否決，保留原契約與 Tasks 預期值"]
    KEEP -->|原契約可完成且已授權| FIX
    KEEP -->|無法完成或缺授權| ITEMBLOCK
    CR -->|通過且已授權| REBASE_TASKS["更新受影響 Tasks 的預期結果，舊契約證據改列待驗"]
    REBASE_TASKS --> FIX{"是否改變使用者看到的資料含義、欄位或操作流程？"}
    FIX -->|是| REUI["向需求方展示變更後的畫面或查詢結果，重新確認變更處"]
    REUI -->|已確認| RETRY
    REUI -->|需調整| UICHANGE
    REUI -->|待回覆| ITEMBLOCK
    FIX -->|否| RETRY["在原委託範圍修正受影響步驟，例如查詢結果綁定"]
    RETRY --> K
    K -->|須重新定位原因或分流，且在授權內| C
    K -->|其餘必要項目可獨立執行且條件齊全| RUNPENDING["立即補驗並記錄實際結果"] --> K
    K -->|仍有必要項目受阻且已無可執行項目| VERIFYBLOCK["交付部分結果，記錄受阻原因、負責人與恢復後要驗的項目"]
    VERIFYBLOCK -->|條件恢復且原驗收依據仍有效| K
    VERIFYBLOCK -->|目標、範圍或契約需重新確認| C
    S -->|apply 或 sql 已修改實作，或現況已符合待核對驗收| K
    S -->|其他 Stage 或唯讀工作已完成| R{"本次任務或 Preset 還有要求的 Review 待執行？"}
    S -->|缺必要輸入或執行受阻| N
    S -->|有可修正的缺失且已授權| C
    I --> R
    R -->|是| L["review：Findings"]
    R -->|否| M

    %% 保留同一任務 Context；只修正已授權且與任務相關的內容。
    L --> M{"本次目標與完成條件已滿足？"}
    M -->|需修正，且已授權| C
    M -->|缺少必要資料、驗證或修改授權| N["記下阻礙、已完成項目與下一步"]
    N -->|條件具備，從原任務待辦的 Stage 接續| C
    M -->|是| O["交付；需要時 archive"]
```

## 圖中步驟的執行條件

- **主規格讀取與維護：**總流程的「讀專案與必要規則」「實作依據與驗收條件」及「交付／歸檔」接續[主規格流程](Main_Spec_Workflow.md)。直接進入需求、設計、實作或審查 Stage 時，也從該圖核對一次，沿用本次已查過的規格與證據。

- **需求先分流：**大型、新系統或不確定需求優先 Spec Kit；既有系統正式變更優先 OpenSpec；小型且明確變更採 Lightweight Flow。不要求兩套 Spec Engine 同時執行，也不複製它們的正式產物。Requirement Workspace 只在需要時保存來源與分析；已完成需求整理時沿用既有結論。
- **直接指定 Stage** 時依該階段的輸入與完成條件執行。`apply` 或 `sql` 有實際修改時，接回同一個 `verify`。既有證據須涵蓋目前的 Diff、驗收條件及執行環境，其餘必要項目補驗。只委託探索、需求整理或審查時，交付 Findings、建議路徑或審查結論即可。直接執行的 Review 已計入本次任務。
- **規則按需載入：**Stage 引用既有 Rule Module；畫圖時選 Diagram Profile，Modifier 調整本次輸出。需要時查 Registry 與 Data References。
- **資料存取先核對：**由 Project 總索引與各資料庫索引，定位 ContextProcedures 的介面／實作、參數、Result，以及 SP／Function 本體與必要 Table／View；核對後才決定沿用、最小修改、EF Core 完整查詢或新增 SP。MD 負責定位，程式與 SQL 負責判定；來源缺漏時只進行不依賴缺漏資訊的工作。
- **效能與多資料庫：**阻擋逐筆補查、完整候選取回後篩選，以及可由資料庫完成卻拆成多次查詢的 C# 拼接。必要的跨資料庫 Service 整合須限定範圍、批次取得，記錄理由、交易與一致性。
- **程式與文件一起同步：**產生、重新產生或修改資料存取程式時，同一變更更新所屬資料庫 MD；跨資料庫流程有異動才同步相關流程文件。此規範尚未提供自動索引生成器。
- **驗證與審查** 各自記錄結果。實作須通過範圍內的必要驗證，包括受影響的權限及查詢成本。已證實違反禁止模式的問題列為必修，修正後重驗。只委託 Review 時可交付 Findings，並標明受審變更的驗收狀態。已授權修正才接續修改。缺少來源、環境或決策時，記下缺哪一項、由誰處理、具備什麼條件後回到哪個步驟。
- **歸檔與輸出：**archive 沿用所選 Engine 的產物生命週期；Lightweight 按需整理方案、Diff 與驗證，Playbook 自身待辦依 Backlog 完成規則。一次性產物集中於 `.ai-output/`；正式文件確認後，依專案入口登記的階段或正式文件目錄歸檔。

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

本圖列出任務的分流、交付及續作路徑。各分支的操作與完成條件由下列文件及本頁對應的交付規則維護。調整分支時，同步相應的 Preset、規則與使用入口，核對正常交付、條件不足及補齊後續作的走向。

- [Spec Strategy](Spec_Strategy.md) 與 [Requirement Intake](../presets/requirement-intake.md)：需求入口與 Spec Engine 分流。
- [Usage](Usage.md)：日常入口、流程選擇與 Stage 串接。
- [Stage Execution](Stage_Execution.md)：同一任務的 Context 延續與規則載入。
- [Bug Fix](../presets/bug-fix.md)、[SQL Change](../presets/sql-change.md) 與 [New Feature](../presets/new-feature.md) 定義實作入口及各自的驗收條件。
- 全面審查使用 `Stage: review`，依目標提交的完整檔案樹逐檔核對並交付全部發現。
- [Review Lite](../presets/review-lite.md) 與 [Code Review Rules](../agents/code-review.md) 定義審查範圍及授權修正的接續方式。
- [Architecture Definitions](Architecture_Definitions.md)：Preset、Workflow、Stage、Rule Module、Profile、Modifier 與產物責任。
- [Data Access](Data_Access.md) 與 [Data Access Rules](../agents/data-access.md)：資料存取前置檢查、效能阻擋、多資料庫及 MD 同步。
- [OPSX Workflow](OPSX_Workflow.md) 與 [Archive Rules](../agents/archive.md)：變更規格、實作與歸檔。
- [System Design Preset](../presets/system-design.md) 與 [Diagramming Rules](../agents/diagramming.md)：分析文件範圍與 Mermaid 圖表規則。

## 會議紀錄流程

會議紀錄需求 → 讀取逐字稿或筆記 → 依六大分類整理 → 核對決議、待辦與待確認事項 → 匯出並逐頁檢查 PDF → 交付。分類、缺漏標示、檔名與完成條件統一由 [Meeting Minutes Rules](../agents/meeting-minutes.md) 定義。可獨立執行，不要求進入 Spec Engine 或程式實作流程。

## 規格與工作紀錄維護

管理與開發 Agent 從同一份索引查到功能的條件、例外與驗收情境。追查舊決定時，依原編號、日期或事件找回當時的證據。拆檔及保留舊連結的做法見[規格拆檔與工作紀錄](../agents/core.md#規格拆檔與工作紀錄)。

## 專案進度更新流程

先更新 Markdown 待辦，依完成月份歸檔整項或已完成的子項。例如本機驗證已完成、業務仍待驗收，完成紀錄只收本機驗證，待辦與主管表的父項繼續追蹤驗收人和下一步。

從更新後的 Markdown 取得工作表名稱與表內項次，彙整差異後一次寫入 Excel。存檔並讀回異動列，兩份在同一截止日核對通過後備妥，依是否合併週報決定交付時點。部分事項已核對時，回報已核對與待補的編號，對照有歧義或待人工處理的欄位保留原值。寫入受阻時保留已完成的 Markdown，恢復可寫後接續補表。已存檔但讀回中斷時，在回填報告列出已存待驗項次，恢復可讀後依變更範圍續驗，範圍無法判定時重驗本批。缺少工作簿時依專案選定的範本補建，預設使用[內建追蹤表](../templates/project-progress.xlsx)。詳細步驟見[專案進度規則](../agents/project-progress.md#更新流程)。

## 週報流程

單獨產出週報時，核對期間、事實、格式及必填欄位後交付。合併任務中，週報缺件時先交付已驗證的進度 MD 與 Excel。補件後接續原稿，按來源核對同一事項的狀態與日期。若進度有誤，改正並重驗兩份進度文件，再交付更正版與正式週報。若只需修正週報，沿用已交付且仍有效的進度文件。詳見 [週報規則](../agents/weekly-report.md) 與 [專案進度更新流程](../agents/project-progress.md#更新流程)。
