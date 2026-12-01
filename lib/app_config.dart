// kApiFunctionKey (Azure Functionsの認証キー) は秘密情報なので、
// gitには含めない api_secrets.dart の方に書く。
// このファイルを初めて開く人は api_secrets.example.dart をコピーして
// api_secrets.dart を作り、実際のキーを入れてください。
export 'api_secrets.dart';

/// このタブレットの名前。ダッシュボードの「タブレットの稼働状況」に出る。
/// ビルド時に指定する: flutter run --release -d <端末ID> --dart-define=DEVICE_ID=tablet-3
/// 指定し忘れると、複数台が同じ名前になって区別できなくなるので必ず指定すること。
const String kDeviceId =
    String.fromEnvironment('DEVICE_ID', defaultValue: 'tablet-unknown');

/// ダッシュボードに表示するアプリの版。配布スクリプト(tools/distribute.ps1)が、
/// pubspec.yaml の version(例: 1.0.0+3)を --dart-define=APP_VERSION= で渡す。
/// 指定なしのビルドでは、下の既定値になる。
const String kAppVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.4.1');

/// サーバーに新しい音声パックが無いか確認する間隔(会話中でないときだけ確認する)。
const Duration kVoicePackSyncInterval = Duration(minutes: 30);

/// 稼働状況を送る間隔。
const Duration kHeartbeatInterval = Duration(seconds: 60);

/// バックエンド(freedom-ramen-avatar-backend)のベースURL。
///
/// Azure Functions (freedom-ramen-aira-backend) にデプロイ済みのものを指す。
/// 会場PCの有無に関係なく動くよう、ローカルPCのLAN IPではなくこのURLを使う。
const String kApiBaseUrl =
    'https://freedom-ramen-aira-backend-dvhgffckgfffebes.westus3-01.azurewebsites.net';

/// アバターの絵柄。'photo'(実写風・既定)、'anime'(アニメ風)、
/// 'male'(男性・実写風)、'male_anime'(男性・アニメ風。ハギワラ用)。
/// 画面の切り替えボタンは、女性は photo⇔anime、男性は male⇔male_anime を行き来する。
/// ビルド時に指定する: flutter run --release -d <端末ID> --dart-define=AVATAR_STYLE=anime
/// 指定しなければ従来どおり実写風になる。
/// どのクライアント(テナント)として動かすか。ビルド時に --dart-define=TENANT_ID=hagiwara のように指定する。
/// 未指定(空)なら、サーバー側で従来どおりフリーダムラーメンとして扱われる。
const String kTenantId = String.fromEnvironment('TENANT_ID');

const String kAvatarStyle =
    String.fromEnvironment('AVATAR_STYLE', defaultValue: 'photo');

/// 絵柄名から、画像フォルダを返す。
String avatarAssetDirFor(String style) => switch (style) {
      'anime' => 'assets/avatar_anime',
      'male' => 'assets/avatar_male',
      'male_anime' => 'assets/avatar_male_anime',
      _ => 'assets/avatar',
    };

/// 切り替えボタンを押したときの、次の絵柄。同じ人物の写真風⇔アニメ風を行き来する。
String toggledAvatarStyle(String style) => switch (style) {
      'anime' => 'photo',
      'male' => 'male_anime',
      'male_anime' => 'male',
      _ => 'anime',
    };

/// 現在の絵柄がアニメ風か(ボタンの説明文に使う)。
bool isAnimeAvatarStyle(String style) => style == 'anime' || style == 'male_anime';

String get kAvatarAssetDir => avatarAssetDirFor(kAvatarStyle);

/// スロットゲーム(来場者向けのクーポン抽選)の導線を出すか。
/// ビルド時に指定する: --dart-define=GAME_ENABLED=true
/// サーバー側のテナント設定(管理画面の「スロットゲーム」)も有効になっている必要がある。
const bool kGameEnabled = bool.fromEnvironment('GAME_ENABLED');

/// 表示するブランド。'marion' のとき、呼び込みをマリオンクレープ用にする。
/// 既定(未指定)は従来のフリーダムラーメン。ビルド時に --dart-define=BRAND=marion
const String kBrand = String.fromEnvironment('BRAND');

/// 人数センサー(AIカメラ)の「近づいた」を受けて、AIRAから声をかけるか。
/// ビルド時に指定する: --dart-define=SENSOR_ENABLED=true
const bool kSensorEnabled = bool.fromEnvironment('SENSOR_ENABLED');

/// 同じ場所での声かけの最小間隔(秒)。しつこくならないよう、最初は長めにしている。
const int kGreetCooldownSeconds = int.fromEnvironment('GREET_COOLDOWN_SECONDS', defaultValue: 60);
