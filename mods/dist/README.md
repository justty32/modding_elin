# mods/dist/ — 交付成品

`tools/build.sh <mod> --dist` 產出的**帶版本 zip**，加一份 `*.SOURCE.md`
記錄來源與打包時間。這裡的東西是要拿去安裝／散布的，**保證與當時的源碼一致**。

與 `mods/build/` 的差別：`build/` 是開發迴圈的暫存產物，隨時被覆蓋、
不保證與源碼同步，已 gitignore。

## 安裝方式

解壓到 `<Elin 安裝目錄>/Package/`，遊戲重開即生效
（`willActivate` 預設 true，不必手動 enable）。

## 正式發佈

Steam Workshop 走**遊戲內** Mod Viewer → Publish，不是這裡的 zip。
這裡的 zip 是給手動安裝、或交給別的 agent／機器用的。

## 目前有的

（尚無。`elin-selftest` 是工具鏈自測夾具，永遠不進這裡。）
