import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'hand_drawn_avatar.dart';

/// アプリの外観で使う共通カラー（くすみブルー系）。
/// 色味を変えたいときは、ここの値だけを変更すればよい。
class AppColors {
  AppColors._();

  /// メインのくすみブルー（AppBar・吹き出しの枠・アイコンなど）。
  static const Color dustyBlue = Color(0xFF5A7896);

  /// 明るめのくすみブルー（カードの枠線など）。
  static const Color dustyBlueLight = Color(0xFF8DA4BB);

  /// 画面の背景色（ごく薄いくすみブルー）。
  static const Color background = Color(0xFFE8EDF2);
}

/// ボタンタップ時の効果音を再生するための静的ユーティリティクラス。
class AppSound {
  AppSound._();

  static final AudioPlayer _player = AudioPlayer();

  /// タップ効果音（assets の sounds/tap.mp3）を音量0.65で再生する。
  /// 再生中の音は先に停止し、失敗時はログ出力のみ行う。
  static Future<void> playTap() async {
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/tap.mp3'), volume: 0.65);
    } catch (error, stackTrace) {
      debugPrint('Button sound playback failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  /// 効果音再生に使う AudioPlayer を破棄する。
  static Future<void> dispose() async {
    await _player.dispose();
  }
}

/// アプリのエントリーポイント。Flutter バインディングを初期化し HomebaseApp を起動する。
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HomebaseApp());
}

/// アプリ全体のルートウィジェット。MaterialApp を構成し MascotScreen をホームに設定する。
class HomebaseApp extends StatelessWidget {
  const HomebaseApp({super.key});

  /// 緑系シードカラーのテーマで MaterialApp を構築して返す。
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Homebase App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
      ),
      home: const MascotScreen(),
    );
  }
}

/// アバターと会話し、気分の回答に応じてアバターが反応する画面。
class AvatarInteractionScreen extends StatefulWidget {
  const AvatarInteractionScreen({super.key});

  /// この画面の State（_AvatarInteractionScreenState）を生成する。
  @override
  State<AvatarInteractionScreen> createState() {
    return _AvatarInteractionScreenState();
  }
}

/// アバター画面の状態を管理する State。ジャンプ・まばたき・メッセージ表示を制御する。
class _AvatarInteractionScreenState extends State<AvatarInteractionScreen> {
  // 前回の回答を引き継いで表示する（ホーム画面のアバターと共通の状態）
  AvatarMood _currentMood = currentAvatarMood.value;
  bool _isJumping = false;
  bool _isEyeClosed = false;
  String _message = 'こんにちは！今日の気分はどう？';

  Timer? _blinkTimer;
  Timer? _jumpTimer;
  Timer? _eyeTimer;

  /// State 初期化時に呼ばれ、自動まばたきタイマーを開始する。
  @override
  void initState() {
    super.initState();
    _startAutoBlink();
  }

  /// 画面破棄時にまばたき・ジャンプ・目のタイマーをすべてキャンセルする。
  @override
  void dispose() {
    _blinkTimer?.cancel();
    _jumpTimer?.cancel();
    _eyeTimer?.cancel();
    super.dispose();
  }

  /// 4秒ごとに150ミリ秒だけ目を閉じる自動まばたきタイマーを開始する。
  void _startAutoBlink() {
    _blinkTimer?.cancel();

    _blinkTimer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
      if (!mounted || _isEyeClosed) {
        return;
      }

      setState(() {
        _isEyeClosed = true;
      });

      _eyeTimer?.cancel();
      _eyeTimer = Timer(const Duration(milliseconds: 150), () {
        if (!mounted) {
          return;
        }

        setState(() {
          _isEyeClosed = false;
        });
      });
    });
  }

  /// 気分ボタン押下時に呼ばれ、効果音を鳴らして回答種別に応じたメッセージを表示し、
  /// アバターをジャンプさせて一定時間目を閉じる（笑顔）演出を行う。
  void _onAnswerSelected(String answer) {
    unawaited(AppSound.playTap());

    _jumpTimer?.cancel();
    _eyeTimer?.cancel();

    switch (answer) {
      case 'veryHappy':
        setState(() {
          _currentMood = parseAvatarMood(answer);
          currentAvatarMood.value = _currentMood;
          _message = 'わーい！とっても嬉しいね！';
          _isEyeClosed = true;
          _isJumping = true;
        });

        _jumpTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isJumping = false;
          });
        });

        _eyeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isEyeClosed = false;
          });
        });

      case 'calm':
        setState(() {
          _currentMood = parseAvatarMood(answer);
          currentAvatarMood.value = _currentMood;
          _message = 'のんびり過ごすのも大切だね！';
          _isEyeClosed = true;
          _isJumping = true;
        });

        _jumpTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isJumping = false;
          });
        });

        _eyeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isEyeClosed = false;
          });
        });

      case 'normal':
        setState(() {
          _currentMood = parseAvatarMood(answer);
          currentAvatarMood.value = _currentMood;
          _message = 'いつもどおりが一番だね！';
          _isEyeClosed = true;
          _isJumping = true;
        });

        _jumpTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isJumping = false;
          });
        });

        _eyeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isEyeClosed = false;
          });
        });

      case 'aLittleBlue':
        setState(() {
          _currentMood = parseAvatarMood(answer);
          currentAvatarMood.value = _currentMood;
          _message = 'そんな日もあるよ。ゆっくりいこうね。';
          _isEyeClosed = true;
          _isJumping = true;
        });

        _jumpTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isJumping = false;
          });
        });

        _eyeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isEyeClosed = false;
          });
        });

      case 'notWell':
        setState(() {
          _currentMood = parseAvatarMood(answer);
          currentAvatarMood.value = _currentMood;
          _message = '無理しないで、今日はゆっくり休もうね。';
          _isEyeClosed = true;
          _isJumping = true;
        });

        _jumpTimer = Timer(const Duration(milliseconds: 250), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isJumping = false;
          });
        });

        _eyeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted) {
            return;
          }

          setState(() {
            _isEyeClosed = false;
          });
        });

      default:
        debugPrint('Unknown answer type: $answer');
    }
  }

  /// アバター画像・吹き出しメッセージ・気分回答ボタン群からなる画面を構築する。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('マイアバター'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 20),
              SizedBox(
                height: 280,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    transform: Matrix4.translationValues(
                      0,
                      _isJumping ? -25.0 : 0.0,
                      0,
                    ),
                    child: HandDrawnAvatar(
                      mood: _currentMood,
                      size: 240,
                      assetPrefix: 'assets/images/',
                    ),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    _message,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        _onAnswerSelected('veryHappy');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orangeAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'とっても元気！（ジャンプ＆笑顔）',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        _onAnswerSelected('calm');
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'のんびりしてるよ',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        _onAnswerSelected('normal');
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('普通', style: TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        _onAnswerSelected('aLittleBlue');
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blueGrey.shade700,
                        side: BorderSide(color: Colors.blueGrey.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        '少しブルー',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        _onAnswerSelected('notWell');
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.indigo.shade700,
                        side: BorderSide(color: Colors.indigo.shade200),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('元気ない', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// BLE ビーコン（iBeacon）の識別情報（UUID/major/minor）と受信情報を保持するモデル。
class BeaconInfo {
  const BeaconInfo({
    required this.uuid,
    required this.major,
    required this.minor,
    this.rssi,
    this.txPower,
    this.lastSeenEpochMillis,
  });

  final String uuid;
  final int major;
  final int minor;
  final int? rssi;
  final int? txPower;
  final int? lastSeenEpochMillis;

  /// UUID（小文字化）・major・minor を連結したビーコンの一意キーを返す。
  String get key => '${uuid.toLowerCase()}:$major:$minor';

  /// 表示用に短縮した UUID（先頭8文字…末尾4文字）を返す。13文字以下ならそのまま返す。
  String get shortUuid {
    if (uuid.length <= 13) {
      return uuid;
    }
    return '${uuid.substring(0, 8)}…${uuid.substring(uuid.length - 4)}';
  }

  /// RSSI・送信出力・最終検出時刻を差し替えた新しい BeaconInfo を返す。
  BeaconInfo copyWith({int? rssi, int? txPower, int? lastSeenEpochMillis}) {
    return BeaconInfo(
      uuid: uuid,
      major: major,
      minor: minor,
      rssi: rssi ?? this.rssi,
      txPower: txPower ?? this.txPower,
      lastSeenEpochMillis: lastSeenEpochMillis ?? this.lastSeenEpochMillis,
    );
  }

  /// ネイティブから受け取った Map を BeaconInfo に変換する。
  /// UUID が空、または major/minor が 0〜65535 の範囲外なら null を返す。
  static BeaconInfo? fromMap(Map<dynamic, dynamic> map) {
    final String uuid = map['uuid']?.toString().trim().toLowerCase() ?? '';
    final int? major = _toInt(map['major']);
    final int? minor = _toInt(map['minor']);

    if (uuid.isEmpty ||
        major == null ||
        minor == null ||
        major < 0 ||
        major > 65535 ||
        minor < 0 ||
        minor > 65535) {
      return null;
    }

    return BeaconInfo(
      uuid: uuid,
      major: major,
      minor: minor,
      rssi: _toInt(map['rssi']),
      txPower: _toInt(map['txPower']),
      lastSeenEpochMillis: _toInt(map['lastSeenEpochMillis']),
    );
  }

  /// dynamic 値を int に変換する。変換できない場合は null を返す。
  static int? _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '');
  }

  /// UUID → major → minor の順で2つのビーコンを比較する（ソート用）。
  static int compare(BeaconInfo left, BeaconInfo right) {
    final int uuidComparison = left.uuid.compareTo(right.uuid);
    if (uuidComparison != 0) {
      return uuidComparison;
    }

    final int majorComparison = left.major.compareTo(right.major);
    if (majorComparison != 0) {
      return majorComparison;
    }

    return left.minor.compareTo(right.minor);
  }

  /// ビーコンのキーが一致すれば等しいとみなす等価演算子。
  @override
  bool operator ==(Object other) {
    return other is BeaconInfo && other.key == key;
  }

  /// ビーコンのキーに基づくハッシュコードを返す。
  @override
  int get hashCode => key.hashCode;
}

/// 選択中ビーコンの在室（検出）監視状態を表すモデル。
class BeaconPresenceState {
  const BeaconPresenceState({
    required this.isMonitoring,
    required this.isPresent,
    required this.recentDetectionCount,
    this.latestRssi,
    this.latestTxPower,
    this.lastSeenEpochMillis,
    this.elapsedSinceLastSeenMillis,
    this.selectedBeacon,
  });

  /// 監視停止・不在の初期状態を生成する名前付きコンストラクタ。
  const BeaconPresenceState.initial()
    : isMonitoring = false,
      isPresent = false,
      recentDetectionCount = 0,
      latestRssi = null,
      latestTxPower = null,
      lastSeenEpochMillis = null,
      elapsedSinceLastSeenMillis = null,
      selectedBeacon = null;

  final bool isMonitoring;
  final bool isPresent;
  final int recentDetectionCount;
  final int? latestRssi;
  final int? latestTxPower;
  final int? lastSeenEpochMillis;
  final int? elapsedSinceLastSeenMillis;
  final BeaconInfo? selectedBeacon;

  /// 指定したフィールドを差し替えた新しい状態を返す。clear* フラグが true の項目は null にする。
  BeaconPresenceState copyWith({
    bool? isMonitoring,
    bool? isPresent,
    int? recentDetectionCount,
    int? latestRssi,
    int? latestTxPower,
    int? lastSeenEpochMillis,
    int? elapsedSinceLastSeenMillis,
    BeaconInfo? selectedBeacon,
    bool clearLatestRssi = false,
    bool clearLatestTxPower = false,
    bool clearLastSeenEpochMillis = false,
    bool clearElapsedSinceLastSeenMillis = false,
    bool clearSelectedBeacon = false,
  }) {
    return BeaconPresenceState(
      isMonitoring: isMonitoring ?? this.isMonitoring,
      isPresent: isPresent ?? this.isPresent,
      recentDetectionCount: recentDetectionCount ?? this.recentDetectionCount,
      latestRssi: clearLatestRssi ? null : latestRssi ?? this.latestRssi,
      latestTxPower: clearLatestTxPower
          ? null
          : latestTxPower ?? this.latestTxPower,
      lastSeenEpochMillis: clearLastSeenEpochMillis
          ? null
          : lastSeenEpochMillis ?? this.lastSeenEpochMillis,
      elapsedSinceLastSeenMillis: clearElapsedSinceLastSeenMillis
          ? null
          : elapsedSinceLastSeenMillis ?? this.elapsedSinceLastSeenMillis,
      selectedBeacon: clearSelectedBeacon
          ? null
          : selectedBeacon ?? this.selectedBeacon,
    );
  }

  /// ネイティブから受け取った Map を BeaconPresenceState に変換する。
  static BeaconPresenceState fromMap(Map<dynamic, dynamic> map) {
    final dynamic selectedBeaconValue = map['selectedBeacon'];

    BeaconInfo? selectedBeacon;
    if (selectedBeaconValue is Map) {
      selectedBeacon = BeaconInfo.fromMap(selectedBeaconValue);
    }

    return BeaconPresenceState(
      isMonitoring: map['isMonitoring'] == true,
      isPresent: map['isPresent'] == true,
      recentDetectionCount: _toInt(map['recentDetectionCount']) ?? 0,
      latestRssi: _toInt(map['latestRssi']),
      latestTxPower: _toInt(map['latestTxPower']),
      lastSeenEpochMillis: _toInt(map['lastSeenEpochMillis']),
      elapsedSinceLastSeenMillis: _toInt(map['elapsedSinceLastSeenMillis']),
      selectedBeacon: selectedBeacon,
    );
  }

  /// dynamic 値を int に変換する。変換できない場合は null を返す。
  static int? _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '');
  }
}

/// 重力センサーによる端末の向き（伏せ置き判定）の監視状態を表すモデル。
class DeviceOrientationState {
  const DeviceOrientationState({
    required this.isMonitoring,
    required this.sensorAvailable,
    required this.isGravityValid,
    required this.isFaceDownCandidate,
    required this.isFaceDownConfirmed,
    required this.faceDownEntryScore,
    required this.faceDownExitScore,
    this.sensorName,
    this.sensorVendor,
    this.x,
    this.y,
    this.z,
    this.magnitude,
    this.faceDownScore,
    this.candidateSinceElapsedRealtime,
    this.confirmedSinceElapsedRealtime,
    this.exitCandidateSinceElapsedRealtime,
    this.invalidGravitySinceElapsedRealtime,
    this.elapsedFaceDownMillis,
    this.accuracy,
    this.observedElapsedRealtime,
  });

  /// 監視停止・センサー無効で、伏せ置き判定のしきい値を既定値にした初期状態を生成する。
  const DeviceOrientationState.initial()
    : isMonitoring = false,
      sensorAvailable = false,
      isGravityValid = false,
      isFaceDownCandidate = false,
      isFaceDownConfirmed = false,
      faceDownEntryScore = 0.75,
      faceDownExitScore = 0.65,
      sensorName = null,
      sensorVendor = null,
      x = null,
      y = null,
      z = null,
      magnitude = null,
      faceDownScore = null,
      candidateSinceElapsedRealtime = null,
      confirmedSinceElapsedRealtime = null,
      exitCandidateSinceElapsedRealtime = null,
      invalidGravitySinceElapsedRealtime = null,
      elapsedFaceDownMillis = null,
      accuracy = null,
      observedElapsedRealtime = null;

  final bool isMonitoring;
  final bool sensorAvailable;
  final bool isGravityValid;
  final bool isFaceDownCandidate;
  final bool isFaceDownConfirmed;
  final double faceDownEntryScore;
  final double faceDownExitScore;
  final String? sensorName;
  final String? sensorVendor;
  final double? x;
  final double? y;
  final double? z;
  final double? magnitude;
  final double? faceDownScore;
  final int? candidateSinceElapsedRealtime;
  final int? confirmedSinceElapsedRealtime;
  final int? exitCandidateSinceElapsedRealtime;
  final int? invalidGravitySinceElapsedRealtime;
  final int? elapsedFaceDownMillis;
  final int? accuracy;
  final int? observedElapsedRealtime;

  /// 伏せ置き候補になってからの経過ミリ秒を返す（不明なら null）。
  int? get candidateElapsedMillis =>
      _elapsedSince(candidateSinceElapsedRealtime);

  /// 伏せ置き解除候補になってからの経過ミリ秒を返す（不明なら null）。
  int? get exitCandidateElapsedMillis =>
      _elapsedSince(exitCandidateSinceElapsedRealtime);

  /// 重力値が無効になってからの経過ミリ秒を返す（不明なら null）。
  int? get invalidGravityElapsedMillis =>
      _elapsedSince(invalidGravitySinceElapsedRealtime);

  /// 観測時刻 observedElapsedRealtime と指定時刻との差（0以上）を返す。どちらかが null なら null。
  int? _elapsedSince(int? since) {
    final int? now = observedElapsedRealtime;
    if (since == null || now == null) return null;
    return (now - since).clamp(0, 1 << 62);
  }

  /// ネイティブから受け取った Map を DeviceOrientationState に変換する。
  static DeviceOrientationState fromMap(Map<dynamic, dynamic> map) {
    return DeviceOrientationState(
      isMonitoring: map['isMonitoring'] == true,
      sensorAvailable: map['sensorAvailable'] == true,
      isGravityValid: map['isGravityValid'] == true,
      isFaceDownCandidate: map['isFaceDownCandidate'] == true,
      isFaceDownConfirmed: map['isFaceDownConfirmed'] == true,
      faceDownEntryScore: _toDouble(map['faceDownEntryScore']) ?? 0.75,
      faceDownExitScore: _toDouble(map['faceDownExitScore']) ?? 0.65,
      sensorName: _toNullableString(map['sensorName']),
      sensorVendor: _toNullableString(map['sensorVendor']),
      x: _toDouble(map['x']),
      y: _toDouble(map['y']),
      z: _toDouble(map['z']),
      magnitude: _toDouble(map['magnitude']),
      faceDownScore: _toDouble(map['faceDownScore']),
      candidateSinceElapsedRealtime: _toInt(
        map['candidateSinceElapsedRealtime'],
      ),
      confirmedSinceElapsedRealtime: _toInt(
        map['confirmedSinceElapsedRealtime'],
      ),
      exitCandidateSinceElapsedRealtime: _toInt(
        map['exitCandidateSinceElapsedRealtime'],
      ),
      invalidGravitySinceElapsedRealtime: _toInt(
        map['invalidGravitySinceElapsedRealtime'],
      ),
      elapsedFaceDownMillis: _toInt(map['elapsedFaceDownMillis']),
      accuracy: _toInt(map['accuracy']),
      observedElapsedRealtime: _toInt(map['observedElapsedRealtime']),
    );
  }

  /// dynamic 値を double に変換する。変換できない場合は null を返す。
  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  /// dynamic 値を int に変換する。変換できない場合は null を返す。
  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  /// 値を文字列化して前後空白を除去し、空なら null を返す。
  static String? _toNullableString(dynamic value) {
    final String normalized = value?.toString().trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }
}

/// 集中モード（ビーコン在室かつ端末伏せ置き）の現在状態を表すモデル。
class FocusState {
  const FocusState({
    required this.isFocusActive,
    required this.isBeaconPresent,
    required this.isFaceDownConfirmed,
    required this.isBeaconMonitoringActive,
    required this.isOrientationMonitoringActive,
    this.focusStartedElapsedRealtime,
    this.focusStartedEpochMillis,
    this.currentFocusDurationMillis,
    this.lastFocusEndedElapsedRealtime,
    this.lastFocusEndedEpochMillis,
    this.lastFocusDurationMillis,
    this.lastEndReason,
    this.transition = 'NONE',
    this.stateChanged = false,
  });

  /// 集中していない初期状態を生成する名前付きコンストラクタ。
  const FocusState.initial()
    : isFocusActive = false,
      isBeaconPresent = false,
      isFaceDownConfirmed = false,
      isBeaconMonitoringActive = false,
      isOrientationMonitoringActive = false,
      focusStartedElapsedRealtime = null,
      focusStartedEpochMillis = null,
      currentFocusDurationMillis = null,
      lastFocusEndedElapsedRealtime = null,
      lastFocusEndedEpochMillis = null,
      lastFocusDurationMillis = null,
      lastEndReason = null,
      transition = 'NONE',
      stateChanged = false;

  final bool isFocusActive;
  final bool isBeaconPresent;
  final bool isFaceDownConfirmed;
  final bool isBeaconMonitoringActive;
  final bool isOrientationMonitoringActive;
  final int? focusStartedElapsedRealtime;
  final int? focusStartedEpochMillis;
  final int? currentFocusDurationMillis;
  final int? lastFocusEndedElapsedRealtime;
  final int? lastFocusEndedEpochMillis;
  final int? lastFocusDurationMillis;
  final String? lastEndReason;
  final String transition;
  final bool stateChanged;

  /// 直前の集中終了理由コードを日本語表示用の文字列に変換して返す。
  String? get localizedLastEndReason {
    switch (lastEndReason) {
      case 'BEACON_EXITED':
        return 'ビーコン圏外';
      case 'DEVICE_PICKED_UP':
        return '端末を持ち上げた';
      case 'MONITORING_STOPPED':
        return '監視を停止した';
      default:
        return lastEndReason;
    }
  }

  /// ネイティブから受け取った Map を FocusState に変換する。
  static FocusState fromMap(Map<dynamic, dynamic> map) {
    return FocusState(
      isFocusActive: map['isFocusActive'] == true,
      isBeaconPresent: map['isBeaconPresent'] == true,
      isFaceDownConfirmed: map['isFaceDownConfirmed'] == true,
      isBeaconMonitoringActive: map['isBeaconMonitoringActive'] == true,
      isOrientationMonitoringActive:
          map['isOrientationMonitoringActive'] == true,
      focusStartedElapsedRealtime: _toInt(map['focusStartedElapsedRealtime']),
      focusStartedEpochMillis: _toInt(map['focusStartedEpochMillis']),
      currentFocusDurationMillis: _toInt(map['currentFocusDurationMillis']),
      lastFocusEndedElapsedRealtime: _toInt(
        map['lastFocusEndedElapsedRealtime'],
      ),
      lastFocusEndedEpochMillis: _toInt(map['lastFocusEndedEpochMillis']),
      lastFocusDurationMillis: _toInt(map['lastFocusDurationMillis']),
      lastEndReason: _toNullableString(map['lastEndReason']),
      transition: map['transition']?.toString() ?? 'NONE',
      stateChanged: map['stateChanged'] == true,
    );
  }

  /// dynamic 値を int に変換する。変換できない場合は null を返す。
  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  /// 値を文字列化して前後空白を除去し、空なら null を返す。
  static String? _toNullableString(dynamic value) {
    final String normalized = value?.toString().trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }
}

/// 1回分の集中セッション履歴（開始・終了・時間・終了理由・状態）を表すモデル。
class FocusSessionRecord {
  const FocusSessionRecord({
    required this.sessionId,
    required this.startedEpochMillis,
    required this.endedEpochMillis,
    required this.durationMillis,
    required this.endReason,
    required this.status,
  });

  final String sessionId;
  final int startedEpochMillis;
  final int endedEpochMillis;
  final int durationMillis;
  final String endReason;
  final String status;

  /// セッションが完了（COMPLETED）しているかを返す。
  bool get isCompleted => status == 'COMPLETED';

  /// セッション状態コードを日本語（完了/中断）に変換して返す。
  String get localizedStatus {
    switch (status) {
      case 'COMPLETED':
        return '完了';
      case 'INTERRUPTED':
        return '中断';
      default:
        return status;
    }
  }

  /// セッション終了理由コードを日本語表示用の文字列に変換して返す。
  String get localizedEndReason {
    switch (endReason) {
      case 'BEACON_EXITED':
        return 'ビーコン圏外';
      case 'DEVICE_PICKED_UP':
        return '端末を持ち上げた';
      case 'MONITORING_STOPPED':
        return '監視を停止した';
      case 'APP_PROCESS_INTERRUPTED':
        return 'アプリ終了により中断';
      default:
        return endReason;
    }
  }

  /// 開始時刻を DateTime で返す。
  DateTime get startedAt =>
      DateTime.fromMillisecondsSinceEpoch(startedEpochMillis);

  /// 終了時刻を DateTime で返す。
  DateTime get endedAt => DateTime.fromMillisecondsSinceEpoch(endedEpochMillis);

  /// ネイティブから受け取った Map を FocusSessionRecord に変換する。
  static FocusSessionRecord fromMap(Map<dynamic, dynamic> map) {
    return FocusSessionRecord(
      sessionId: map['sessionId']?.toString() ?? '',
      startedEpochMillis: _toInt(map['startedEpochMillis']),
      endedEpochMillis: _toInt(map['endedEpochMillis']),
      durationMillis: _toInt(map['durationMillis']),
      endReason: map['endReason']?.toString() ?? '',
      status: map['status']?.toString() ?? '',
    );
  }

  /// dynamic 値を int に変換する。変換できない場合は 0 を返す。
  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// 集中履歴の集計結果（今日の合計時間・完了回数、直近7日の合計時間）を表すモデル。
class FocusHistorySummary {
  const FocusHistorySummary({
    required this.todayDurationMillis,
    required this.todayCompletedCount,
    required this.lastSevenDaysDurationMillis,
  });

  final int todayDurationMillis;
  final int todayCompletedCount;
  final int lastSevenDaysDurationMillis;

  /// 完了済みセッションのみを対象に、今日と直近7日間（今日を含む）の集中時間と
  /// 今日の完了回数をローカル時刻基準で集計するファクトリ。
  factory FocusHistorySummary.calculate({
    required List<FocusSessionRecord> sessions,
    required DateTime now,
  }) {
    final DateTime localNow = now.toLocal();
    final DateTime todayStart = DateTime(
      localNow.year,
      localNow.month,
      localNow.day,
    );
    final DateTime tomorrowStart = todayStart.add(const Duration(days: 1));
    final DateTime sevenDayStart = todayStart.subtract(const Duration(days: 6));

    int todayDurationMillis = 0;
    int todayCompletedCount = 0;
    int lastSevenDaysDurationMillis = 0;

    for (final FocusSessionRecord session in sessions) {
      if (!session.isCompleted) {
        continue;
      }

      final DateTime startedAt = session.startedAt.toLocal();
      final int durationMillis = session.durationMillis < 0
          ? 0
          : session.durationMillis;

      final bool startedToday =
          !startedAt.isBefore(todayStart) && startedAt.isBefore(tomorrowStart);

      if (startedToday) {
        todayDurationMillis += durationMillis;
        todayCompletedCount += 1;
      }

      final bool startedWithinLastSevenDays =
          !startedAt.isBefore(sevenDayStart) &&
          startedAt.isBefore(tomorrowStart);

      if (startedWithinLastSevenDays) {
        lastSevenDaysDurationMillis += durationMillis;
      }
    }

    return FocusHistorySummary(
      todayDurationMillis: todayDurationMillis,
      todayCompletedCount: todayCompletedCount,
      lastSevenDaysDurationMillis: lastSevenDaysDurationMillis,
    );
  }
}

/// ネイティブ（Android）側と MethodChannel/EventChannel で通信するための静的ブリッジクラス。
class NativeBridge {
  static const MethodChannel platform = MethodChannel(
    'homebase__app/notification',
  );

  static const EventChannel notificationEvents = EventChannel(
    'homebase__app/notification_events',
  );

  static const MethodChannel beaconPlatform = MethodChannel(
    'homebase__app/beacon',
  );

  static const EventChannel beaconEvents = EventChannel(
    'homebase__app/beacon_events',
  );

  static final Stream<Map<String, dynamic>> beaconEventStream = beaconEvents
      .receiveBroadcastStream()
      .where((dynamic event) => event is Map)
      .map((dynamic event) {
        return Map<String, dynamic>.from(event as Map);
      })
      .asBroadcastStream();

  static final Stream<Map<String, dynamic>> lineNotificationEvents =
      notificationEvents
          .receiveBroadcastStream()
          .where((dynamic event) => event is Map)
          .map((dynamic event) {
            return Map<String, dynamic>.from(event as Map);
          })
          .asBroadcastStream();

  /// MethodChannel の isNotificationListenerEnabled を呼び、通知アクセスが有効かを返す。
  /// プラグイン未実装やエラー時は false を返す。
  static Future<bool> isNotificationListenerEnabled() async {
    try {
      final bool? enabled = await platform.invokeMethod<bool>(
        'isNotificationListenerEnabled',
      );

      return enabled ?? false;
    } on MissingPluginException catch (error) {
      debugPrint('Notification listener API is unavailable: ${error.message}');
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to check notification access: '
        'code=${error.code}, message=${error.message}',
      );
      return false;
    }
  }

  /// MethodChannel の openNotificationListenerSettings を呼び、通知アクセス設定画面を開く。
  /// 失敗時は例外を再送出する。
  static Future<void> openNotificationListenerSettings() async {
    try {
      await platform.invokeMethod<void>('openNotificationListenerSettings');
    } on MissingPluginException catch (error) {
      debugPrint(
        'Notification listener settings API is unavailable: '
        '${error.message}',
      );
      rethrow;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to open notification access settings: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// MethodChannel の getDetectedLineGroups を呼び、検出済み LINE グループ名を
  /// 空白除去・重複排除・ソートして返す。
  static Future<List<String>> getDetectedLineGroups() async {
    try {
      final List<String>? groups = await platform.invokeListMethod<String>(
        'getDetectedLineGroups',
      );

      final List<String> normalizedGroups =
          groups
              ?.map((String group) => group.trim())
              .where((String group) => group.isNotEmpty)
              .toSet()
              .toList() ??
          <String>[];

      normalizedGroups.sort();
      return normalizedGroups;
    } on MissingPluginException catch (error) {
      debugPrint('Detected LINE groups API is unavailable: ${error.message}');
      return <String>[];
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load detected LINE groups: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// MethodChannel の getSelectedLineGroup を呼び、登録中の LINE グループ名を返す（未登録なら null）。
  static Future<String?> getSelectedLineGroup() async {
    try {
      final String? group = await platform.invokeMethod<String>(
        'getSelectedLineGroup',
      );

      final String normalizedGroup = group?.trim() ?? '';

      if (normalizedGroup.isEmpty) {
        return null;
      }

      return normalizedGroup;
    } on MissingPluginException catch (error) {
      debugPrint('Selected LINE group API is unavailable: ${error.message}');
      return null;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load selected LINE group: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// MethodChannel の setSelectedLineGroup を呼び、指定した LINE グループを登録する。
  /// 保存できたかを返し、空文字なら false を返す。
  static Future<bool> setSelectedLineGroup(String groupName) async {
    final String normalizedGroupName = groupName.trim();

    if (normalizedGroupName.isEmpty) {
      return false;
    }

    try {
      final bool? saved = await platform.invokeMethod<bool>(
        'setSelectedLineGroup',
        <String, String>{'groupName': normalizedGroupName},
      );

      return saved ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'LINE group registration API is unavailable: ${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to register LINE group: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// MethodChannel の clearSelectedLineGroup を呼び、登録中の LINE グループを解除する。
  static Future<void> clearSelectedLineGroup() async {
    try {
      await platform.invokeMethod<void>('clearSelectedLineGroup');
    } on MissingPluginException catch (error) {
      debugPrint('LINE group removal API is unavailable: ${error.message}');
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to remove selected LINE group: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// MethodChannel の clearDetectedLineGroups を呼び、検出済み LINE グループ一覧を消去する。
  static Future<void> clearDetectedLineGroups() async {
    try {
      await platform.invokeMethod<void>('clearDetectedLineGroups');
    } on MissingPluginException catch (error) {
      debugPrint(
        'Detected LINE groups clear API is unavailable: '
        '${error.message}',
      );
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to clear detected LINE groups: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の hasBluetoothScanPermission を呼び、BLE スキャン権限の有無を返す。
  static Future<bool> hasBluetoothScanPermission() async {
    try {
      final bool? granted = await beaconPlatform.invokeMethod<bool>(
        'hasBluetoothScanPermission',
      );
      return granted ?? false;
    } on MissingPluginException catch (error) {
      debugPrint('Bluetooth permission API is unavailable: ${error.message}');
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to check Bluetooth permission: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の requestBluetoothScanPermission を呼び、BLE スキャン権限を要求して結果を返す。
  static Future<bool> requestBluetoothScanPermission() async {
    try {
      final bool? granted = await beaconPlatform.invokeMethod<bool>(
        'requestBluetoothScanPermission',
      );
      return granted ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'Bluetooth permission request API is unavailable: ${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to request Bluetooth permission: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の startBeaconDiscovery を呼び、ビーコン探索を開始して成否を返す。
  static Future<bool> startBeaconDiscovery() async {
    try {
      final bool? started = await beaconPlatform.invokeMethod<bool>(
        'startBeaconDiscovery',
      );
      return started ?? false;
    } on PlatformException {
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の stopBeaconDiscovery を呼び、ビーコン探索を停止する。
  static Future<void> stopBeaconDiscovery() async {
    try {
      await beaconPlatform.invokeMethod<void>('stopBeaconDiscovery');
    } on MissingPluginException catch (error) {
      debugPrint('Beacon discovery stop API is unavailable: ${error.message}');
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to stop beacon discovery: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の isBeaconDiscoveryRunning を呼び、ビーコン探索中かを返す。
  static Future<bool> isBeaconDiscoveryRunning() async {
    try {
      final bool? running = await beaconPlatform.invokeMethod<bool>(
        'isBeaconDiscoveryRunning',
      );
      return running ?? false;
    } on MissingPluginException catch (error) {
      debugPrint('Beacon discovery state API is unavailable: ${error.message}');
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to check beacon discovery state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の getDetectedBeacons を呼び、検出済みビーコン一覧を
  /// BeaconInfo に変換・ソートして返す。
  static Future<List<BeaconInfo>> getDetectedBeacons() async {
    try {
      final List<dynamic>? values = await beaconPlatform
          .invokeListMethod<dynamic>('getDetectedBeacons');

      if (values == null) {
        return <BeaconInfo>[];
      }

      final List<BeaconInfo> beacons = values
          .whereType<Map<dynamic, dynamic>>()
          .map(BeaconInfo.fromMap)
          .whereType<BeaconInfo>()
          .toList();

      beacons.sort(BeaconInfo.compare);
      return beacons;
    } on MissingPluginException catch (error) {
      debugPrint('Detected beacon API is unavailable: ${error.message}');
      return <BeaconInfo>[];
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load detected beacons: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の getSelectedBeacon を呼び、選択中のビーコンを返す（未選択なら null）。
  static Future<BeaconInfo?> getSelectedBeacon() async {
    try {
      final Map<dynamic, dynamic>? value = await beaconPlatform
          .invokeMapMethod<dynamic, dynamic>('getSelectedBeacon');

      if (value == null) {
        return null;
      }

      return BeaconInfo.fromMap(value);
    } on MissingPluginException catch (error) {
      debugPrint('Selected beacon API is unavailable: ${error.message}');
      return null;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load selected beacon: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の setSelectedBeacon を呼び、指定ビーコンを選択状態として保存する。
  static Future<bool> setSelectedBeacon(BeaconInfo beacon) async {
    try {
      final bool? saved = await beaconPlatform.invokeMethod<bool>(
        'setSelectedBeacon',
        <String, Object>{
          'uuid': beacon.uuid,
          'major': beacon.major,
          'minor': beacon.minor,
        },
      );
      return saved ?? false;
    } on PlatformException {
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の clearSelectedBeacon を呼び、ビーコンの選択を解除する。
  static Future<void> clearSelectedBeacon() async {
    try {
      await beaconPlatform.invokeMethod<void>('clearSelectedBeacon');
    } on MissingPluginException catch (error) {
      debugPrint('Selected beacon clear API is unavailable: ${error.message}');
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to clear selected beacon: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の startBeaconPresenceMonitoring を呼び、選択ビーコンの在室監視を開始する。
  static Future<bool> startBeaconPresenceMonitoring() async {
    try {
      final bool? started = await beaconPlatform.invokeMethod<bool>(
        'startBeaconPresenceMonitoring',
      );

      return started ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'Beacon presence monitoring API is unavailable: ${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to start beacon presence monitoring: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の stopBeaconPresenceMonitoring を呼び、在室監視を停止する。
  static Future<void> stopBeaconPresenceMonitoring() async {
    try {
      await beaconPlatform.invokeMethod<void>('stopBeaconPresenceMonitoring');
    } on MissingPluginException catch (error) {
      debugPrint(
        'Beacon presence monitoring stop API is unavailable: '
        '${error.message}',
      );
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to stop beacon presence monitoring: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の isBeaconPresenceMonitoring を呼び、在室監視中かを返す。
  static Future<bool> isBeaconPresenceMonitoring() async {
    try {
      final bool? monitoring = await beaconPlatform.invokeMethod<bool>(
        'isBeaconPresenceMonitoring',
      );

      return monitoring ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'Beacon presence monitoring state API is unavailable: '
        '${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load beacon presence monitoring state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の getBeaconPresenceState を呼び、在室監視状態を返す。
  /// 取得できない場合は初期状態を返す。
  static Future<BeaconPresenceState> getBeaconPresenceState() async {
    try {
      final Map<dynamic, dynamic>? value = await beaconPlatform
          .invokeMapMethod<dynamic, dynamic>('getBeaconPresenceState');

      if (value == null) {
        return const BeaconPresenceState.initial();
      }

      return BeaconPresenceState.fromMap(value);
    } on MissingPluginException catch (error) {
      debugPrint('Beacon presence state API is unavailable: ${error.message}');
      return const BeaconPresenceState.initial();
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load beacon presence state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// ビーコン用 MethodChannel の clearDetectedBeacons を呼び、検出済みビーコン一覧を消去する。
  static Future<void> clearDetectedBeacons() async {
    try {
      await beaconPlatform.invokeMethod<void>('clearDetectedBeacons');
    } on MissingPluginException catch (error) {
      debugPrint('Detected beacon clear API is unavailable: ${error.message}');
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to clear detected beacons: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  static const MethodChannel orientationPlatform = MethodChannel(
    'homebase__app/device_orientation',
  );

  static const EventChannel orientationEvents = EventChannel(
    'homebase__app/device_orientation_events',
  );

  static final Stream<Map<String, dynamic>> orientationEventStream =
      orientationEvents
          .receiveBroadcastStream()
          .where((dynamic event) => event is Map)
          .map((dynamic event) {
            return Map<String, dynamic>.from(event as Map);
          })
          .asBroadcastStream();

  static const MethodChannel focusPlatform = MethodChannel(
    'homebase__app/focus',
  );

  static const EventChannel focusEvents = EventChannel(
    'homebase__app/focus_events',
  );

  static final Stream<Map<String, dynamic>> focusEventStream = focusEvents
      .receiveBroadcastStream()
      .where((dynamic event) => event is Map)
      .map((dynamic event) => Map<String, dynamic>.from(event as Map))
      .asBroadcastStream();

  /// 集中用 MethodChannel の getFocusState を呼び、現在の集中状態を返す（取得不可なら初期状態）。
  static Future<FocusState> getFocusState() async {
    try {
      final Map<dynamic, dynamic>? value = await focusPlatform
          .invokeMapMethod<dynamic, dynamic>('getFocusState');
      if (value == null) return const FocusState.initial();
      return FocusState.fromMap(value);
    } on MissingPluginException catch (error) {
      debugPrint('Focus state API is unavailable: ${error.message}');
      return const FocusState.initial();
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load focus state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 集中用 MethodChannel の getFocusSessionHistory を呼び、集中セッション履歴の一覧を返す。
  static Future<List<FocusSessionRecord>> getFocusSessionHistory() async {
    try {
      final List<dynamic>? value = await focusPlatform
          .invokeMethod<List<dynamic>>('getFocusSessionHistory');

      if (value == null) {
        return <FocusSessionRecord>[];
      }

      return value
          .whereType<Map<dynamic, dynamic>>()
          .map(FocusSessionRecord.fromMap)
          .toList(growable: false);
    } on MissingPluginException catch (error) {
      debugPrint('Focus session history API is unavailable: ${error.message}');
      return <FocusSessionRecord>[];
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load focus session history: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 集中用 MethodChannel の getFocusCoinBalance を呼び、保有フォーカスコイン数を返す（取得不可なら0）。
  static Future<int> getFocusCoinBalance() async {
    try {
      final int? balance = await focusPlatform.invokeMethod<int>(
        'getFocusCoinBalance',
      );

      return balance ?? 0;
    } on MissingPluginException catch (error) {
      debugPrint('Focus coin balance API is unavailable: ${error.message}');
      return 0;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load focus coin balance: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 集中用 MethodChannel の clearFocusSessionHistory を呼び、集中セッション履歴を消去する。
  static Future<void> clearFocusSessionHistory() async {
    try {
      await focusPlatform.invokeMethod<void>('clearFocusSessionHistory');
    } on MissingPluginException catch (error) {
      debugPrint(
        'Focus session history clear API is unavailable: ${error.message}',
      );
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to clear focus session history: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 向き検知用 MethodChannel の isGravitySensorAvailable を呼び、重力センサーが使えるかを返す。
  static Future<bool> isGravitySensorAvailable() async {
    try {
      final bool? available = await orientationPlatform.invokeMethod<bool>(
        'isGravitySensorAvailable',
      );

      return available ?? false;
    } on MissingPluginException catch (error) {
      debugPrint('Gravity sensor API is unavailable: ${error.message}');
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to check gravity sensor availability: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 向き検知用 MethodChannel の startDeviceOrientationMonitoring を呼び、端末の向き監視を開始して成否を返す。
  static Future<bool> startDeviceOrientationMonitoring() async {
    try {
      final bool? started = await orientationPlatform.invokeMethod<bool>(
        'startDeviceOrientationMonitoring',
      );

      return started ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'Device orientation monitoring API is unavailable: '
        '${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to start device orientation monitoring: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 向き検知用 MethodChannel の stopDeviceOrientationMonitoring を呼び、端末の向き監視を停止する。
  static Future<void> stopDeviceOrientationMonitoring() async {
    try {
      await orientationPlatform.invokeMethod<void>(
        'stopDeviceOrientationMonitoring',
      );
    } on MissingPluginException catch (error) {
      debugPrint(
        'Device orientation monitoring stop API is unavailable: '
        '${error.message}',
      );
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to stop device orientation monitoring: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 向き検知用 MethodChannel の isDeviceOrientationMonitoring を呼び、向き監視中かを返す。
  static Future<bool> isDeviceOrientationMonitoring() async {
    try {
      final bool? monitoring = await orientationPlatform.invokeMethod<bool>(
        'isDeviceOrientationMonitoring',
      );

      return monitoring ?? false;
    } on MissingPluginException catch (error) {
      debugPrint(
        'Device orientation monitoring state API is unavailable: '
        '${error.message}',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load device orientation monitoring state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }

  /// 向き検知用 MethodChannel の getDeviceOrientationState を呼び、端末の向き状態を返す。
  /// 取得できない場合は初期状態を返す。
  static Future<DeviceOrientationState> getDeviceOrientationState() async {
    try {
      final Map<dynamic, dynamic>? value = await orientationPlatform
          .invokeMapMethod<dynamic, dynamic>('getDeviceOrientationState');

      if (value == null) {
        return const DeviceOrientationState.initial();
      }

      return DeviceOrientationState.fromMap(value);
    } on MissingPluginException catch (error) {
      debugPrint(
        'Device orientation state API is unavailable: '
        '${error.message}',
      );
      return const DeviceOrientationState.initial();
    } on PlatformException catch (error) {
      debugPrint(
        'Failed to load device orientation state: '
        'code=${error.code}, message=${error.message}',
      );
      rethrow;
    }
  }
}

/// 集中セッション履歴・サマリー・保有コインを表示する画面。
class FocusHistoryScreen extends StatefulWidget {
  const FocusHistoryScreen({super.key});

  /// この画面の State（_FocusHistoryScreenState）を生成する。
  @override
  State<FocusHistoryScreen> createState() {
    return _FocusHistoryScreenState();
  }
}

/// 集中履歴画面の状態（履歴一覧・コイン残高・読み込み/消去中フラグ・エラー）を管理する State。
class _FocusHistoryScreenState extends State<FocusHistoryScreen> {
  List<FocusSessionRecord> _sessions = <FocusSessionRecord>[];
  int _coinBalance = 0;
  bool _isLoading = true;
  bool _isClearing = false;
  String? _errorMessage;

  /// State 初期化時に呼ばれ、集中履歴の読み込みを開始する。
  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  /// 集中セッション履歴とコイン残高をネイティブから並行取得して画面に反映する。
  /// 失敗時はエラーメッセージを設定する。
  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final List<dynamic> results = await Future.wait<dynamic>(
        <Future<dynamic>>[
          NativeBridge.getFocusSessionHistory(),
          NativeBridge.getFocusCoinBalance(),
        ],
      );

      final List<FocusSessionRecord> sessions =
          results[0] as List<FocusSessionRecord>;
      final int coinBalance = results[1] as int;

      if (!mounted) {
        return;
      }

      setState(() {
        _sessions = sessions;
        _coinBalance = coinBalance;
        _isLoading = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = error.message?.trim().isNotEmpty == true
            ? error.message!.trim()
            : '履歴を読み込めませんでした。';
      });
    } catch (error) {
      debugPrint('Unexpected focus history load error: $error');

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = '履歴を読み込めませんでした。';
      });
    }
  }

  /// 確認ダイアログを表示し、承認されたら集中履歴をすべて消去してスナックバーで通知する。
  Future<void> _confirmAndClearHistory() async {
    if (_sessions.isEmpty || _isClearing) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('履歴を消去しますか？'),
          content: const Text('保存されている履歴をすべて消去します。この操作は元に戻せません。'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('すべて消去'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isClearing = true;
      _errorMessage = null;
    });

    try {
      await NativeBridge.clearFocusSessionHistory();

      if (!mounted) {
        return;
      }

      setState(() {
        _sessions = <FocusSessionRecord>[];
        _isClearing = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('履歴を消去しました。')));
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isClearing = false;
        _errorMessage = error.message?.trim().isNotEmpty == true
            ? error.message!.trim()
            : '履歴を消去できませんでした。';
      });
    } catch (error) {
      debugPrint('Unexpected focus history clear error: $error');

      if (!mounted) {
        return;
      }

      setState(() {
        _isClearing = false;
        _errorMessage = '履歴を消去できませんでした。';
      });
    }
  }

  /// 日時をローカル時刻の「yyyy/MM/dd HH:mm:ss」形式の文字列に変換する。
  String _formatDateTime(DateTime value) {
    final DateTime local = value.toLocal();
    final String month = local.month.toString().padLeft(2, '0');
    final String day = local.day.toString().padLeft(2, '0');
    final String hour = local.hour.toString().padLeft(2, '0');
    final String minute = local.minute.toString().padLeft(2, '0');
    final String second = local.second.toString().padLeft(2, '0');

    return '${local.year}/$month/$day $hour:$minute:$second';
  }

  /// ミリ秒を「X時間Y分Z秒」「Y分Z秒」「Z秒」形式の日本語文字列に変換する。
  String _formatDuration(int durationMillis) {
    final int totalSeconds = durationMillis < 0 ? 0 : durationMillis ~/ 1000;
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;

    if (hours > 0) {
      return '$hours時間$minutes分$seconds秒';
    }

    if (minutes > 0) {
      return '$minutes分$seconds秒';
    }

    return '$seconds秒';
  }

  /// サマリーカード内の1項目（アイコン・値・ラベル）を色付きのタイルとして構築する。
  Widget _buildSummaryMetric({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Semantics(
        label: '$label $value',
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 8),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 保有フォーカスコイン数を表示するカードを構築する。
  Widget _buildCoinBalanceCard() {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.monetization_on,
                color: Colors.amber.shade800,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HomeCoin',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '集中1分につき1コイン',
                    style: TextStyle(fontSize: 12, color: Colors.black45),
                  ),
                ],
              ),
            ),
            Text(
              '$_coinBalance枚',
              key: const ValueKey<String>('focus-coin-balance'),
              style: TextStyle(
                color: Colors.amber.shade900,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 今日の集中時間・今日の完了回数・直近7日間の集中時間を表示するサマリーカードを構築する。
  Widget _buildSummaryCard() {
    final FocusHistorySummary summary = FocusHistorySummary.calculate(
      sessions: _sessions,
      now: DateTime.now(),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.insights),
                SizedBox(width: 8),
                Text(
                  '集中サマリー',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _buildSummaryMetric(
                  icon: Icons.today,
                  label: '今日の記録',
                  value: _formatDuration(summary.todayDurationMillis),
                  color: AppColors.dustyBlue,
                ),
                const SizedBox(width: 8),
                _buildSummaryMetric(
                  icon: Icons.check_circle_outline,
                  label: '今日の完了回数',
                  value: '${summary.todayCompletedCount}回',
                  color: Colors.blue.shade700,
                ),
                const SizedBox(width: 8),
                _buildSummaryMetric(
                  icon: Icons.date_range,
                  label: '直近7日間',
                  value: _formatDuration(summary.lastSevenDaysDurationMillis),
                  color: Colors.deepOrange.shade700,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 1件の集中セッション（状態・時間・開始/終了時刻・終了理由）を表示するカードを構築する。
  Widget _buildSessionCard(FocusSessionRecord session) {
    final Color statusColor = session.isCompleted
        ? Colors.green.shade700
        : Colors.orange.shade800;
    final IconData statusIcon = session.isCompleted
        ? Icons.check_circle
        : Icons.warning_amber_rounded;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(statusIcon, color: statusColor),
                const SizedBox(width: 8),
                Text(
                  session.localizedStatus,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDuration(session.durationMillis),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('開始: ${_formatDateTime(session.startedAt)}'),
            const SizedBox(height: 4),
            Text('終了: ${_formatDateTime(session.endedAt)}'),
            const SizedBox(height: 4),
            Text('終了理由: ${session.localizedEndReason}'),
          ],
        ),
      ),
    );
  }

  /// 読み込み中・エラー・履歴なし・履歴ありの各状態に応じた本体部分を構築する。
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: Colors.red.shade700),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  unawaited(AppSound.playTap());
                  unawaited(_loadHistory());
                },
                icon: const Icon(Icons.refresh),
                label: const Text('再読み込み'),
              ),
            ],
          ),
        ),
      );
    }

    if (_sessions.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadHistory,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _buildCoinBalanceCard(),
            _buildSummaryCard(),
            const SizedBox(height: 72),
            const Icon(Icons.history, size: 64, color: Colors.black38),
            const SizedBox(height: 16),
            const Text(
              '履歴はまだありません。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            const Text(
              'セッションが終了すると、ここに記録されます。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black45),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _sessions.length + 2,
        itemBuilder: (BuildContext context, int index) {
          if (index == 0) {
            return _buildCoinBalanceCard();
          }

          if (index == 1) {
            return _buildSummaryCard();
          }

          return _buildSessionCard(_sessions[index - 2]);
        },
      ),
    );
  }

  /// 履歴消去ボタン付きの AppBar と本体からなる集中履歴画面を構築する。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('履歴'),
        backgroundColor: AppColors.dustyBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _sessions.isEmpty || _isLoading || _isClearing
                ? null
                : _confirmAndClearHistory,
            tooltip: '履歴をすべて消去',
            icon: _isClearing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }
}

/// マスコットを表示するアプリのメイン（ホーム）画面。
class MascotScreen extends StatefulWidget {
  const MascotScreen({super.key});

  /// この画面の State（_MascotScreenState）を生成する。
  @override
  State<MascotScreen> createState() {
    return _MascotScreenState();
  }
}

/// ホーム画面の状態（LINE通知受信・吹き出しのタイピング表示・ジャンプ演出）を管理する State。
class _MascotScreenState extends State<MascotScreen> {
  StreamSubscription<Map<String, dynamic>>? _notificationSubscription;

  bool _notificationAccessEnabled = false;
  bool _checkingNotificationAccess = true;

  Map<String, dynamic>? _latestLineNotification;
  String? _notificationError;

  final List<String> _messages = const [
    '今日も練習おつかれさま！',
    '監督からLINEが来てるよ「明日は8時集合」だって',
    'NFCタグをかざして自主練の時間を記録しよう',
  ];

  int _messageIndex = 0;
  String _displayedText = 'タップして話しかけてね！';

  Timer? _typingTimer;
  Timer? _jumpTimer;

  bool _isJumping = false;
  bool _isReacting = false;

  /// State 初期化時に呼ばれ、通知アクセス確認と LINE 通知イベントの購読を開始する。
  @override
  void initState() {
    super.initState();
    _initializeNotificationBridge();
  }

  /// 通知アクセスの許可状態を取得し、LINE 通知イベントストリームを購読して
  /// eventType が lineMessage の通知を最新通知として保持する。
  Future<void> _initializeNotificationBridge() async {
    final bool enabled = await NativeBridge.isNotificationListenerEnabled();

    if (!mounted) {
      return;
    }

    setState(() {
      _notificationAccessEnabled = enabled;
      _checkingNotificationAccess = false;
    });

    _notificationSubscription = NativeBridge.lineNotificationEvents.listen(
      (Map<String, dynamic> event) {
        if (!mounted) {
          return;
        }

        final String eventType = event['eventType']?.toString() ?? '';

        if (eventType != 'lineMessage') {
          return;
        }

        setState(() {
          _latestLineNotification = event;
          _notificationError = null;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('LINE notification stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);

        if (!mounted) {
          return;
        }

        setState(() {
          _notificationError = 'LINE通知の受信中にエラーが発生しました。';
        });
      },
    );
  }

  /// Android の通知アクセス設定画面を開く。失敗時はエラーメッセージを表示する。
  Future<void> _openNotificationSettings() async {
    try {
      await NativeBridge.openNotificationListenerSettings();
    } on PlatformException {
      if (!mounted) {
        return;
      }

      setState(() {
        _notificationError = '通知アクセス設定を開けませんでした。';
      });
    }
  }

  /// 通知アクセスの許可状態を再取得して画面に反映する。
  Future<void> _refreshNotificationAccess() async {
    setState(() {
      _checkingNotificationAccess = true;
    });

    final bool enabled = await NativeBridge.isNotificationListenerEnabled();

    if (!mounted) {
      return;
    }

    setState(() {
      _notificationAccessEnabled = enabled;
      _checkingNotificationAccess = false;
    });
  }

  /// 画面タップ時に呼ばれ、効果音を鳴らしてマスコットをジャンプさせ、
  /// 次のセリフを1文字ずつタイピング表示する。反応中の多重実行は無視する。
  Future<void> _triggerReaction() async {
    if (_isReacting) {
      return;
    }

    _isReacting = true;

    try {
      _typingTimer?.cancel();
      _jumpTimer?.cancel();

      unawaited(AppSound.playTap());

      if (!mounted) {
        return;
      }

      setState(() {
        _isJumping = true;
      });

      _jumpTimer = Timer(const Duration(milliseconds: 150), () {
        if (!mounted) {
          return;
        }

        setState(() {
          _isJumping = false;
        });
      });

      final String targetText = _messages[_messageIndex];

      _messageIndex = (_messageIndex + 1) % _messages.length;

      setState(() {
        _displayedText = '';
      });

      int charIndex = 0;

      _typingTimer = Timer.periodic(const Duration(milliseconds: 50), (
        Timer timer,
      ) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (charIndex >= targetText.length) {
          timer.cancel();
          _isReacting = false;
          return;
        }

        setState(() {
          _displayedText += targetText[charIndex];
          charIndex++;
        });
      });
    } catch (error, stackTrace) {
      debugPrint('Reaction failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        setState(() {
          _displayedText = '処理中にエラーが発生しました。';
          _isJumping = false;
        });
      }

      _isReacting = false;
    }
  }

  /// 画面破棄時に通知購読とタイピング・ジャンプのタイマーを解放する。
  @override
  void dispose() {
    _notificationSubscription?.cancel();
    _typingTimer?.cancel();
    _jumpTimer?.cancel();
    super.dispose();
  }

  /// LINE 新着通知カード（許可確認中・未許可・待機中・通知内容・エラー）を構築する。
  Widget _buildNotificationCard() {
    final Map<String, dynamic>? notification = _latestLineNotification;

    final String title = notification?['title']?.toString().trim() ?? '';

    final String text = notification?['text']?.toString().trim() ?? '';

    final String subText = notification?['subText']?.toString().trim() ?? '';

    final String conversationTitle =
        notification?['conversationTitle']?.toString().trim() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _notificationAccessEnabled
              ? AppColors.dustyBlueLight
              : Colors.orange.shade400,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active,
                color: _notificationAccessEnabled
                    ? AppColors.dustyBlue
                    : Colors.orange.shade700,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'LINE新着通知',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_checkingNotificationAccess)
            const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 10),
                Text('通知アクセスを確認しています。'),
              ],
            )
          else if (!_notificationAccessEnabled) ...[
            const Text('LINE通知を受信するには、Androidの通知アクセスを許可してください。'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _openNotificationSettings,
              icon: const Icon(Icons.settings),
              label: const Text('通知アクセス設定を開く'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _refreshNotificationAccess,
              icon: const Icon(Icons.refresh),
              label: const Text('許可状態を再確認'),
            ),
          ] else if (notification == null) ...[
            const Text('通知アクセスは許可されています。新しいLINE通知を待っています。'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _refreshNotificationAccess,
              icon: const Icon(Icons.refresh),
              label: const Text('許可状態を再確認'),
            ),
          ] else ...[
            if (conversationTitle.isNotEmpty) ...[
              Text(
                '会話: $conversationTitle',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
            ],
            if (title.isNotEmpty) ...[
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
            ],
            if (text.isNotEmpty)
              Text(text, style: const TextStyle(fontSize: 16)),
            if (subText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subText,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ],
          if (_notificationError != null) ...[
            const SizedBox(height: 10),
            Text(
              _notificationError!,
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// LINE グループ設定画面へ遷移し、戻ってきたら通知アクセス状態を再確認する。
  Future<void> _openLineGroupSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const LineGroupSettingsScreen();
        },
      ),
    );

    if (!mounted) {
      return;
    }

    await _refreshNotificationAccess();
  }

  /// 効果音を鳴らして集中履歴画面へ遷移する。
  void _openFocusHistory() {
    unawaited(AppSound.playTap());

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const FocusHistoryScreen();
        },
      ),
    );
  }

  /// iBeacon 設定画面へ遷移する。
  void _openBeaconSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const BeaconSettingsScreen();
        },
      ),
    );
  }

  /// アバター回答画面（AvatarInteractionScreen）へ遷移する。
  void _openAvatarScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return const AvatarInteractionScreen();
        },
      ),
    );
  }

  /// 各設定画面への遷移ボタン、LINE 通知カード、吹き出し、マスコット画像からなるホーム画面を構築する。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('HomeBase'),
        backgroundColor: AppColors.dustyBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _openFocusHistory,
            tooltip: '履歴を開く',
            icon: const Icon(Icons.history),
          ),
          IconButton(
            onPressed: _openLineGroupSettings,
            tooltip: 'LINEの設定を開く',
            icon: const Icon(Icons.notifications),
          ),
          IconButton(
            onPressed: _openBeaconSettings,
            tooltip: 'テーブル・コネクト',
            icon: const Icon(Icons.bluetooth_searching),
          ),
          IconButton(
            onPressed: _openAvatarScreen,
            tooltip: 'モーニング・ピッチ',
            icon: const Icon(Icons.face),
          ),
        ],
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: _triggerReaction,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildNotificationCard(),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 110),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.dustyBlue,
                        width: 3,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _displayedText,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                  CustomPaint(
                    size: const Size(24, 14),
                    painter: _TrianglePainter(AppColors.dustyBlue),
                  ),
                  const SizedBox(height: 16),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                    transform: Matrix4.translationValues(
                      0,
                      _isJumping ? -20.0 : 0,
                      0,
                    ),
                    // アバター回答画面での回答（currentAvatarMood）に連動して表情・動きが変わる
                    child: ValueListenableBuilder<AvatarMood>(
                      valueListenable: currentAvatarMood,
                      builder:
                          (BuildContext context, AvatarMood mood, Widget? _) {
                            return HandDrawnAvatar(
                              mood: mood,
                              size: 220,
                              assetPrefix: 'assets/images/',
                            );
                          },
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    '画面をタップすると効果音が鳴ってセリフが変わります',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 通知対象とする LINE グループを検出候補から選んで登録・解除する設定画面。
class LineGroupSettingsScreen extends StatefulWidget {
  const LineGroupSettingsScreen({super.key});

  /// この画面の State（_LineGroupSettingsScreenState）を生成する。
  @override
  State<LineGroupSettingsScreen> createState() {
    return _LineGroupSettingsScreenState();
  }
}

/// LINE グループ設定画面の状態（候補一覧・選択・登録済みグループ・メッセージ）を管理する State。
class _LineGroupSettingsScreenState extends State<LineGroupSettingsScreen> {
  StreamSubscription<Map<String, dynamic>>? _eventSubscription;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _notificationAccessEnabled = false;

  List<String> _detectedGroups = <String>[];

  String? _selectedCandidate;
  String? _registeredGroup;
  String? _errorMessage;
  String? _statusMessage;

  /// State 初期化時に呼ばれ、LINE 通知イベントの購読と設定の読み込みを開始する。
  @override
  void initState() {
    super.initState();

    _eventSubscription = NativeBridge.lineNotificationEvents.listen(
      _handleNativeEvent,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('LINE group settings stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);

        if (!mounted) {
          return;
        }

        setState(() {
          _errorMessage = 'LINEグループ候補の受信中にエラーが発生しました。';
        });
      },
    );

    unawaited(_loadSettings());
  }

  /// 画面破棄時にイベント購読をキャンセルする。
  @override
  void dispose() {
    _eventSubscription?.cancel();
    super.dispose();
  }

  /// ネイティブイベントのうち groupCandidateDetected を処理し、
  /// 未登録のグループ名を候補一覧に追加してソートする。
  void _handleNativeEvent(Map<String, dynamic> event) {
    final String eventType = event['eventType']?.toString() ?? '';

    if (eventType != 'groupCandidateDetected') {
      return;
    }

    final String groupName = event['groupName']?.toString().trim() ?? '';

    if (groupName.isEmpty) {
      return;
    }

    if (!_detectedGroups.contains(groupName)) {
      setState(() {
        _detectedGroups = <String>[..._detectedGroups, groupName]..sort();

        _statusMessage = '新しいLINEグループ候補を検出しました。';
        _errorMessage = null;
      });
    }
  }

  /// 通知アクセス状態・検出済みグループ候補・登録済みグループを並行取得して画面に反映する。
  Future<void> _loadSettings() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final List<dynamic> results = await Future.wait<dynamic>(
        <Future<dynamic>>[
          NativeBridge.isNotificationListenerEnabled(),
          NativeBridge.getDetectedLineGroups(),
          NativeBridge.getSelectedLineGroup(),
        ],
      );

      if (!mounted) {
        return;
      }

      final bool accessEnabled = results[0] as bool;
      final List<String> groups = List<String>.from(results[1] as List<String>);
      final String? registeredGroup = results[2] as String?;

      setState(() {
        _notificationAccessEnabled = accessEnabled;
        _detectedGroups = groups;
        _registeredGroup = registeredGroup;

        if (_selectedCandidate == null ||
            !_detectedGroups.contains(_selectedCandidate)) {
          _selectedCandidate = registeredGroup;
        }

        _isLoading = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage =
            'LINE通知設定を読み込めませんでした。'
            '（${error.code}）';
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load LINE group settings: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = 'LINE通知設定を読み込めませんでした。';
        _isLoading = false;
      });
    }
  }

  /// Android の通知アクセス設定画面を開く。失敗時はエラーメッセージを表示する。
  Future<void> _openNotificationSettings() async {
    try {
      await NativeBridge.openNotificationListenerSettings();
    } on PlatformException {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = 'Androidの通知アクセス設定を開けませんでした。';
      });
    }
  }

  /// 選択中の候補グループを通知対象として登録し、結果メッセージを表示する。
  Future<void> _registerSelectedGroup() async {
    final String? selectedGroup = _selectedCandidate;

    if (selectedGroup == null || selectedGroup.trim().isEmpty) {
      setState(() {
        _errorMessage = '登録するLINEグループを1件選択してください。';
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final bool saved = await NativeBridge.setSelectedLineGroup(selectedGroup);

      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;

        if (saved) {
          _registeredGroup = selectedGroup;
          _statusMessage = '「$selectedGroup」を通知対象として登録しました。';
        } else {
          _errorMessage = 'LINEグループを登録できませんでした。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage =
            'LINEグループを登録できませんでした。'
            '（${error.code}）';
      });
    }
  }

  /// 確認ダイアログで承認された場合に、登録済み LINE グループを解除する。
  Future<void> _removeRegisteredGroup() async {
    final bool confirmed = await _showConfirmationDialog(
      title: '登録を解除しますか',
      message:
          '登録中のLINEグループから届いたメッセージは、'
          '解除後はメイン画面に表示されません。',
      confirmLabel: '解除する',
    );

    if (!confirmed) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      await NativeBridge.clearSelectedLineGroup();

      if (!mounted) {
        return;
      }

      setState(() {
        _registeredGroup = null;
        _selectedCandidate = null;
        _isSaving = false;
        _statusMessage = '登録済みLINEグループを解除しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage =
            '登録を解除できませんでした。'
            '（${error.code}）';
      });
    }
  }

  /// 確認ダイアログで承認された場合に、検出済みグループ候補の一覧を消去する。
  Future<void> _clearCandidateGroups() async {
    final bool confirmed = await _showConfirmationDialog(
      title: '候補一覧を消去しますか',
      message:
          '検出済みグループ名を端末から消去します。'
          '登録済みの通知対象は解除されません。',
      confirmLabel: '消去する',
    );

    if (!confirmed) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      await NativeBridge.clearDetectedLineGroups();

      if (!mounted) {
        return;
      }

      setState(() {
        _detectedGroups = <String>[];
        _selectedCandidate = null;
        _isSaving = false;
        _statusMessage = '検出済みグループ候補を消去しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage =
            '候補一覧を消去できませんでした。'
            '（${error.code}）';
      });
    }
  }

  /// タイトル・本文・確認ボタン名を指定した確認ダイアログを表示し、確認されたら true を返す。
  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  /// 再読み込みボタン付き AppBar と、通知アクセス・登録済みグループ・候補一覧の各カードを並べた画面を構築する。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('LINE通知設定'),
        actions: [
          IconButton(
            onPressed: _isLoading || _isSaving ? null : _loadSettings,
            tooltip: '設定を再読み込み',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _buildNotificationAccessCard(),
                  const SizedBox(height: 16),
                  _buildRegisteredGroupCard(),
                  const SizedBox(height: 16),
                  _buildCandidateGroupsCard(),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 16),
                    _buildMessageCard(
                      icon: Icons.check_circle,
                      color: Colors.green,
                      message: _statusMessage!,
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    _buildMessageCard(
                      icon: Icons.error,
                      color: Colors.red,
                      message: _errorMessage!,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    '候補一覧には、通知アクセス許可後に'
                    'この端末で実際に通知を受信したLINEグループだけが'
                    '表示されます。',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '同じ名前のLINEグループが複数ある場合、'
                    '通知情報だけでは区別できないことがあります。',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '対象LINEグループの通知がLINE側でオフになっている場合、'
                    '新着メッセージを取得できません。',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// 通知アクセスの許可状態と、未許可時の設定画面を開くボタンを表示するカードを構築する。
  Widget _buildNotificationAccessCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _notificationAccessEnabled
                      ? Icons.notifications_active
                      : Icons.notifications_off,
                  color: _notificationAccessEnabled
                      ? Colors.green
                      : Colors.orange,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    '通知アクセス',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _notificationAccessEnabled
                  ? '許可済みです。'
                  : 'LINEグループの候補を検出するには、'
                        '通知アクセスの許可が必要です。',
            ),
            if (!_notificationAccessEnabled) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _openNotificationSettings,
                icon: const Icon(Icons.settings),
                label: const Text('通知アクセス設定を開く'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 登録中の LINE グループ名と登録解除ボタンを表示するカードを構築する。
  Widget _buildRegisteredGroupCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified_user),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '登録中のLINEグループ',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_registeredGroup == null)
              const Text('現在、登録されているグループはありません。')
            else ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(child: Icon(Icons.groups)),
                title: Text(
                  _registeredGroup!,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('このグループの新着通知だけを表示します。'),
              ),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _removeRegisteredGroup,
                icon: const Icon(Icons.link_off),
                label: const Text('登録を解除'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 検出済み LINE グループ候補をラジオボタンで選択し、登録・候補消去を行うカードを構築する。
  Widget _buildCandidateGroupsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.groups),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '検出済みグループ候補',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_detectedGroups.isEmpty) ...[
              const Text(
                '候補はまだありません。'
                '登録したいLINEグループで新しいメッセージを'
                '1件受信してください。',
              ),
              const SizedBox(height: 8),
              const Text(
                '画像やスタンプではなく、最初は通常のテキスト'
                'メッセージで確認することを推奨します。',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ] else ...[
              RadioGroup<String>(
                groupValue: _selectedCandidate,
                onChanged: (String? value) {
                  if (_isSaving) {
                    return;
                  }

                  setState(() {
                    _selectedCandidate = value;
                    _errorMessage = null;
                    _statusMessage = null;
                  });
                },
                child: Column(
                  children: [
                    for (final String group in _detectedGroups)
                      RadioListTile<String>(
                        value: group,
                        title: Text(group),
                        subtitle: group == _registeredGroup
                            ? const Text('現在登録中')
                            : null,
                        enabled: !_isSaving,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _registerSelectedGroup,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('選択したグループを登録'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _isSaving ? null : _clearCandidateGroups,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('候補一覧を消去'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// アイコン付きの色分けされたメッセージ（成功・エラー）表示カードを構築する。
  Widget _buildMessageCard({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// iBeacon の検出・登録、在室監視、端末姿勢監視、集中状態の確認を行う設定画面。
class BeaconSettingsScreen extends StatefulWidget {
  const BeaconSettingsScreen({super.key});

  /// この画面の State（_BeaconSettingsScreenState）を生成する。
  @override
  State<BeaconSettingsScreen> createState() {
    return _BeaconSettingsScreenState();
  }
}

/// iBeacon 設定画面の状態（権限・スキャン・候補・登録ビーコン・在室/姿勢/集中状態）を管理する State。
class _BeaconSettingsScreenState extends State<BeaconSettingsScreen> {
  StreamSubscription<Map<String, dynamic>>? _eventSubscription;
  StreamSubscription<Map<String, dynamic>>? _orientationEventSubscription;
  StreamSubscription<Map<String, dynamic>>? _focusEventSubscription;
  Timer? _focusRefreshTimer;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _permissionGranted = false;
  bool _isScanning = false;
  bool _isPresenceOperationInProgress = false;
  bool _isOrientationOperationInProgress = false;

  BeaconPresenceState _presenceState = const BeaconPresenceState.initial();
  DeviceOrientationState _orientationState =
      const DeviceOrientationState.initial();
  FocusState _focusState = const FocusState.initial();

  List<BeaconInfo> _detectedBeacons = <BeaconInfo>[];
  BeaconInfo? _selectedCandidate;
  BeaconInfo? _registeredBeacon;

  String? _statusMessage;
  String? _errorMessage;

  /// State 初期化時に呼ばれ、ビーコン・端末姿勢・集中状態の各イベントを購読し、
  /// 1秒ごとの集中状態更新タイマーを開始して設定を読み込む。
  @override
  void initState() {
    super.initState();
    _eventSubscription = NativeBridge.beaconEventStream.listen(
      _handleBeaconEvent,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Beacon event stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        setState(() {
          _errorMessage = 'iBeacon検出イベントの受信中にエラーが発生しました。';
        });
      },
    );
    _orientationEventSubscription = NativeBridge.orientationEventStream.listen(
      _handleOrientationEvent,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Device orientation event stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        setState(() {
          _errorMessage = '端末姿勢イベントの受信中にエラーが発生しました。';
        });
      },
    );
    _focusEventSubscription = NativeBridge.focusEventStream.listen(
      _handleFocusEvent,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Focus event stream failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        setState(() {
          _errorMessage = '集中状態イベントの受信中にエラーが発生しました。';
        });
      },
    );
    _focusRefreshTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_refreshFocusState()),
    );
    unawaited(_loadSettings());
  }

  /// 画面破棄時にイベント購読とタイマーを解除し、電池消費の大きい候補探索スキャンだけを停止する。
  /// 在室監視・姿勢監視は集中計測に必要なため、画面を閉じても継続する。
  @override
  void dispose() {
    _eventSubscription?.cancel();
    _orientationEventSubscription?.cancel();
    _focusEventSubscription?.cancel();
    _focusRefreshTimer?.cancel();
    unawaited(NativeBridge.stopBeaconDiscovery());
    super.dispose();
  }

  /// BLE 権限・スキャン状態・検出済み/登録済みビーコン・在室状態・姿勢状態・集中状態を
  /// ネイティブから並行取得して画面に反映する。
  Future<void> _loadSettings() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final List<dynamic> results = await Future.wait<dynamic>(
        <Future<dynamic>>[
          NativeBridge.hasBluetoothScanPermission(),
          NativeBridge.isBeaconDiscoveryRunning(),
          NativeBridge.getDetectedBeacons(),
          NativeBridge.getSelectedBeacon(),
          NativeBridge.getBeaconPresenceState(),
          NativeBridge.getDeviceOrientationState(),
          NativeBridge.getFocusState(),
        ],
      );

      if (!mounted) {
        return;
      }

      final bool permissionGranted = results[0] as bool;
      final bool isScanning = results[1] as bool;
      final List<BeaconInfo> detectedBeacons = List<BeaconInfo>.from(
        results[2] as List<BeaconInfo>,
      );
      final BeaconInfo? registeredBeacon = results[3] as BeaconInfo?;
      final BeaconPresenceState presenceState =
          results[4] as BeaconPresenceState;
      final DeviceOrientationState orientationState =
          results[5] as DeviceOrientationState;
      final FocusState focusState = results[6] as FocusState;

      setState(() {
        _permissionGranted = permissionGranted;
        _isScanning = isScanning;
        _detectedBeacons = detectedBeacons;
        _registeredBeacon = registeredBeacon;
        _presenceState = presenceState;
        _orientationState = orientationState;
        _focusState = focusState;

        if (_selectedCandidate == null ||
            !_detectedBeacons.any(
              (BeaconInfo beacon) => beacon.key == _selectedCandidate!.key,
            )) {
          _selectedCandidate = registeredBeacon;
        }

        _isLoading = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'iBeacon設定を読み込めませんでした。（${error.code}）';
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load beacon settings: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'iBeacon設定を読み込めませんでした。';
      });
    }
  }

  /// ビーコンイベント（在室状態変化・スキャン状態変化・スキャン失敗・ビーコン検出）を
  /// 種別ごとに処理して画面状態を更新する。
  void _handleBeaconEvent(Map<String, dynamic> event) {
    final String eventType = event['eventType']?.toString() ?? '';

    if (eventType == 'beaconPresenceChanged') {
      final BeaconPresenceState presenceState = BeaconPresenceState.fromMap(
        event,
      );

      if (mounted) {
        setState(() {
          _presenceState = presenceState;
        });
      }
      return;
    }

    if (eventType == 'beaconScanStateChanged') {
      final bool discoveryActive = event['isDiscoveryActive'] == true;

      final bool presenceMonitoringActive =
          event['isPresenceMonitoringActive'] == true;

      if (mounted) {
        setState(() {
          _isScanning = discoveryActive;
          _presenceState = _presenceState.copyWith(
            isMonitoring: presenceMonitoringActive,
          );
        });
      }
      return;
    }

    if (eventType == 'beaconScanFailed') {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = event['message']?.toString() ?? 'iBeaconスキャンに失敗しました。';
        });
      }
      return;
    }

    if (eventType != 'beaconDetected') {
      return;
    }

    final BeaconInfo? detected = BeaconInfo.fromMap(event);
    if (detected == null || !mounted) {
      return;
    }

    final int existingIndex = _detectedBeacons.indexWhere(
      (BeaconInfo beacon) => beacon.key == detected.key,
    );

    setState(() {
      if (existingIndex >= 0) {
        final List<BeaconInfo> updated = List<BeaconInfo>.from(
          _detectedBeacons,
        );
        updated[existingIndex] = detected;
        updated.sort(BeaconInfo.compare);
        _detectedBeacons = updated;
      } else {
        _detectedBeacons = <BeaconInfo>[..._detectedBeacons, detected]
          ..sort(BeaconInfo.compare);

        _statusMessage = '新しいiBeacon候補を検出しました。';
      }

      _errorMessage = null;
    });
  }

  /// Bluetooth スキャン権限を要求し、結果に応じたメッセージを表示する。
  Future<void> _requestPermission() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final bool granted = await NativeBridge.requestBluetoothScanPermission();

      if (!mounted) {
        return;
      }

      setState(() {
        _permissionGranted = granted;
        _isSaving = false;

        if (granted) {
          _statusMessage = 'Bluetooth権限が許可されました。';
        } else {
          _errorMessage = 'iBeaconを検出するには「付近のデバイス」の許可が必要です。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = 'Bluetooth権限を確認できませんでした。（${error.code}）';
      });
    }
  }

  /// iBeacon 探索スキャンを開始する。Bluetooth 無効・権限不足などのエラーは個別のメッセージで表示する。
  Future<void> _startScan() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final bool started = await NativeBridge.startBeaconDiscovery();

      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = started;
        _isSaving = false;

        if (started) {
          _statusMessage = 'iBeaconをスキャンしています。ビーコンを端末の近くに置いてください。';
        } else {
          _errorMessage = 'iBeaconスキャンを開始できませんでした。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      String message;

      if (error.code == 'BLUETOOTH_DISABLED') {
        message = '端末のBluetoothをオンにしてください。';
      } else if (error.code == 'BLUETOOTH_PERMISSION_REQUIRED') {
        _permissionGranted = false;
        message = 'Bluetooth権限を許可してください。';
      } else {
        message = error.message ?? 'iBeaconスキャンを開始できませんでした。（${error.code}）';
      }

      setState(() {
        _isScanning = false;
        _isSaving = false;
        _errorMessage = message;
      });
    }
  }

  /// iBeacon 探索スキャンを停止する。
  Future<void> _stopScan() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await NativeBridge.stopBeaconDiscovery();

      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = false;
        _isSaving = false;
        _statusMessage = 'iBeaconスキャンを停止しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = 'iBeaconスキャンを停止できませんでした。（${error.code}）';
      });
    }
  }

  /// 選択中の候補ビーコンを登録し、在室状態を初期化して結果メッセージを表示する。
  Future<void> _registerSelectedBeacon() async {
    final BeaconInfo? selected = _selectedCandidate;

    if (selected == null) {
      setState(() {
        _errorMessage = '登録するiBeaconを1件選択してください。';
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final bool saved = await NativeBridge.setSelectedBeacon(selected);

      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;

        if (saved) {
          _registeredBeacon = selected;
          _presenceState = const BeaconPresenceState.initial();
          _statusMessage =
              'major ${selected.major}、minor ${selected.minor}の'
              'iBeaconを登録しました。';
        } else {
          _errorMessage = 'iBeaconを登録できませんでした。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = 'iBeaconを登録できませんでした。（${error.code}）';
      });
    }
  }

  /// 確認ダイアログで承認された場合に、登録済みビーコンを解除する。
  Future<void> _removeRegisteredBeacon() async {
    final bool confirmed = await _showConfirmationDialog(
      title: 'iBeaconの登録を解除しますか',
      message: '解除後は、このiBeaconを集中時間の開始条件として使用しません。',
      confirmLabel: '解除する',
    );

    if (!confirmed) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      await NativeBridge.clearSelectedBeacon();

      if (!mounted) {
        return;
      }

      setState(() {
        _registeredBeacon = null;
        _selectedCandidate = null;
        _presenceState = const BeaconPresenceState.initial();
        _isSaving = false;
        _statusMessage = '登録済みiBeaconを解除しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = 'iBeaconの登録を解除できませんでした。（${error.code}）';
      });
    }
  }

  /// 確認ダイアログで承認された場合に、検出済みビーコン候補一覧を消去する。
  Future<void> _clearCandidates() async {
    final bool confirmed = await _showConfirmationDialog(
      title: 'iBeacon候補一覧を消去しますか',
      message:
          '検出済み候補を端末から消去します。'
          '登録済みiBeaconの設定は解除されません。',
      confirmLabel: '消去する',
    );

    if (!confirmed) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      await NativeBridge.clearDetectedBeacons();

      if (!mounted) {
        return;
      }

      setState(() {
        _detectedBeacons = <BeaconInfo>[];
        _selectedCandidate = null;
        _isSaving = false;
        _statusMessage = 'iBeacon候補一覧を消去しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = '候補一覧を消去できませんでした。（${error.code}）';
      });
    }
  }

  /// タイトル・本文・確認ボタン名を指定した確認ダイアログを表示し、確認されたら true を返す。
  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    return confirmed ?? false;
  }

  /// 権限・スキャン・登録ビーコン・在室・姿勢診断・集中診断・候補の各カードを並べた画面を構築する。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('iBeacon設定'),
        actions: [
          IconButton(
            onPressed: _isLoading || _isSaving ? null : _loadSettings,
            tooltip: '設定を再読み込み',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _buildPermissionCard(),
                  const SizedBox(height: 16),
                  _buildScanCard(),
                  const SizedBox(height: 16),
                  _buildRegisteredBeaconCard(),
                  const SizedBox(height: 16),
                  _buildPresenceCard(),
                  const SizedBox(height: 16),
                  _buildOrientationDiagnosticCard(),
                  const SizedBox(height: 16),
                  _buildFocusDiagnosticCard(),
                  const SizedBox(height: 16),
                  _buildCandidateCard(),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 16),
                    _buildMessageCard(
                      icon: Icons.check_circle,
                      color: Colors.green,
                      message: _statusMessage!,
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    _buildMessageCard(
                      icon: Icons.error,
                      color: Colors.red,
                      message: _errorMessage!,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'iBeaconはUUID、major、minorの組で識別します。'
                    'MACアドレスは識別には使用しません。',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '候補検出中は電池消費の大きいスキャンモードを使用するため、'
                    '確認後はスキャンを停止してください。',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Bluetooth 権限の状態と、未許可時の権限要求ボタンを表示するカードを構築する。
  Widget _buildPermissionCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _permissionGranted
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_disabled,
                  color: _permissionGranted ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Bluetooth権限',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _permissionGranted
                  ? '許可済みです。'
                  : 'iBeacon候補を検出するには、'
                        '「付近のデバイス」の許可が必要です。',
            ),
            if (!_permissionGranted) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isSaving ? null : _requestPermission,
                icon: const Icon(Icons.security),
                label: const Text('Bluetooth権限を許可'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// スキャン状態の表示と、iBeacon 探索の開始/停止ボタンを持つカードを構築する。
  Widget _buildScanCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.radar),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'iBeacon候補の検出',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(_isScanning ? '現在、周囲のiBeaconをスキャンしています。' : 'スキャンは停止しています。'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: _isScanning
                  ? OutlinedButton.icon(
                      onPressed: _isSaving ? null : _stopScan,
                      icon: const Icon(Icons.stop),
                      label: const Text('スキャンを停止'),
                    )
                  : FilledButton.icon(
                      onPressed: !_permissionGranted || _isSaving
                          ? null
                          : _startScan,
                      icon: const Icon(Icons.radar),
                      label: const Text('iBeaconを検索'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 登録中の iBeacon の詳細と登録解除ボタンを表示するカードを構築する。
  Widget _buildRegisteredBeaconCard() {
    final BeaconInfo? beacon = _registeredBeacon;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '登録中のiBeacon',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (beacon == null)
              const Text('現在、登録されているiBeaconはありません。')
            else ...[
              _buildBeaconDetails(beacon),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _removeRegisteredBeacon,
                icon: const Icon(Icons.link_off),
                label: const Text('登録を解除'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 検出済み iBeacon 候補をラジオボタンで選択し、登録・候補消去を行うカードを構築する。
  Widget _buildCandidateCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bluetooth_searching),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '検出済みiBeacon候補',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_detectedBeacons.isEmpty)
              const Text(
                '候補はまだありません。'
                'iBeaconの電源を確認し、検索を開始してください。',
              )
            else ...[
              RadioGroup<String>(
                groupValue: _selectedCandidate?.key,
                onChanged: (String? key) {
                  if (_isSaving || key == null) {
                    return;
                  }

                  BeaconInfo? selected;

                  for (final BeaconInfo beacon in _detectedBeacons) {
                    if (beacon.key == key) {
                      selected = beacon;
                      break;
                    }
                  }

                  setState(() {
                    _selectedCandidate = selected;
                    _errorMessage = null;
                    _statusMessage = null;
                  });
                },
                child: Column(
                  children: [
                    for (final BeaconInfo beacon in _detectedBeacons)
                      RadioListTile<String>(
                        value: beacon.key,
                        enabled: !_isSaving,
                        title: Text(
                          'major ${beacon.major} / '
                          'minor ${beacon.minor}',
                        ),
                        subtitle: Text(
                          '${beacon.uuid}\n'
                          'RSSI: ${beacon.rssi?.toString() ?? "未取得"} dBm',
                        ),
                        isThreeLine: true,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _registerSelectedBeacon,
                  icon: const Icon(Icons.check),
                  label: const Text('選択したiBeaconを登録'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _isSaving ? null : _clearCandidates,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('候補一覧を消去'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// ビーコンの UUID・major・minor・RSSI を選択可能テキストで表示する詳細ボックスを構築する。
  Widget _buildBeaconDetails(BeaconInfo beacon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.35)),
      ),
      child: SelectableText(
        'UUID: ${beacon.uuid}\n'
        'major: ${beacon.major}\n'
        'minor: ${beacon.minor}\n'
        'RSSI: ${beacon.rssi?.toString() ?? "未取得"} dBm',
      ),
    );
  }

  /// アイコン付きの色分けされたメッセージ（成功・エラー）表示カードを構築する。
  Widget _buildMessageCard({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }

  /// 登録ビーコンと Bluetooth 権限を確認したうえで在室（在圏）監視を開始し、
  /// 最新の在室状態を取得して画面に反映する。
  Future<void> _startPresenceMonitoring() async {
    if (_registeredBeacon == null) {
      setState(() {
        _errorMessage = '在圏監視を開始する前にiBeaconを1件登録してください。';
        _statusMessage = null;
      });
      return;
    }

    if (!_permissionGranted) {
      setState(() {
        _errorMessage = '在圏監視にはBluetooth権限が必要です。';
        _statusMessage = null;
      });
      return;
    }

    setState(() {
      _isPresenceOperationInProgress = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final bool started = await NativeBridge.startBeaconPresenceMonitoring();

      final BeaconPresenceState state =
          await NativeBridge.getBeaconPresenceState();

      if (!mounted) {
        return;
      }

      setState(() {
        _isPresenceOperationInProgress = false;
        _presenceState = state;

        if (started) {
          _statusMessage = '登録済みiBeaconの在圏監視を開始しました。';
        } else {
          _errorMessage = '在圏監視を開始できませんでした。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isPresenceOperationInProgress = false;
        _errorMessage = '在圏監視を開始できませんでした。（${error.code}）';
      });
    }
  }

  /// 在室（在圏）監視を停止し、最新の在室状態を取得して画面に反映する。
  Future<void> _stopPresenceMonitoring() async {
    setState(() {
      _isPresenceOperationInProgress = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      await NativeBridge.stopBeaconPresenceMonitoring();

      final BeaconPresenceState state =
          await NativeBridge.getBeaconPresenceState();

      if (!mounted) {
        return;
      }

      setState(() {
        _isPresenceOperationInProgress = false;
        _presenceState = state;
        _statusMessage = '在圏監視を停止しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isPresenceOperationInProgress = false;
        _errorMessage = '在圏監視を停止できませんでした。（${error.code}）';
      });
    }
  }

  /// 在圏/圏外の状態、直近受信回数・最新 RSSI・最終受信からの経過時間と、
  /// 在圏監視の開始/停止ボタンを表示する診断カードを構築する。
  Widget _buildPresenceCard() {
    final BeaconPresenceState state = _presenceState;
    final bool canStart =
        _registeredBeacon != null &&
        _permissionGranted &&
        !_isPresenceOperationInProgress;

    final String presenceLabel;
    final Color presenceColor;
    final IconData presenceIcon;

    if (!state.isMonitoring) {
      presenceLabel = '監視停止中';
      presenceColor = Colors.grey;
      presenceIcon = Icons.sensors_off;
    } else if (state.isPresent) {
      presenceLabel = '在圏';
      presenceColor = Colors.green;
      presenceIcon = Icons.home;
    } else {
      presenceLabel = '圏外';
      presenceColor = Colors.orange;
      presenceIcon = Icons.home_outlined;
    }

    final String latestRssiLabel = state.latestRssi == null
        ? '未受信'
        : '${state.latestRssi} dBm';

    final String lastSeenLabel = _formatElapsedMillis(
      state.elapsedSinceLastSeenMillis,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.sensors),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '在圏監視診断',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(presenceIcon, color: presenceColor, size: 30),
                const SizedBox(width: 12),
                Text(
                  presenceLabel,
                  style: TextStyle(
                    color: presenceColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildPresenceDetailRow(
              label: '直近15秒の受信回数',
              value: '${state.recentDetectionCount}回',
            ),
            _buildPresenceDetailRow(label: '最新RSSI', value: latestRssiLabel),
            _buildPresenceDetailRow(label: '最終受信から', value: lastSeenLabel),
            const SizedBox(height: 12),
            Text(
              '15秒以内に2回以上受信すると在圏、'
              '最終受信から30秒以上経過すると圏外になります。',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: state.isMonitoring
                  ? OutlinedButton.icon(
                      onPressed: _isPresenceOperationInProgress
                          ? null
                          : _stopPresenceMonitoring,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('在圏監視を停止'),
                    )
                  : FilledButton.icon(
                      onPressed: canStart ? _startPresenceMonitoring : null,
                      icon: const Icon(Icons.sensors),
                      label: const Text('在圏監視を開始'),
                    ),
            ),
            if (_isPresenceOperationInProgress) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  /// 在圏監視診断カード内のラベルと値の1行を構築する。
  Widget _buildPresenceDetailRow({
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TextStyle(color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// 最終受信からの経過ミリ秒を「X.X秒」形式に変換する（null は「未受信」、1秒未満は「1秒未満」）。
  String _formatElapsedMillis(int? elapsedMillis) {
    if (elapsedMillis == null) {
      return '未受信';
    }

    if (elapsedMillis < 1000) {
      return '1秒未満';
    }

    final double seconds = elapsedMillis / 1000.0;
    return '${seconds.toStringAsFixed(1)}秒';
  }

  /// focusStateChanged イベントを受け取ったときに集中状態を更新する。
  void _handleFocusEvent(Map<String, dynamic> event) {
    if (event['eventType']?.toString() != 'focusStateChanged') return;
    if (!mounted) return;
    setState(() {
      _focusState = FocusState.fromMap(event);
    });
  }

  /// 集中中の場合のみネイティブから集中状態を再取得して画面を更新する（1秒ごとのタイマーから呼ばれる）。
  Future<void> _refreshFocusState() async {
    if (!mounted || !_focusState.isFocusActive) return;
    try {
      final FocusState state = await NativeBridge.getFocusState();
      if (!mounted) return;
      setState(() {
        _focusState = state;
      });
    } on PlatformException {
      // イベントストリームのエラーは別に表示しているため、タイマーから同じエラーを繰り返し出さない。
    }
  }

  /// deviceOrientationChanged / deviceOrientationMonitoringChanged イベントを受け取ったときに端末姿勢状態を更新する。
  void _handleOrientationEvent(Map<String, dynamic> event) {
    final String eventType = event['eventType']?.toString() ?? '';
    if (eventType != 'deviceOrientationChanged' &&
        eventType != 'deviceOrientationMonitoringChanged') {
      return;
    }
    if (!mounted) return;
    setState(() {
      _orientationState = DeviceOrientationState.fromMap(event);
    });
  }

  /// 端末姿勢（伏せ置き）診断の監視を開始し、最新の姿勢状態を取得して画面に反映する。
  Future<void> _startOrientationMonitoring() async {
    setState(() {
      _isOrientationOperationInProgress = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final bool started =
          await NativeBridge.startDeviceOrientationMonitoring();
      final DeviceOrientationState state =
          await NativeBridge.getDeviceOrientationState();
      if (!mounted) return;
      setState(() {
        _isOrientationOperationInProgress = false;
        _orientationState = state;
        if (started) {
          _statusMessage = '端末姿勢の診断を開始しました。';
        } else {
          _errorMessage = '端末姿勢の診断を開始できませんでした。';
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isOrientationOperationInProgress = false;
        _errorMessage = error.code == 'GRAVITY_SENSOR_UNAVAILABLE'
            ? 'この端末では重力センサーを利用できません。'
            : '端末姿勢の診断を開始できませんでした。（${error.code}）';
      });
    }
  }

  /// 端末姿勢診断の監視を停止し、最新の姿勢状態を取得して画面に反映する。
  Future<void> _stopOrientationMonitoring() async {
    setState(() {
      _isOrientationOperationInProgress = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      await NativeBridge.stopDeviceOrientationMonitoring();
      final DeviceOrientationState state =
          await NativeBridge.getDeviceOrientationState();
      if (!mounted) return;
      setState(() {
        _isOrientationOperationInProgress = false;
        _orientationState = state;
        _statusMessage = '端末姿勢の診断を停止しました。';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isOrientationOperationInProgress = false;
        _errorMessage = '端末姿勢の診断を停止できませんでした。（${error.code}）';
      });
    }
  }

  /// 重力センサーの値・伏せスコア・判定状態などを表示し、姿勢診断の開始/停止ボタンを持つカードを構築する。
  Widget _buildOrientationDiagnosticCard() {
    final DeviceOrientationState state = _orientationState;
    final String statusLabel;
    final Color statusColor;
    final IconData statusIcon;

    if (!state.sensorAvailable) {
      statusLabel = '重力センサー未確認';
      statusColor = Colors.grey;
      statusIcon = Icons.sensors_off;
    } else if (!state.isMonitoring) {
      statusLabel = '診断停止中';
      statusColor = Colors.grey;
      statusIcon = Icons.screen_lock_portrait;
    } else if (!state.isGravityValid) {
      statusLabel = '重力値の安定待ち';
      statusColor = Colors.blueGrey;
      statusIcon = Icons.hourglass_top;
    } else if (state.isFaceDownConfirmed &&
        state.exitCandidateSinceElapsedRealtime != null) {
      statusLabel = '伏せ解除判定中';
      statusColor = Colors.deepOrange;
      statusIcon = Icons.timer_off_outlined;
    } else if (state.isFaceDownConfirmed) {
      statusLabel = '伏せ確定';
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (state.isFaceDownCandidate) {
      statusLabel = '伏せ判定待ち';
      statusColor = Colors.amber.shade800;
      statusIcon = Icons.hourglass_bottom;
    } else {
      statusLabel = '伏せていない';
      statusColor = Colors.orange;
      statusIcon = Icons.screen_rotation;
    }

    final int? candidateMillis = state.isFaceDownConfirmed
        ? null
        : state.candidateElapsedMillis;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.screen_rotation),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '端末姿勢診断',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildOrientationValueRow(
              label: '重力値',
              value: state.isGravityValid ? '有効' : '無効',
            ),
            _buildOrientationValueRow(
              label: '伏せスコア',
              value: state.faceDownScore?.toStringAsFixed(3) ?? '未取得',
            ),
            _buildOrientationValueRow(
              label: '進入 / 解除閾値',
              value:
                  '${state.faceDownEntryScore.toStringAsFixed(2)} / '
                  '${state.faceDownExitScore.toStringAsFixed(2)}',
            ),
            _buildOrientationValueRow(
              label: 'X',
              value: _formatSensorValue(state.x),
            ),
            _buildOrientationValueRow(
              label: 'Y',
              value: _formatSensorValue(state.y),
            ),
            _buildOrientationValueRow(
              label: 'Z',
              value: _formatSensorValue(state.z),
            ),
            _buildOrientationValueRow(
              label: '重力の大きさ',
              value: _formatSensorValue(state.magnitude),
            ),
            if (candidateMillis != null)
              _buildOrientationValueRow(
                label: '伏せ判定継続',
                value: _formatDurationMillis(candidateMillis),
              ),
            if (state.isFaceDownConfirmed)
              _buildOrientationValueRow(
                label: '伏せ確定後',
                value: _formatDurationMillis(state.elapsedFaceDownMillis),
              ),
            if (state.exitCandidateElapsedMillis != null)
              _buildOrientationValueRow(
                label: '解除判定継続',
                value: _formatDurationMillis(state.exitCandidateElapsedMillis),
              ),
            if (state.sensorName != null)
              _buildOrientationValueRow(
                label: 'センサー',
                value: state.sensorName!,
              ),
            if (state.sensorVendor != null)
              _buildOrientationValueRow(
                label: 'ベンダー',
                value: state.sensorVendor!,
              ),
            const SizedBox(height: 12),
            Text(
              '伏せスコアが0.75以上で2秒継続すると伏せ確定、'
              '確定後に0.65未満が1秒継続すると解除します。'
              '現在は在圏判定や集中時間とはまだ結合していません。',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: state.isMonitoring
                  ? OutlinedButton.icon(
                      onPressed: _isOrientationOperationInProgress
                          ? null
                          : _stopOrientationMonitoring,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text('モーニング・ピッチを停止'),
                    )
                  : FilledButton.icon(
                      onPressed: _isOrientationOperationInProgress
                          ? null
                          : _startOrientationMonitoring,
                      icon: const Icon(Icons.sensors),
                      label: const Text('モーニング・ピッチを開始'),
                    ),
            ),
            if (_isOrientationOperationInProgress) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  /// 集中計測中/待機中の状態、成立条件、現在・直前の集中時間などを表示する診断カードを構築する。
  Widget _buildFocusDiagnosticCard() {
    final FocusState state = _focusState;
    final Color statusColor = state.isFocusActive ? Colors.green : Colors.grey;
    final String statusLabel = state.isFocusActive ? '集中計測中' : '待機中';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.timer_outlined),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '集中状態診断',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  state.isFocusActive
                      ? Icons.play_circle_fill
                      : Icons.pause_circle,
                  color: statusColor,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildFocusConditionRow(
              label: 'ビーコン在圏',
              satisfied: state.isBeaconPresent,
              monitoring: state.isBeaconMonitoringActive,
            ),
            _buildFocusConditionRow(
              label: '端末の伏せ確定',
              satisfied: state.isFaceDownConfirmed,
              monitoring: state.isOrientationMonitoringActive,
            ),
            const Divider(height: 24),
            _buildOrientationValueRow(
              label: '現在の集中時間',
              value: _formatDurationMillis(state.currentFocusDurationMillis),
            ),
            _buildOrientationValueRow(
              label: 'はじめ',
              value: _formatEpochMillis(state.focusStartedEpochMillis),
            ),
            _buildOrientationValueRow(
              label: '直前の集中時間',
              value: _formatDurationMillis(state.lastFocusDurationMillis),
            ),
            _buildOrientationValueRow(
              label: '直前の終了理由',
              value: state.localizedLastEndReason ?? '記録なし',
            ),
            if (state.transition != 'NONE')
              _buildOrientationValueRow(
                label: '直近の遷移',
                value: state.transition,
              ),
            const SizedBox(height: 12),
            Text(
              '登録済みビーコンが在圏で、端末の伏せ状態が確定したときだけ'
              '集中計測を開始します。現在は診断表示のみで、履歴保存や報酬には'
              'まだ接続していません。',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 集中条件（ビーコン在圏・伏せ確定）の成立/未成立/監視停止中を色付きで表示する1行を構築する。
  Widget _buildFocusConditionRow({
    required String label,
    required bool satisfied,
    required bool monitoring,
  }) {
    final Color color = !monitoring
        ? Colors.grey
        : satisfied
        ? Colors.green
        : Colors.orange;
    final String value = !monitoring
        ? '監視停止中'
        : satisfied
        ? '成立'
        : '未成立';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            satisfied && monitoring
                ? Icons.check_circle
                : Icons.cancel_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(
            value,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// エポックミリ秒を「HH:mm:ss」形式の時刻文字列に変換する（null は「未開始」）。
  String _formatEpochMillis(int? epochMillis) {
    if (epochMillis == null) return '未開始';
    final DateTime dateTime = DateTime.fromMillisecondsSinceEpoch(epochMillis);
    /// 整数を2桁ゼロ埋めの文字列に変換するローカル関数。
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${twoDigits(dateTime.hour)}:${twoDigits(dateTime.minute)}:'
        '${twoDigits(dateTime.second)}';
  }

  /// 姿勢・集中診断カード内のラベルと値の1行を構築する。
  Widget _buildOrientationValueRow({
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: TextStyle(color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// センサー値を小数3桁の「m/s²」付き文字列に変換する（null は「未取得」）。
  String _formatSensorValue(double? value) {
    return value == null ? '未取得' : '${value.toStringAsFixed(3)} m/s²';
  }

  /// ミリ秒を小数1桁の「X.X秒」形式に変換する（null は「未開始」）。
  String _formatDurationMillis(int? millis) {
    if (millis == null) return '未開始';
    return '${(millis / 1000.0).toStringAsFixed(1)}秒';
  }
}

/// ホーム画面の吹き出しの下向き三角形（しっぽ）を描画する CustomPainter。
class _TrianglePainter extends CustomPainter {
  const _TrianglePainter(this.color);

  final Color color;

  /// キャンバスに指定色で下向きの三角形を描画する。
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;

    final Path path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  /// 色が変わった場合のみ再描画が必要と判断する。
  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
