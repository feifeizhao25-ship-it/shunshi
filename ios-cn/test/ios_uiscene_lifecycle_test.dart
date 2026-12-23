import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const sceneManifestKeys = <String>[
    'UIApplicationSceneManifest',
    'UIApplicationSupportsMultipleScenes',
    'UIWindowSceneSessionRoleApplication',
    'FlutterSceneDelegate',
    'UISceneStoryboardFile',
  ];

  test('release and debug Info.plists adopt the Flutter UIScene lifecycle', () {
    for (final path in <String>[
      'ios/Runner/Info.plist',
      'ios/Runner/Info-Debug.plist',
    ]) {
      final plist = File(path).readAsStringSync();
      for (final key in sceneManifestKeys) {
        expect(plist.contains(key), isTrue, reason: '$path missing $key');
      }
      expect(
        RegExp(
          r'<key>UIApplicationSupportsMultipleScenes</key>\s*<false/>',
        ).hasMatch(plist),
        isTrue,
        reason: '$path must disable multiple scenes',
      );
      expect(
        RegExp(
          r'<key>UISceneDelegateClassName</key>\s*<string>FlutterSceneDelegate</string>',
        ).hasMatch(plist),
        isTrue,
        reason: '$path must use FlutterSceneDelegate',
      );
      expect(
        RegExp(
          r'<key>UISceneStoryboardFile</key>\s*<string>Main</string>',
        ).hasMatch(plist),
        isTrue,
        reason: '$path must keep Main storyboard',
      );
    }
  });

  test('AppDelegate registers plugins once via implicit Flutter engine', () {
    final source = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(source.contains('FlutterImplicitEngineDelegate'), isTrue);
    expect(source.contains('didInitializeImplicitFlutterEngine'), isTrue);
    expect(
      source.contains(
        'GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)',
      ),
      isTrue,
    );
    expect(
      source.contains('GeneratedPluginRegistrant.register(with: self)'),
      isFalse,
    );
  });

  test('iOS deployment target is 15.0 for Xcode 27', () {
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(project.contains('IPHONEOS_DEPLOYMENT_TARGET = 13.0;'), isFalse);
    expect(
      'IPHONEOS_DEPLOYMENT_TARGET = 15.0;'.allMatches(project).length,
      greaterThanOrEqualTo(3),
    );

    final podfile = File('ios/Podfile').readAsStringSync();
    expect(podfile.contains("platform :ios, '15.0'"), isTrue);
    expect(podfile.contains("IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'"), isTrue);

    final appFramework = File(
      'ios/Flutter/AppFrameworkInfo.plist',
    ).readAsStringSync();
    expect(
      RegExp(
        r'<key>MinimumOSVersion</key>\s*<string>15.0</string>',
      ).hasMatch(appFramework),
      isTrue,
    );
  });
}
