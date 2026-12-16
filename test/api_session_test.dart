import 'package:aira_tablet_app/runtime/api_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('未登録(従来のビルド)は、/api/... に functionキーで入る', () {
    final s = ApiSession.instance;
    expect(s.provisioned, isFalse);
    expect(s.uri('/api/chat').path, '/api/chat');
    expect(s.apiPrefix, '/api');
    final h = s.headers();
    expect(h['x-functions-key'], isNotNull);
    expect(h.containsKey('x-device-token'), isFalse);
    expect(h['Content-Type'], 'application/json');
    expect(s.headers(json: false).containsKey('Content-Type'), isFalse);
  });

  test('サーバーの設定を読み、言語の可否を判定する', () {
    final c = RuntimeConfig.fromJson({
      'tenantId': 'marion',
      'displayName': 'Marion',
      'brand': 'marion',
      'avatarStyle': 'anime',
      'sensorEnabled': true,
      'gameEnabled': true,
      'locales': ['en-US', 'ja-JP', 'ms-MY'],
    });
    expect(c.brand, 'marion');
    expect(c.sensorEnabled, isTrue);
    expect(c.allowsLocaleTag('ms-MY'), isTrue);
    expect(c.allowsLocaleTag('es-US'), isFalse);
    final again = RuntimeConfig.fromJson(c.toJson());
    expect(again.locales, c.locales);
    expect(again.avatarStyle, 'anime');
  });

  test('設定が欠けていても、安全な既定値になる', () {
    final c = RuntimeConfig.fromJson(<String, dynamic>{});
    expect(c.avatarStyle, 'photo');
    expect(c.gameEnabled, isFalse);
    expect(c.allowsLocaleTag('en-US'), isTrue);
  });

  test('未登録の端末は、サーバーの拒否を「停止」として扱わない', () {
    final s = ApiSession.instance;
    s.noteResponse(403, '{"error":"device_revoked"}'.codeUnits);
    expect(s.blocked.value, isNull);
  });

  test('呼び込みの言葉と質問ボタンを読み、形のおかしいものは捨てる', () {
    final c = RuntimeConfig.fromJson({
      'tenantId': 'acme',
      'attract': {
        'ja-JP': ['ようこそ!', '  ', 3],
        'en-US': 'not a list',
      },
      'quickQuestions': [
        {'faqId': 'price', 'labels': {'ja-JP': '値段は?', 'en-US': 'Price?'}},
        {'faqId': '', 'labels': {'en-US': 'x'}},
        {'faqId': 'nolabel', 'labels': {}},
      ],
    });
    expect(c.attract['ja-JP'], ['ようこそ!']);
    expect(c.attract.containsKey('en-US'), isFalse);
    expect(c.quickQuestions.length, 1);
    expect(c.quickQuestions.first.labelFor('ja-JP'), '値段は?');
    expect(c.quickQuestions.first.labelFor('ms-MY'), 'Price?');
    final again = RuntimeConfig.fromJson(c.toJson());
    expect(again.quickQuestions.first.faqId, 'price');
    expect(again.attract['ja-JP'], ['ようこそ!']);
  });

  test('従来のビルドは、呼び込みの言葉と質問ボタンだけを入れ替える', () {
    final c = RuntimeConfig.fromBuild().withBooth({
      'tenantId': 'other',
      'attract': {'en-US': ['Welcome!']},
      'quickQuestions': [
        {'faqId': 'hours', 'labels': {'en-US': 'Opening hours?'}},
      ],
    });
    expect(c.tenantId, RuntimeConfig.fromBuild().tenantId);
    expect(c.attract['en-US'], ['Welcome!']);
    expect(c.quickQuestions.single.faqId, 'hours');
    expect(RuntimeConfig.fromJson(<String, dynamic>{}).quickQuestions, isEmpty);
  });
}
