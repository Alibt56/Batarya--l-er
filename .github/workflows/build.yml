name: Build Google Play Release v8

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          channel: 'stable'

      - name: Android Altyapisi, AdMob, Billing ve Imza Kurulumu
        run: |
          flutter create --org com.alibt --project-name donanimpro --platforms android .
          MANIFEST="android/app/src/main/AndroidManifest.xml"
          sed -i '/<application/i \    <uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="com.android.vending.BILLING"/>\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"/>' $MANIFEST
          sed -i 's/android:label="donanimpro"/android:label="Donanım \&amp; Batarya Pro"/g' $MANIFEST
          sed -i '/<\/application>/i \        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="ca-app-pub-9131432932452934~5114633715"/>' $MANIFEST

          keytool -genkey -v -keystore android/app/release-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias donanimkey -storepass 123456 -keypass 123456 -dname "CN=Ali Bato, OU=Dev, O=DonanimPro, L=Istanbul, S=Istanbul, C=TR"

          cat << 'EOF' > android/key.properties
          storePassword=123456
          keyPassword=123456
          keyAlias=donanimkey
          storeFile=release-keystore.jks
          EOF

          GRADLE_FILE="android/app/build.gradle.kts"
          if [ ! -f "$GRADLE_FILE" ]; then GRADLE_FILE="android/app/build.gradle"; fi
          sed -i 's/signingConfig = signingConfigs.getByName("debug")/signingConfig = signingConfigs.create("release") { storeFile = file("release-keystore.jks"); storePassword = "123456"; keyAlias = "donanimkey"; keyPassword = "123456" }/g' $GRADLE_FILE || true
          sed -i 's/signingConfig signingConfigs.debug/signingConfigs { release { storeFile file("release-keystore.jks"); storePassword "123456"; keyAlias "donanimkey"; keyPassword "123456" } } buildTypes { release { signingConfig signingConfigs.release } }/g' $GRADLE_FILE || true

          rm -rf android/app/src/main/res/mipmap-*
          mkdir -p android/app/src/main/res/mipmap-anydpi-v26 android/app/src/main/res/drawable

          cat << 'EOF' > android/app/src/main/res/drawable/ic_bg.xml
          <vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
            <path android:fillColor="#111317" android:pathData="M0,0h108v108h-108z"/>
          </vector>
          EOF

          cat << 'EOF' > android/app/src/main/res/drawable/ic_fg.xml
          <vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
            <path android:fillColor="#FFFFFF" android:pathData="M41,24h14v4h4c3.3,0 6,2.7 6,6v22h-4V34c0,-1.1 -0.9,-2 -2,-2H37c-1.1,0 -2,0.9 -2,2v40c0,1.1 0.9,2 2,2h20v4H37c-3.3,0 -6,-2.7 -6,-6V34c0,-3.3 2.7,-6 6,-6h4V24z"/>
            <path android:fillColor="#2EE573" android:pathData="M38,36h20v11H38zM38,50h20v11H38zM38,64h17v10H38z"/>
            <path android:fillColor="#FFFFFF" android:pathData="M68,42c-3.3,0 -6,2.7 -6,6v16.5c-2.4,1.8 -4,4.7 -4,8c0,5.5 4.5,10 10,10s10,-4.5 10,-10c0,-3.3 -1.6,-6.2 -4,-8V48C74,44.7 71.3,42 68,42z"/>
            <path android:fillColor="#FF3B30" android:pathData="M68,46c-1.1,0 -2,0.9 -2,2v18.2c-2.3,0.9 -4,3.1 -4,5.8c0,3.3 2.7,6 6,6s6,-2.7 6,-6c0,-2.7 -1.7,-4.9 -4,-5.8V48C70,46.9 69.1,46 68,46z"/>
            <path android:fillColor="#FFFFFF" android:pathData="M78,48h7v2.5h-7zM78,54h5v2.5h-5zM78,60h7v2.5h-7z"/>
          </vector>
          EOF

          cat << 'EOF' > android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml
          <adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
            <background android:drawable="@drawable/ic_bg"/>
            <foreground android:drawable="@drawable/ic_fg"/>
          </adaptive-icon>
          EOF
          cp android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml

      - name: Release APK ve Google Play AAB Derle
        run: |
          flutter pub get
          flutter build apk --release
          flutter build appbundle --release

      - name: 1 - Play Store AAB Yukle
        uses: actions/upload-artifact@v4
        with:
          name: 1-play-store-aab
          path: build/app/outputs/bundle/release/app-release.aab

      - name: 2 - Test APK Yukle
        uses: actions/upload-artifact@v4
        with:
          name: 2-test-apk
          path: build/app/outputs/flutter-apk/app-release.apk

      - name: 3 - Imza Anahtari Keystore Yukle
        uses: actions/upload-artifact@v4
        with:
          name: 3-imza-anahtari-keystore
          path: android/app/release-keystore.jks
