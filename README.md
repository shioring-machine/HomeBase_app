# HomeBase

iBeacon と端末の「伏せ置き」を組み合わせて集中時間を計測する Android アプリです。

## 主な機能

- **集中時間の計測**：登録した iBeacon の近くにいて、端末を伏せて置いている間を集中時間として記録します。
- **履歴とコイン**：集中セッションの履歴、今日・直近7日間の集計を表示し、集中1分につき1コインを付与します。
- **アバター**：その日の気分を回答すると、アバターの表情や動きが変わります。
- **LINE 通知の表示**：登録した LINE グループの新着通知をホーム画面に表示します。

## 動作環境

- Android 端末（Bluetooth Low Energy 対応）
- iOS などほかのプラットフォームには対応していません。

## インストール

1. [Releases](../../releases) から最新の `app-release.apk` をダウンロードします。
2. 端末の設定で、ダウンロードに使ったアプリ（ブラウザなど）に「不明なアプリのインストール」を許可します。
3. ダウンロードした APK を開いてインストールします。

### 署名の確認（任意）

公式の APK は、次の証明書で署名されています。

```
SHA-256: 39825f78dd4a6039ebb4ebe8c86b283d5b20c790a882fc0058d6fdb8191823a6
```

Android SDK の `apksigner` で確認できます。表示された値が上と一致しない APK はインストールしないでください。

```sh
apksigner verify --print-certs app-release.apk
```

## 必要な権限

| 権限 | 用途 |
|---|---|
| 付近のデバイス（Bluetooth スキャン・接続） | iBeacon の検出と在圏判定 |
| 位置情報（Android 11 以前） | 古い Android で BLE スキャンを行うために OS が要求するため |
| 通知へのアクセス | LINE の新着通知を読み取り、ホーム画面に表示するため |

## プライバシー

- このアプリはインターネット通信の権限を持たず、データを端末の外に送信しません。
- 端末内に保存するのは、登録した iBeacon の識別情報、集中セッションの履歴とコイン、LINE グループ名（候補と登録中のもの）だけです。
- LINE の通知は LINE アプリ（`jp.naver.line.android`）のものだけを対象とし、メッセージ本文は保存しません。

## ソースからビルドする

[Flutter](https://docs.flutter.dev/get-started/install) を用意したうえで、次を実行します。

```sh
flutter pub get
flutter build apk --release
```

`android/key.properties` がない場合、リリースビルドはデバッグ鍵で署名されます。

### リリース署名（配布する人向け）

1. 署名鍵を作成します（鍵とパスワードは安全な場所に保管し、リポジトリには含めません）。

   ```sh
   keytool -genkey -v -keystore <保存先>/homebase-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias homebase
   ```

2. `android/key.properties` を作成します（`.gitignore` で除外済み）。

   ```properties
   storePassword=<キーストアのパスワード>
   keyPassword=<鍵のパスワード>
   keyAlias=homebase
   storeFile=<保存先>/homebase-release.jks
   ```

3. `flutter build apk --release` を実行すると、`build/app/outputs/flutter-apk/app-release.apk` が作成されます。
