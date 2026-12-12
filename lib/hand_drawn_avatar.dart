import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

/// ユーザーの回答（気分）やアプリ起動時の状態を表す種類
enum AvatarMood {
  startup,     // アプリ起動時・未回答
  veryHappy,   // とっても元気！（ジャンプ＆笑顔）
  calm,        // のんびりしてるよ
  normal,      // 普通
  aLittleBlue, // 少しブルー
  notWell,     // 元気ない
}

/// アプリ全体で共有する「現在のアバターの気分」。
/// アバター回答画面で回答すると更新され、ホーム画面のアバターなどがこれを購読して表情を切り替える。
final ValueNotifier<AvatarMood> currentAvatarMood =
    ValueNotifier<AvatarMood>(AvatarMood.startup);

/// 文字列（'veryHappy' など）から AvatarMood に変換するヘルパー関数
AvatarMood parseAvatarMood(String? moodKey) {
  switch (moodKey) {
    case 'veryHappy':
      return AvatarMood.veryHappy;
    case 'calm':
      return AvatarMood.calm;
    case 'normal':
      return AvatarMood.normal;
    case 'aLittleBlue':
      return AvatarMood.aLittleBlue;
    case 'notWell':
      return AvatarMood.notWell;
    default:
      return AvatarMood.startup;
  }
}

/// 手書きパーツ（10枚）を組み合わせてアニメーションさせるアバターウィジェット
class HandDrawnAvatar extends StatefulWidget {
  /// 現在の気分・状態（起動時 or ユーザーの回答結果）
  final AvatarMood mood;

  /// アバターの表示サイズ
  final double size;

  /// 画像フォルダのパス（環境に合わせて 'assets/' または 'assets/images/' を指定）
  final String assetPrefix;

  const HandDrawnAvatar({
    super.key,
    this.mood = AvatarMood.startup,
    this.size = 240.0,
    this.assetPrefix = 'assets/',
  });

  @override
  State<HandDrawnAvatar> createState() => _HandDrawnAvatarState();
}

class _HandDrawnAvatarState extends State<HandDrawnAvatar>
    with SingleTickerProviderStateMixin {
  late AnimationController _motionController;
  late Animation<double> _verticalOffset;
  late Animation<double> _tiltAngle;

  Timer? _blinkTimer;
  bool _isBlinking = false;

  Timer? _talkTimer;
  double _mouthScaleY = 1.0;

  @override
  void initState() {
    super.initState();

    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _updateAnimationsByMood();
    _scheduleNextBlink();
  }

  @override
  void didUpdateWidget(covariant HandDrawnAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // ユーザーの回答が変わったときに動きと表情を更新する
    if (widget.mood != oldWidget.mood) {
      _updateAnimationsByMood();
    }
  }

  /// 現在の状態（起動時 / 5つの回答）に合わせてアニメーションの動きを変える
  void _updateAnimationsByMood() {
    _talkTimer?.cancel();
    _mouthScaleY = 1.0;

    switch (widget.mood) {
      case AvatarMood.veryHappy:
        // 【とっても元気】大きく弾む・小刻みに揺れる・おしゃべりする
        _motionController.duration = const Duration(milliseconds: 450);
        _verticalOffset = Tween<double>(begin: 0.0, end: -14.0).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeOutBack),
        );
        _tiltAngle = Tween<double>(begin: -0.04, end: 0.04).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        _startTalking();
        break;

      case AvatarMood.calm:
        // 【のんびり】左右にゆったり首をかしげる
        _motionController.duration = const Duration(milliseconds: 2400);
        _verticalOffset = Tween<double>(begin: -2.0, end: 2.0).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        _tiltAngle = Tween<double>(begin: -0.05, end: 0.05).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        break;  

      case AvatarMood.aLittleBlue:
      case AvatarMood.notWell:
        // 【少しブルー / 元気ない】少しうつむき加減でゆっくり呼吸する
        _motionController.duration = const Duration(milliseconds: 2800);
        _verticalOffset = Tween<double>(begin: 4.0, end: 8.0).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        _tiltAngle = Tween<double>(begin: -0.02, end: 0.0).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        break;

      case AvatarMood.startup:
      case AvatarMood.normal:
        // 【アプリ起動時 / 普通】自然な呼吸のような上下の揺れ
        _motionController.duration = const Duration(milliseconds: 1800);
        _verticalOffset = Tween<double>(begin: -3.0, end: 3.0).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        _tiltAngle = Tween<double>(begin: -0.015, end: 0.015).animate(
          CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
        );
        // 起動直後は挨拶のように少しだけ口を動かす
        if (widget.mood == AvatarMood.startup) {
          _startTalking(maxTicks: 8);
        }
        break;
    }

    _motionController.repeat(reverse: true);
  }

  /// ランダムな間隔でまばたきを行う
  void _scheduleNextBlink() {
    final nextBlinkDelay = Duration(milliseconds: 2500 + Random().nextInt(3000));
    _blinkTimer = Timer(nextBlinkDelay, () async {
      if (!mounted) return;
      setState(() => _isBlinking = true);
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      setState(() => _isBlinking = false);
      _scheduleNextBlink();
    });
  }

  /// おしゃべり時の口の縦方向の伸縮率（開いたとき / 閉じたとき）。
  /// 1.0 に近いほど動きが小さくなる。
  static const double _mouthOpenScale = 1.15;
  static const double _mouthCloseScale = 0.92;

  /// 元気がないときの口の縦方向の縮小率。
  static const double _mouthSadScale = 0.85;

  /// 口を伸縮させる基準点。avatar_mouth.png 内の口の中心
  /// （横 約48%、縦 約34%）に合わせ、伸縮しても口の位置がずれないようにする。
  static const Alignment _mouthAnchor = Alignment(-0.04, -0.31);

  /// 口（avatar_mouth.png）を伸縮させておしゃべり表現をする
  void _startTalking({int? maxTicks}) {
    int ticks = 0;
    _talkTimer = Timer.periodic(const Duration(milliseconds: 140), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      ticks++;
      if (maxTicks != null && ticks > maxTicks) {
        timer.cancel();
        setState(() => _mouthScaleY = 1.0);
        return;
      }
      setState(() {
        _mouthScaleY =
            Random().nextBool() ? _mouthOpenScale : _mouthCloseScale;
      });
    });
  }

  @override
  void dispose() {
    _motionController.dispose();
    _blinkTimer?.cancel();
    _talkTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // --- 状態（起動時 / 回答）に応じた目と眉毛の選択 ---
    String eyeFile;
    String eyebrowFile;

    switch (widget.mood) {
      case AvatarMood.veryHappy:
        // とっても元気：にっこり目（eye2）＋ 優しい眉（eyebrow1）
        eyeFile = 'avatar_eye2.png';
        eyebrowFile = 'avatar_eyebrow1.png';
        break;

      case AvatarMood.calm:
      case AvatarMood.normal:
        // のんびり・普通：通常の目（eye1 / まばたき時 eye2）＋ 通常の眉（eyebrow1）
        eyeFile = _isBlinking ? 'avatar_eye2.png' : 'avatar_eye1.png';
        eyebrowFile = 'avatar_eyebrow1.png';
        break;

      case AvatarMood.aLittleBlue:
      case AvatarMood.notWell:
        // 少しブルー・元気ない：伏し目（eye2）＋ 下がり眉（eyebrow2）
        eyeFile = 'avatar_eye2.png';
        eyebrowFile = 'avatar_eyebrow2.png';
        break;

      case AvatarMood.startup:
        // アプリ起動時：通常の目（eye1 / まばたき時 eye2）＋ 通常の眉（eyebrow1）
        eyeFile = _isBlinking ? 'avatar_eye2.png' : 'avatar_eye1.png';
        eyebrowFile = 'avatar_eyebrow1.png';
        break;
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _motionController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, _verticalOffset.value),
            child: Transform.rotate(
              angle: _tiltAngle.value,
              child: child,
            ),
          );
        },
        // 10種類のパーツを下から順番に重ねる
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            // 1. 体・輪郭ベース
            _buildPart('avatar_body.png'),

            // 1.5 ユニフォーム（体の上に着せる）
            _buildPart('avatar_uniform.png'),

            // 2. 髪
            _buildPart('avatar_hair.png'),

            // 3. 口（気分に応じて大きさや動きを少し変える）
            Transform.scale(
              alignment: _mouthAnchor,
              scaleY: (widget.mood == AvatarMood.aLittleBlue ||
                      widget.mood == AvatarMood.notWell)
                  ? _mouthSadScale // 元気がないときは口を少し小さくする
                  : _mouthScaleY,
              child: _buildPart('avatar_mouth.png'),
            ),

            // 4. 鼻
            _buildPart('avatar_nose.png'),

            // 5. 目（起動時と回答時で切り替え）
            _buildPart(eyeFile),

            // 6. 眉毛（起動時と回答時で切り替え）
            _buildPart(eyebrowFile),

            // 7. 帽子（一番手前）
            _buildPart('avatar_cap.png'),
          ],
        ),
      ),
    );
  }

  Widget _buildPart(String fileName) {
    return Image.asset(
      '${widget.assetPrefix}$fileName',
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox.shrink();
      },
    );
  }
}