import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../app_config.dart';

/// 画面に出す「よくある質問」のボタン。タップすると、そのFAQの答え(用意した音声)で答える。
class QuickQuestion {
  const QuickQuestion({required this.faqId, required this.labels});

  final String faqId;

  /// 言語のタグ(例: ja-JP)ごとのボタンの文字。
  final Map<String, String> labels;

  /// その言語の文字。無ければ英語、それも無ければ最初の文字。
  String labelFor(String tag) => labels[tag] ?? labels['en-US'] ?? (labels.values.isEmpty ? '' : labels.values.first);

  Map<String, dynamic> toJson() => {'faqId': faqId, 'labels': labels};

  static List<QuickQuestion> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final out = <QuickQuestion>[];
    for (final q in raw) {
      if (q is! Map) continue;
      final id = q['faqId'];
      final l = q['labels'];
      if (id is! String || id.isEmpty || l is! Map) continue;
      final labels = <String, String>{};
      l.forEach((k, v) {
        if (k is String && v is String && v.trim().isNotEmpty) labels[k] = v.trim();
      });
      if (labels.isEmpty) continue;
      out.add(QuickQuestion(faqId: id, labels: labels));
      if (out.length >= 8) break;
    }
    return out;
  }
}

/// 呼び込みの言葉(言語のタグごと)を読む。形がおかしいものは捨てる。
Map<String, List<String>> attractFrom(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, List<String>>{};
  raw.forEach((k, v) {
    if (k is! String || v is! List) return;
    final lines = v.whereType<String>().map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (lines.isNotEmpty) out[k] = lines;
  });
  return out;
}

/// 起動時にサーバーから受け取る、このタブレットの設定。
/// 端末が「起動コード」で登録されていないとき(従来のビルド)は、ビルド時の指定(dart-define)から作る。
class RuntimeConfig {
  const RuntimeConfig({
    required this.tenantId,
    required this.displayName,
    required this.brand,
    required this.avatarStyle,
    required this.sensorEnabled,
    required this.gameEnabled,
    required this.locales,
    this.attract = const {},
    this.quickQuestions = const [],
  });

  final String tenantId;
  final String displayName;
  final String brand;
  final String avatarStyle;
  final bool sensorEnabled;
  final bool gameEnabled;

  /// 使う言語のタグ(例: en-US, ja-JP, es-US, ms-MY)。
  final List<String> locales;

  /// 管理画面で決めた呼び込みの言葉(言語のタグごと)。空なら、アプリに入っている言葉を使う。
  final Map<String, List<String>> attract;

  /// 管理画面で決めた質問ボタン。空ならボタンを出さない。
  final List<QuickQuestion> quickQuestions;

  /// 従来どおり、ビルド時の指定から作る。
  factory RuntimeConfig.fromBuild() {
    return RuntimeConfig(
      tenantId: kTenantId,
      displayName: '',
      brand: kBrand,
      avatarStyle: kAvatarStyle,
      sensorEnabled: kSensorEnabled,
      gameEnabled: kGameEnabled,
      // 従来: マリオンのデモはスペイン語を出さない
      locales: kBrand == 'marion'
          ? const ['en-US', 'ja-JP', 'ms-MY']
          : const ['en-US', 'ja-JP', 'es-US', 'ms-MY'],
    );
  }

  factory RuntimeConfig.fromJson(Map<String, dynamic> j) {
    final loc = j['locales'];
    return RuntimeConfig(
      tenantId: (j['tenantId'] as String?) ?? '',
      displayName: (j['displayName'] as String?) ?? '',
      brand: (j['brand'] as String?) ?? '',
      avatarStyle: (j['avatarStyle'] as String?) ?? 'photo',
      sensorEnabled: j['sensorEnabled'] == true,
      gameEnabled: j['gameEnabled'] == true,
      locales: loc is List
          ? loc.whereType<String>().toList()
          : const ['en-US', 'ja-JP', 'es-US', 'ms-MY'],
      attract: attractFrom(j['attract']),
      quickQuestions: QuickQuestion.listFrom(j['quickQuestions']),
    );
  }

  /// 呼び込みの言葉と質問ボタンだけを、サーバーの値に入れ替えたもの(従来のビルド用)。
  RuntimeConfig withBooth(Map<String, dynamic> j) {
    return RuntimeConfig(
      tenantId: tenantId,
      displayName: displayName,
      brand: brand,
      avatarStyle: avatarStyle,
      sensorEnabled: sensorEnabled,
      gameEnabled: gameEnabled,
      locales: locales,
      attract: attractFrom(j['attract']),
      quickQuestions: QuickQuestion.listFrom(j['quickQuestions']),
    );
  }

  Map<String, dynamic> toJson() => {
        'tenantId': tenantId,
        'displayName': displayName,
        'brand': brand,
        'avatarStyle': avatarStyle,
        'sensorEnabled': sensorEnabled,
        'gameEnabled': gameEnabled,
        'locales': locales,
        'attract': attract,
        'quickQuestions': quickQuestions.map((q) => q.toJson()).toList(),
      };

  /// この言語を使ってよいか。サーバー設定の言語が空(想定外)のときは、すべて許す。
  bool allowsLocaleTag(String tag) => locales.isEmpty || locales.contains(tag);
}

/// 起動コードの入力結果。
enum ActivationOutcome { ok, invalidCode, inactive, rateLimited, network, server }

/// サーバーとの通信の認証を一手に引き受ける。
///
/// - 起動コードで登録済み(端末トークンあり): /api/d/... に x-device-token で入る。
///   テナントはトークンで決まる(アプリ側でテナントIDを名乗らない)。
/// - 未登録で、ビルドに functionキーが入っている(従来のビルド): 従来どおり /api/... に functionキーで入る。
/// - 未登録で、functionキーも無い: 起動コードの入力画面を出す。
class ApiSession {
  ApiSession._();
  static final ApiSession instance = ApiSession._();

  static const String _placeholderKey = 'PASTE_HOST_KEY_HERE';
  static const bool _hasLegacyKey = kApiFunctionKey != _placeholderKey;

  /// テスト用: --dart-define=FORCE_ACTIVATION=true で、従来の鍵があっても起動コードを求める。
  static const bool _forceActivation = bool.fromEnvironment('FORCE_ACTIVATION');

  String? _token;
  String? _deviceId;
  RuntimeConfig config = RuntimeConfig.fromBuild();

  bool get provisioned => _token != null;

  /// サーバーに断られている理由。null なら問題なし。
  /// 'device_revoked'(この端末が停止された) / 'contract_inactive'(契約・クライアントが停止中)。
  final ValueNotifier<String?> blocked = ValueNotifier<String?>(null);

  /// 登録の状態が変わるたびに増える(画面を作り直すための合図)。
  final ValueNotifier<int> epoch = ValueNotifier<int>(0);

  /// サーバーの応答から、停止状態を更新する。登録済みの端末だけが対象。
  void noteResponse(int status, List<int> bodyBytes) {
    if (!provisioned) return;
    if (status == 200) {
      blocked.value = null;
      return;
    }
    if (status != 401 && status != 403) return;
    var err = '';
    try {
      final j = jsonDecode(utf8.decode(bodyBytes));
      if (j is Map && j['error'] is String) err = j['error'] as String;
    } catch (_) {}
    blocked.value = (err == 'contract_inactive' || err == 'tenant_disabled')
        ? 'contract_inactive'
        : 'device_revoked';
  }

  /// 会話などが失敗したときに呼ぶ。停止されていないか、軽い通信で確かめる。
  Future<void> checkStatus() async {
    if (!provisioned) return;
    try {
      final res = await http
          .get(uri('/api/config'), headers: headers(json: false))
          .timeout(const Duration(seconds: 4));
      noteResponse(res.statusCode, res.bodyBytes);
    } catch (_) {
      // 通信できないときは、通信の警告のほうが出る
    }
  }

  /// 起動コードの入力が必要か。
  bool get needsActivation => !provisioned && (!_hasLegacyKey || _forceActivation);

  /// サーバーが発行した端末ID。従来のビルドでは、ビルド時の DEVICE_ID。
  String get deviceId => _deviceId ?? kDeviceId;

  /// 例: path='/api/chat' → 登録済みなら '/api/d/chat'
  Uri uri(String path) {
    final p = provisioned ? path.replaceFirst('/api/', '/api/d/') : path;
    return Uri.parse('$kApiBaseUrl$p');
  }

  /// 音声パックなど、パスの前半(/api か /api/d)だけが要る場所用。
  String get apiPrefix => provisioned ? '/api/d' : '/api';

  Map<String, String> headers({bool json = true}) {
    return {
      if (json) 'Content-Type': 'application/json',
      if (provisioned)
        'x-device-token': _token!
      else ...{
        'x-functions-key': kApiFunctionKey,
        if (kTenantId.isNotEmpty) 'x-tenant-id': kTenantId,
      },
    };
  }

  Future<File?> _file() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}/device_session.json');
    } catch (_) {
      return null;
    }
  }

  /// 起動時に1度呼ぶ。保存済みの登録情報を読み、サーバーの最新の設定を(短い時間だけ)取りに行く。
  Future<void> load() async {
    try {
      final f = await _file();
      if (f != null && await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final t = j['deviceToken'];
        final d = j['deviceId'];
        if (t is String && t.isNotEmpty && d is String) {
          _token = t;
          _deviceId = d;
          final c = j['config'];
          if (c is Map<String, dynamic>) config = RuntimeConfig.fromJson(c);
        }
      }
    } catch (_) {
      // 読めなければ、未登録として扱う
    }
    if (provisioned) {
      await refreshConfig();
    } else if (_hasLegacyKey) {
      await refreshBooth();
    }
  }

  /// 従来のビルド(functionキーで入る端末)用: 呼び込みの言葉と質問ボタンだけをサーバーから受け取る。
  /// 通信できない・古いサーバーのときは、アプリに入っている言葉のまま動く。
  Future<void> refreshBooth() async {
    if (provisioned || !_hasLegacyKey) return;
    try {
      final res = await http
          .get(uri('/api/config'), headers: headers(json: false))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      final c = j is Map<String, dynamic> ? j['config'] : null;
      if (c is Map<String, dynamic>) config = config.withBooth(c);
    } catch (_) {
      // アプリに入っている言葉で続ける
    }
  }

  Future<void> _save() async {
    final f = await _file();
    if (f == null || _token == null) return;
    await f.writeAsString(jsonEncode({
      'deviceToken': _token,
      'deviceId': _deviceId,
      'config': config.toJson(),
    }));
  }

  /// サーバーの最新の設定を取り込む。通信できないときは、保存済みの設定のまま動く。
  Future<void> refreshConfig() async {
    if (!provisioned) return;
    try {
      final res = await http
          .get(uri('/api/config'), headers: headers(json: false))
          .timeout(const Duration(seconds: 4));
      noteResponse(res.statusCode, res.bodyBytes);
      if (res.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final c = j['config'];
      if (c is Map<String, dynamic>) {
        config = RuntimeConfig.fromJson(c);
        await _save();
      }
    } catch (_) {
      // 保存済みの設定で続ける
    }
  }

  /// 起動コードで、この端末を登録する。
  Future<ActivationOutcome> activate(String code) async {
    try {
      final res = await http
          .post(
            Uri.parse('$kApiBaseUrl/api/device/activate'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'code': code.trim(), 'appVersion': kAppVersion}),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final token = j['deviceToken'];
        final id = j['deviceId'];
        final c = j['config'];
        if (token is! String || id is! String || c is! Map<String, dynamic>) {
          return ActivationOutcome.server;
        }
        _token = token;
        _deviceId = id;
        config = RuntimeConfig.fromJson(c);
        await _save();
        return ActivationOutcome.ok;
      }
      if (res.statusCode == 400) return ActivationOutcome.invalidCode;
      if (res.statusCode == 403) return ActivationOutcome.inactive;
      if (res.statusCode == 429) return ActivationOutcome.rateLimited;
      return ActivationOutcome.server;
    } catch (_) {
      return ActivationOutcome.network;
    }
  }

  /// 登録を消す(設定画面などから)。次の起動で、起動コードの入力に戻る。
  Future<void> clear() async {
    _token = null;
    _deviceId = null;
    config = RuntimeConfig.fromBuild();
    blocked.value = null;
    final f = await _file();
    if (f != null && await f.exists()) await f.delete();
    epoch.value++;
  }
}
