# CodeMagic CI/CD Setup Qo'llanmasi

## 📋 Maqsad
Flutter appni **iOS, Android va Web** platformalarda **avtomatik build va deploy** qilish.

---

## 🚀 1-QADAM: CodeMagic'ga ro'yxatdan o'tish

1. [codemagic.io](https://codemagic.io) ga kiring
2. GitHub akkaunt bilan kirish
3. Repositoriyani ulang

---

## 🔧 2-QADAM: iOS Sertifikatlarini Tayyorlash

### A) Apple Developer Account-ga kiring
1. [developer.apple.com](https://developer.apple.com) ga kiring
2. Certificates-ga o'ting

### B) Provisioning Profile yaratish
```
Certificates > Provisioning Profiles > Create New
- Select: iOS App Development (iOS o'qish uchun)
- App ID: com.restoran.app
- Devices: Tepadagi barcha iOS cihozlar
- Download .mobileprovision faylini saqlang
```

### C) Code Signing Certificate yaratish
```
Certificates > Create New > Choose: Apple Development
Download: .cer va .p8 fayllari
```

---

## 📁 3-QADAM: Repository-ga codemagic.yaml qo'shish

**Fayl already yaratildi:** `codemagic.yaml`

### Faylni o'rgatish
```bash
cd "C:\Users\asilb\OneDrive\Desktop\rabot sity"
git add codemagic.yaml
git commit -m "Add CodeMagic CI/CD configuration"
git push
```

---

## 🔐 4-QADAM: Encrypted Secrets ni Setup qilish

CodeMagic dashboard-da:

1. **Settings** → **Encrypted variables** o'ting
2. Quyidagi variables qo'shing:

| Variable | Value |
|----------|-------|
| `PROVISIONING_PROFILE_UUID` | (Apple Developer-dan) |
| `APP_STORE_CONNECT_ISSUER_ID` | (App Store Connect) |
| `APP_STORE_CONNECT_KEY_IDENTIFIER` | (Generated key) |
| `APP_STORE_CONNECT_PRIVATE_KEY` | (Private key content) |
| `TEAM_ID` | (Apple Team ID) |

**Qanday olish:**
```
Apple Developer Account → Account Settings → Team ID: G123ABCDE
App Store Connect → Users & Access → Keys → Create New
Issuer ID va Key Identifier ko'chib oling
Private Key ni download qiling
```

---

## 📱 5-QADAM: Xcode Setup

Flutter projectda Xcode configuration tekshirish:

```bash
cd "C:\Users\asilb\OneDrive\Desktop\rabot sity\restoran_app"

# iOS podfile o'rgatish
cd ios
pod install
cd ..

# Xcode projectni ochish va manual check qilish
# (Windows-da Flutter CLI-ni ishlating):
flutter build ios --no-codesign
```

---

## 🔄 6-QADAM: Workflow ni tekshirish

### CodeMagic dashboard-da:
1. **Builds** o'ting
2. **Start New Build** bosing
3. Workflow tanlang: **iOS Build & Deploy**
4. **Build** bosing

### Monitor:
```
Logs → Real-time build progress ko'ring
```

---

## ✅ 7-QADAM: Test qilish

**Small test build:**
```bash
# Local-da test build
flutter build ios --release --no-codesign

# Success = ✓ CodeMagic cloud build ham ishga tushar
```

---

## 🎯 codemagic.yaml File Structure

```yaml
workflows:              # Build workflows
  ios-build:            # iOS uchun workflow
    name: iOS Build & Deploy
    instance_type: mac_mini_m2  # Apple Silicon
    
    environment:        # Build muhit
      ios_signing:      # Signing certificates
      vars:             # Environment variables
      xcode: 15.0       # Xcode version
      
    scripts:            # Build scriptlari
      - name: Set up Flutter
      - name: Build Flutter iOS app
      - name: Set up code signing
      - name: Build and sign iOS app
      - name: Archive iOS app
      - name: Export IPA
      
    artifacts:          # Chiqargan fayllar
      - build/ios/ipa/*.ipa
      
    publishing:         # Publish qilish (App Store)
      app_store_connect:
        auth: integration
        submit_to_testflight: true
        
  android-build:        # Android uchun workflow
  web-build:            # Web uchun workflow

trigger:                # Trigger rules
  events:               # Git events (push, PR)
  branch:               # Branch filtreri
    include:
      - main
      - develop
```

---

## 🔄 Build Process Flow

```
1. Code Push (main branch-ga)
   ↓
2. CodeMagic webhook trigger
   ↓
3. macOS VM ishga tusha (mac_mini_m2)
   ↓
4. Flutter setup
   ↓
5. iOS build (xcodebuild)
   ↓
6. Code signing (certificates)
   ↓
7. Archive (xcarchive yaratish)
   ↓
8. Export IPA
   ↓
9. App Store Connect-ga upload (TestFlight)
   ↓
10. ✅ Build complete
```

---

## 🐛 Common Issues & Fixes

| Issue | Yechim |
|-------|--------|
| "No provisioning profile found" | Apple Developer-da profile yarating va CodeMagic encrypted variables-ga qo'shing |
| "Code signing error" | Certificates-ni tekshiring, xcodebuild verbosity-ni ko'paytiring |
| "Pod install failed" | `flutter clean`, `cd ios && rm -rf Pods Podfile.lock && pod install` |
| "Xcode version mismatch" | codemagic.yaml-dagi `xcode:` version-ni tekshiring |
| "Build timeout (60 min)" | Flutter build-ni optimize qiling yoki `max_build_duration` oshiring |

---

## 📊 Build Monitoring

CodeMagic dashboard-da:
- **Real-time logs** → Build progress
- **Artifacts** → Download IPA/APK
- **Notifications** → Slack/Email alerts
- **History** → Previous builds

---

## 🚀 Production Deployment Steps

### Step 1: TestFlight-ga deploy
```yaml
publishing:
  app_store_connect:
    submit_to_testflight: true
    submit_to_app_store: false  # Hozircha OFF
```

### Step 2: Internal testing
- TestFlight-da beta testers qo'shing
- Bugs tekshiring

### Step 3: App Store-ga submit
```yaml
publishing:
  app_store_connect:
    submit_to_app_store: true  # ON qiling
```

---

## 📝 pubspec.yaml Requirements

Ensure quyidagilar mavjud:

```yaml
name: restoran_app
description: Restaurant management app
version: 1.0.0+1

environment:
  sdk: ">=3.0.0 <4.0.0"

dependencies:
  flutter:
    sdk: flutter
  provider: ^6.0.0
  http: ^1.1.0
  shared_preferences: ^2.2.0
  intl: ^0.19.0

flutter:
  uses-material-design: true
```

---

## 🔗 Useful Links

| Link | Qo'llaniladigan joy |
|------|---------------------|
| [CodeMagic Docs](https://docs.codemagic.io) | Official documentation |
| [Flutter iOS Build](https://flutter.dev/docs/deployment/ios) | Flutter iOS build guide |
| [App Store Connect](https://appstoreconnect.apple.com) | TestFlight & App Store |
| [Apple Developer](https://developer.apple.com) | Certificates & profiles |

---

## ✨ Next Steps

1. ✅ codemagic.yaml faylini Git-ga push qiling
2. ✅ CodeMagic-da repository-ni connect qiling
3. ✅ Encrypted variables-ni setup qiling
4. ✅ First build-ni run qiling (manual)
5. ✅ Success log-larni tekshiring
6. ✅ TestFlight-da testing qiling
7. ✅ App Store-ga submit qiling

---

## 📞 Support

CodeMagic support: [support.codemagic.io](https://support.codemagic.io)

```
Agar xatolikka duch kelsangiz:
1. Build logs-ni okuyshni boshlang (top to bottom)
2. GitHub issues-ni tekshiring
3. CodeMagic docs-ni qidiring
4. Support-ga murojaat qiling
```

---

**Status**: ✅ Ready for iOS CI/CD automation
