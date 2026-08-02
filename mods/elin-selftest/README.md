# Elin Modkit Selftest

`justty32.elin.selftest`｜Elin mod。

## 這個 mod 做什麼

（一句話）

## 開發迴圈

```bash
tools/lint.sh   selftest     # 秒級：package.xml + C# 編譯檢查
tools/deploy.sh selftest     # 佈署到遊戲的 Package/
tools/verify.sh selftest     # 無頭啟動，確認真的被載入
```

遊戲已經在跑的話，改完 `.cs` 直接在遊戲內主控台打 `cs.recompile` 熱重載，不用重開。
