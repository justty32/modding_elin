# vendor/ — 唯讀第三方素材

**這裡的東西一律唯讀。** 三個項目都是 symlink，寫下去會改到別的 repo 或遊戲安裝本體。

| symlink | 指向 | 是什麼 |
|---|---|---|
| `game/` | `~/.local/share/Steam/steamapps/common/Elin/` | **遊戲安裝本體**。要看組件（`Elin_Data/Managed/*.dll`）、官方 ModdingKit 源碼（`Package/_ModdingKit/Source/`）、內建 package 的資料結構都在這 |
| `elin-decompiled/` | `~/repo/pas/projects/elin-decompiled/` | **反編譯的 C# 原始碼**（約 22.5 萬行）。查任何遊戲行為的權威來源 |
| `elin-docs/` | `~/repo/pas/projects/elin-docs/` | 官方 Modding Wiki（Elin.Docs）的 VitePress 站原始碼 |

## 查東西的順序

1. **要知道某個行為怎麼實作** → `vendor/elin-decompiled/Elin/` grep 型別或方法名
2. **要知道 mod 機制怎麼運作** → `vendor/game/Package/_ModdingKit/Source/ModdingKit/`
   （官方 ModdingKit 的**未混淆**源碼，比反編譯的可讀）
3. **要知道官方建議怎麼做** → `vendor/elin-docs/articles/`
4. **要知道資料表欄位** → `vendor/game/Package/_Elona/Data/Source/`

引用時一律附 `檔案:行號`。`docs/analysis/` 是早期分析，**不是權威**，只當索引用。

## 換機器要重新指

三個都是 symlink，fresh clone 後要重新建立。步驟見
[workflows/dev-env.md](../wf/workflows/dev-env.md)「Fresh clone 後要補什麼」。
