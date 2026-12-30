# 車輛回報（Flutter 雙平台版）

由原本的 Android 原生版（`VehicleFormApp`）改寫成 Flutter，一份程式碼可同時编出 Android APK 和 iOS IPA。

## 功能

- 廠區（大崎車哨 / 日月紅哨 / 欣達哨 / 亞東哨）、班別（日班 / 夜班）、日期（夜班自動顯示前一天）
- 車單數、車種與數量表格、編號、合計自動加總
- 新增一列 / 減一列（最後一列有資料時先確認，至少保留一列）
- 輸入後自動存檔（SharedPreferences），重新開啟會還原
- 按「儲存」：儲存資料並匯出整張表格（含畫面卷動看不到的列）成 JPG
  - **Android**：寫入 `Download/車輛回報/車輛回報_日期_時間.jpg`，失敗時改開分享面板
  - **iOS**：開啟分享面板，選「儲存影像」到相簿或「儲存到檔案」

## 與原 Android 版的差異

- 沒有移植「車輛回報資料夾」桌面捷徑（Android 限定小工具）；iOS 版也不會有。
- 匯出圖用 Canvas 重畫，排版盡量對齊原版，但可能有幾 px 差異。
- iOS 沒有 Download 目錄，所以改用系統分享面板匯出。

## 建置

### Android APK（本機或任何有 Android SDK 的電腦）

```bash
flutter pub get
flutter build apk --release
```

### iOS IPA

需要 macOS + Xcode，或使用 GitHub Actions：

```bash
flutter pub get
flutter build ios --release --no-codesign
mkdir -p Payload
cp -R build/ios/iphoneos/Runner.app Payload/
zip -qry vehicle-report-unsigned.ipa Payload
```

`.github/workflows/build.yml` 已設定好，推上 GitHub 後在 Actions 頁面手動執行 `build-apk-and-ipa`，即可下載 APK 與未簽名的 IPA。

### 安裝到 iPhone

未簽名 IPA 要自行簽名：

- 免費 Apple ID + Sideloadly / AltStore：可安裝，但每 7 天要重新簽名
- 付費 Apple Developer Program（約 US$99/年）：可用 TestFlight 或長期簽名

## 測試

```bash
flutter analyze   # 0 error
flutter test      # 1 test passed
```
