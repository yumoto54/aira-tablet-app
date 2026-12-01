# タブレットアプリの配布(Firebase App Distribution)

## 1. 署名鍵(最初に1回だけ。PCで作る)
```
keytool -genkey -v -keystore C:\dev\keys\expoai-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias expoai
```
- パスワードは自分で決めて、パスワード管理ツールに保管する。**鍵とパスワードを失うと、同じアプリの更新ができなくなる。**
- keystore は USB など2か所にバックアップする。git・チャットには絶対に入れない。
- `android\key.properties` を作る(gitignore 済み):
```
storeFile=C:/dev/keys/expoai-release.jks
storePassword=(作ったパスワード)
keyAlias=expoai
keyPassword=(作ったパスワード)
```

## 2. Firebase の準備(ブラウザ)
1. https://console.firebase.google.com でプロジェクトを作る(Googleアナリティクスは不要)。
2. Android アプリを追加。パッケージ名は `jp.co.ideanetwork.expoai`。
3. 「リリースとモニタリング」→ App Distribution → 開始。テスターのグループ `testers` を作り、メールを追加。
4. アプリID(`1:…:android:…`)を控える。

## 3. 配布
```
npm i -g firebase-tools
firebase login
cd C:\dev\marion-tablet
.\tools\distribute.ps1 -AppId "1:…:android:…" -Group testers -Notes "説明"
```
テスターに招待メールが届き、タブレットでアプリ(Firebase App Tester)から入れられる。

## 4. 版を上げる
`pubspec.yaml` の `version: 1.0.0+1` の `+` 以降を、配布のたびに1つ上げる。

## メモ
- 旧デモ機のアプリ(com.example.aira_tablet_app)とは別アプリとして入る。上書きされない。
- 署名なし(key.properties なし)だと debug 署名になる。配布前に必ず鍵を作る。
