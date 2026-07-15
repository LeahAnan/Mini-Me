import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'ai_avatar_service.dart';

enum Language { chinese, english }
enum MiniMeExpression { happy, neutral, tired, sad, excited }
enum MiniMeState { healthy, normal, tired, unhealthy, stressed }

/// 从上传照片中提取的视觉特征，用于让Q版形象与照片保持相似性
/// 脸型类型
enum FaceShapeType { round, oval, square, heart, oblong }

/// 发型类型
enum HairStyleType { short, medium, long, bangsCenter, bangsSide, curly, straight, bun, ponytail }

/// 眼睛类型
enum EyeStyleType { round, almond, narrow, wide, droopy }

/// 性别类型
enum Gender { female, male }

/// 从照片提取的特征数据（现实主义3D卡通风格）
class PhotoFeatures {
  /// 基础颜色
  final Color? skinColor;
  final Color? hairColor;
  final Color? clothColor;

  /// 进阶特征 - 脸型
  final FaceShapeType faceShape;
  final double faceWidthRatio; // 脸宽比例 (0.6-1.0)
  final double faceHeightRatio; // 脸高比例 (0.8-1.2)

  /// 进阶特征 - 发型
  final HairStyleType hairStyle;
  final double hairLengthRatio; // 头发长度比例
  final bool hasBangs; // 是否有刘海
  final bool bangsCenter; // 刘海是否中分

  /// 进阶特征 - 眼睛
  final EyeStyleType eyeStyle;
  final double eyeSizeRatio; // 眼睛大小比例 (0.7-1.3)
  final double eyeSpacingRatio; // 眼距比例 (0.8-1.2)
  final double eyeHeightRatio; // 眼睛位置高度比例

  /// 进阶特征 - 鼻子
  final double noseSizeRatio; // 鼻子大小比例
  final double noseHeightRatio; // 鼻子位置比例

  /// 进阶特征 - 嘴巴
  final double mouthWidthRatio; // 嘴巴宽度比例
  final double mouthHeightRatio; // 嘴巴位置比例
  final Color? lipColor; // 嘴唇颜色

  /// 进阶特征 - 其他
  final bool hasGlasses; // 是否有眼镜
  final Color? glassesColor; // 眼镜框颜色
  final double skinBrightness; // 肤色亮度 (0-255)
  final double skinWarmth; // 肤色温暖度 (偏黄/偏粉)
  final Gender gender; // 性别

  /// 肤色采样点（用于渐变）
  final List<Color> skinGradientColors;

  const PhotoFeatures({
    this.skinColor,
    this.hairColor,
    this.clothColor,
    this.faceShape = FaceShapeType.round,
    this.faceWidthRatio = 1.0,
    this.faceHeightRatio = 1.0,
    this.hairStyle = HairStyleType.medium,
    this.hairLengthRatio = 1.0,
    this.hasBangs = true,
    this.bangsCenter = true,
    this.eyeStyle = EyeStyleType.round,
    this.eyeSizeRatio = 1.0,
    this.eyeSpacingRatio = 1.0,
    this.eyeHeightRatio = 1.0,
    this.noseSizeRatio = 1.0,
    this.noseHeightRatio = 1.0,
    this.mouthWidthRatio = 1.0,
    this.mouthHeightRatio = 1.0,
    this.lipColor,
    this.hasGlasses = false,
    this.glassesColor,
    this.skinBrightness = 200,
    this.skinWarmth = 0.5,
    this.gender = Gender.female,
    this.skinGradientColors = const [],
  });

  bool get hasAny => skinColor != null || hairColor != null || clothColor != null;

  /// 女性预设脸型列表（基于参考图）
  static const List<FaceShapeType> _femaleFaceShapes = [
    FaceShapeType.oval,    // 鹅蛋脸（戴眼镜女生）
    FaceShapeType.round,   // 圆脸（丸子头女生）
    FaceShapeType.heart,   // 心形脸（长发女生）
  ];

  /// 男性预设脸型列表（基于参考图）
  static const List<FaceShapeType> _maleFaceShapes = [
    FaceShapeType.square,  // 方脸（西装男性）
    FaceShapeType.oblong,  // 长脸（年轻男性）
    FaceShapeType.oval,    // 鹅蛋脸（斯文男性）
  ];

  /// 女性预设发型列表（基于参考图）
  static const List<HairStyleType> _femaleHairstyles = [
    HairStyleType.bun,           // 丸子头（参考图1、2）
    HairStyleType.long,          // 长直发（参考图3）
    HairStyleType.bangsCenter,   // 中分刘海长发
    HairStyleType.bangsSide,     // 偏分刘海长发
    HairStyleType.ponytail,      // 马尾辫
  ];

  /// 男性预设发型列表（基于参考图）
  static const List<HairStyleType> _maleHairstyles = [
    HairStyleType.short,         // 短发（参考图4）
    HairStyleType.medium,        // 中短发（西装男性）
    HairStyleType.straight,      // 直短发
    HairStyleType.bangsSide,     // 偏分刘海短发
  ];

  /// 女性预设肤色列表（白皙肤色）
  static const List<Color> _femaleSkinColors = [
    Color(0xFFFFF5F0),  // 雪白肤色
    Color(0xFFFFF0E8),  // 白皙肤色
    Color(0xFFFFEBE0),  // 偏粉白皙
    Color(0xFFFFE8DC),  // 暖调白皙
  ];

  /// 男性预设肤色列表（白皙肤色）
  static const List<Color> _maleSkinColors = [
    Color(0xFFFFF5F0),  // 雪白肤色
    Color(0xFFFFF0E8),  // 白皙肤色
    Color(0xFFFFEBE0),  // 偏粉白皙
    Color(0xFFFFE8DC),  // 暖调白皙
  ];

  /// 女性预设发色列表（中国人典型发色：黑色为主）
  static const List<Color> _femaleHairColors = [
    Color(0xFF1A1A1A),  // 纯黑色
    Color(0xFF2D1B0E),  // 深黑色
    Color(0xFF3D2B1E),  // 黑棕色
  ];

  /// 男性预设发色列表（中国人典型发色：黑色为主）
  static const List<Color> _maleHairColors = [
    Color(0xFF1A1A1A),  // 纯黑色
    Color(0xFF2D1B0E),  // 深黑色
    Color(0xFF3D2B1E),  // 黑棕色
  ];

  /// 女性预设衣服颜色列表
  static const List<Color> _femaleClothColors = [
    Color(0xFFFFB7B2),  // 粉色（参考图1）
    Color(0xFFFF6B6B),  // 红色（参考图2）
    Color(0xFF2D2D2D),  // 黑色（参考图3）
    Color(0xFFE84393),  // 玫红色
    Color(0xFFFD79A8),  // 珊瑚色
  ];

  /// 男性预设衣服颜色列表
  static const List<Color> _maleClothColors = [
    Color(0xFF2D3436),  // 深色西装（参考图）
    Color(0xFF636E72),  // 灰色
    Color(0xFF1A1A2E),  // 深蓝色
    Color(0xFF4A69BD),  // 蓝色衬衫
    Color(0xFF2C3E50),  // 深灰色
  ];

  /// 随机生成数字人特征（基于性别）
  static PhotoFeatures random({Gender? gender}) {
    final Random random = Random();
    final selectedGender = gender ?? (random.nextBool() ? Gender.female : Gender.male);

    if (selectedGender == Gender.female) {
      final index = random.nextInt(3);

      switch (index) {
        case 0:
          return PhotoFeatures(
            skinColor: const Color(0xFFFFF5F0),
            hairColor: const Color(0xFF1A1A1A),
            clothColor: const Color(0xFFFFB7B2),
            faceShape: FaceShapeType.oval,
            faceWidthRatio: 0.92,
            faceHeightRatio: 1.05,
            hairStyle: HairStyleType.bun,
            hairLengthRatio: 1.2,
            hasBangs: false,
            bangsCenter: false,
            eyeStyle: EyeStyleType.almond,
            eyeSizeRatio: 1.0,
            eyeSpacingRatio: 1.0,
            eyeHeightRatio: 1.0,
            noseSizeRatio: 1.0,
            noseHeightRatio: 1.0,
            mouthWidthRatio: 1.0,
            mouthHeightRatio: 1.0,
            lipColor: const Color(0xFFE17055),
            hasGlasses: true,
            glassesColor: const Color(0xFF8B8B8B),
            skinBrightness: 0.9,
            skinWarmth: 0.5,
            gender: Gender.female,
            skinGradientColors: [
              const Color(0xFFFFF5F0),
              const Color(0xFFFFEBE0),
              const Color(0xFFFFE4DC),
            ],
          );
        case 1:
          return PhotoFeatures(
            skinColor: const Color(0xFFFFF5F0),
            hairColor: const Color(0xFF1A1A1A),
            clothColor: const Color(0xFF2D2D2D),
            faceShape: FaceShapeType.oval,
            faceWidthRatio: 0.92,
            faceHeightRatio: 1.05,
            hairStyle: HairStyleType.long,
            hairLengthRatio: 1.3,
            hasBangs: false,
            bangsCenter: false,
            eyeStyle: EyeStyleType.almond,
            eyeSizeRatio: 1.0,
            eyeSpacingRatio: 1.0,
            eyeHeightRatio: 1.0,
            noseSizeRatio: 1.0,
            noseHeightRatio: 1.0,
            mouthWidthRatio: 1.0,
            mouthHeightRatio: 1.0,
            lipColor: const Color(0xFFD64545),
            hasGlasses: true,
            glassesColor: const Color(0xFF8B8B8B),
            skinBrightness: 0.9,
            skinWarmth: 0.5,
            gender: Gender.female,
            skinGradientColors: [
              const Color(0xFFFFF5F0),
              const Color(0xFFFFEBE0),
              const Color(0xFFFFE4DC),
            ],
          );
        case 2:
        default:
          return PhotoFeatures(
            skinColor: const Color(0xFFFFF5F0),
            hairColor: const Color(0xFF1A1A1A),
            clothColor: const Color(0xFFFF6B6B),
            faceShape: FaceShapeType.oval,
            faceWidthRatio: 0.92,
            faceHeightRatio: 1.05,
            hairStyle: HairStyleType.bun,
            hairLengthRatio: 1.2,
            hasBangs: true,
            bangsCenter: true,
            eyeStyle: EyeStyleType.almond,
            eyeSizeRatio: 1.0,
            eyeSpacingRatio: 1.0,
            eyeHeightRatio: 1.0,
            noseSizeRatio: 1.0,
            noseHeightRatio: 1.0,
            mouthWidthRatio: 1.0,
            mouthHeightRatio: 1.0,
            lipColor: const Color(0xFFE05050),
            hasGlasses: true,
            glassesColor: const Color(0xFF3D3D3D),
            skinBrightness: 0.9,
            skinWarmth: 0.5,
            gender: Gender.female,
            skinGradientColors: [
              const Color(0xFFFFF5F0),
              const Color(0xFFFFEBE0),
              const Color(0xFFFFE4DC),
            ],
          );
      }
    } else {
      return PhotoFeatures(
        skinColor: const Color(0xFFF5F0E8),
        hairColor: const Color(0xFF1A1A1A),
        clothColor: const Color(0xFF2D3436),
        faceShape: FaceShapeType.oval,
        faceWidthRatio: 0.95,
        faceHeightRatio: 1.02,
        hairStyle: HairStyleType.short,
        hairLengthRatio: 0.5,
        hasBangs: false,
        bangsCenter: false,
        eyeStyle: EyeStyleType.almond,
        eyeSizeRatio: 0.95,
        eyeSpacingRatio: 1.0,
        eyeHeightRatio: 1.0,
        noseSizeRatio: 1.1,
        noseHeightRatio: 1.1,
        mouthWidthRatio: 1.0,
        mouthHeightRatio: 0.9,
        lipColor: const Color(0xFFC4A574),
        hasGlasses: false,
        glassesColor: null,
        skinBrightness: 0.85,
        skinWarmth: 0.55,
        gender: Gender.male,
        skinGradientColors: [
          const Color(0xFFF5F0E8),
          const Color(0xFFEBE4D8),
          const Color(0xFFE0D9CB),
        ],
      );
    }
  }

  /// 创建带有分析结果的增强版特征
  PhotoFeatures copyWith({
    Color? skinColor,
    Color? hairColor,
    Color? clothColor,
    FaceShapeType? faceShape,
    double? faceWidthRatio,
    double? faceHeightRatio,
    HairStyleType? hairStyle,
    double? hairLengthRatio,
    bool? hasBangs,
    bool? bangsCenter,
    EyeStyleType? eyeStyle,
    double? eyeSizeRatio,
    double? eyeSpacingRatio,
    double? eyeHeightRatio,
    double? noseSizeRatio,
    double? noseHeightRatio,
    double? mouthWidthRatio,
    double? mouthHeightRatio,
    Color? lipColor,
    bool? hasGlasses,
    Color? glassesColor,
    double? skinBrightness,
    double? skinWarmth,
    Gender? gender,
    List<Color>? skinGradientColors,
  }) {
    return PhotoFeatures(
      skinColor: skinColor ?? this.skinColor,
      hairColor: hairColor ?? this.hairColor,
      clothColor: clothColor ?? this.clothColor,
      faceShape: faceShape ?? this.faceShape,
      faceWidthRatio: faceWidthRatio ?? this.faceWidthRatio,
      faceHeightRatio: faceHeightRatio ?? this.faceHeightRatio,
      hairStyle: hairStyle ?? this.hairStyle,
      hairLengthRatio: hairLengthRatio ?? this.hairLengthRatio,
      hasBangs: hasBangs ?? this.hasBangs,
      bangsCenter: bangsCenter ?? this.bangsCenter,
      eyeStyle: eyeStyle ?? this.eyeStyle,
      eyeSizeRatio: eyeSizeRatio ?? this.eyeSizeRatio,
      eyeSpacingRatio: eyeSpacingRatio ?? this.eyeSpacingRatio,
      eyeHeightRatio: eyeHeightRatio ?? this.eyeHeightRatio,
      noseSizeRatio: noseSizeRatio ?? this.noseSizeRatio,
      noseHeightRatio: noseHeightRatio ?? this.noseHeightRatio,
      mouthWidthRatio: mouthWidthRatio ?? this.mouthWidthRatio,
      mouthHeightRatio: mouthHeightRatio ?? this.mouthHeightRatio,
      lipColor: lipColor ?? this.lipColor,
      hasGlasses: hasGlasses ?? this.hasGlasses,
      glassesColor: glassesColor ?? this.glassesColor,
      skinBrightness: skinBrightness ?? this.skinBrightness,
      skinWarmth: skinWarmth ?? this.skinWarmth,
      gender: gender ?? this.gender,
      skinGradientColors: skinGradientColors ?? this.skinGradientColors,
    );
  }
}

/// 经络疏通项目，含名称、描述、以及后续预留的多媒体选项
class MeridianItem {
  final String nameCn;
  final String nameEn;
  final String descCn;
  final String descEn;
  final IconData icon;
  final bool hasGuide;         // 是否已提供图文指南
  final bool hasAudio;         // 是否已提供语音带练
  final bool hasVideo;         // 是否已提供视频展示
  final bool hasCoach;         // 是否已提供私人顾问带教

  const MeridianItem({
    required this.nameCn,
    required this.nameEn,
    required this.descCn,
    required this.descEn,
    required this.icon,
    this.hasGuide = false,
    this.hasAudio = false,
    this.hasVideo = false,
    this.hasCoach = false,
  });
}

/// 一条生活方式指南，含 4 级梯度（1=尚未开始 → 4=接近理想）
class LifestyleGuideline {
  final int id;
  final String titleCn;
  final String titleEn;
  final String targetCn;
  final String targetEn;
  final IconData icon;
  final Color color;

  /// 4 个阶段的描述（中/英），索引 0..3 对应阶段 1..4
  final List<String> levelsCn;
  final List<String> levelsEn;

  /// 每个阶段对应的"下一步"引导（中/英）
  final List<String> nextStepCn;
  final List<String> nextStepEn;

  /// 经络项目列表（仅第3条"疏通经络"有数据）
  final List<MeridianItem>? meridianItems;

  const LifestyleGuideline({
    required this.id,
    required this.titleCn,
    required this.titleEn,
    required this.targetCn,
    required this.targetEn,
    required this.icon,
    required this.color,
    required this.levelsCn,
    required this.levelsEn,
    required this.nextStepCn,
    required this.nextStepEn,
    this.meridianItems,
  });
}

/// 13 条养生原则，每条 4 级梯度
const List<LifestyleGuideline> kLifestyleGuidelines = [
  LifestyleGuideline(
    id: 1,
    titleCn: '节欲葆精', titleEn: 'Restrain Desires',
    targetCn: '尽量少过性生活（节欲），保精养气', targetEn: 'Minimize sexual activity to conserve vitality',
    icon: Icons.spa, color: Color(0xFFA29BFE),
    levelsCn: ['尚未留意节制', '有所节制', '明显减少', '已节欲葆精'],
    levelsEn: ['Not mindful yet', 'Some restraint', 'Significantly reduced', 'Near ideal'],
    nextStepCn: ['先觉察自己的频率，不必立刻改变', '尝试延长间隔，给身体恢复时间', '继续减少，感受精力的变化', '已达到理想状态，继续保持！'],
    nextStepEn: ['Just notice frequency first', 'Extend intervals, let body recover', 'Keep reducing, feel the energy', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 2,
    titleCn: '早起温水', titleEn: 'Early Rise & Warm Water',
    targetCn: '5-6点起床，先喝100mL温水唤醒脾胃', targetEn: 'Rise 5-6am, drink 100mL warm water to wake digestion',
    icon: Icons.wb_sunny, color: Color(0xFFFDCB6E),
    levelsCn: ['经常赖床晚起', '7点前起床', '6点前起床', '5-6点起+温水'],
    levelsEn: ['Often sleep in', 'Up before 7am', 'Up before 6am', '5-6am + warm water'],
    nextStepCn: ['尝试比平时早起15分钟', '把起床时间提前到6点半', '起床后喝100mL温水', '已达到理想状态，继续保持！'],
    nextStepEn: ['Try waking 15 min earlier', 'Move wake time to 6:30am', 'Drink 100mL warm water on rising', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 3,
    titleCn: '疏通经络', titleEn: 'Meridian疏通',
    targetCn: '跳绳疏通、经络疏通（八段锦、拉伸操、胃经疏通、夹颈关疏通、瑜伽等）、打坐（尽量双盘）', targetEn: 'Jump rope for meridian, stretching, Baduanjin, stomach meridian, neck meridian, yoga, meditation (preferably double lotus)',
    icon: Icons.accessibility_new, color: Color(0xFF00B894),
    levelsCn: ['不锻炼', '偶尔跳绳/拉伸', '经常跳绳+经络疏通', '全套经络疏通+打坐'],
    levelsEn: ['No exercise', 'Occasional jump/stretch', 'Regular jump + meridian', 'Full routine + meditation'],
    nextStepCn: ['从每天100个跳绳或5分钟拉伸开始', '加入八段锦和胃经疏通', '尝试夹颈关疏通和瑜伽', '加入打坐，尽量双盘！'],
    nextStepEn: ['Start with 100 jumps or 5 min stretch', 'Add Baduanjin & stomach meridian', 'Try neck meridian & yoga', 'Add meditation, preferably double lotus!'],
    meridianItems: [
      MeridianItem(
        nameCn: '跳绳疏通', nameEn: 'Jump Rope',
        descCn: '每天跳绳1000个，通过跳跃震动全身经络，促进气血循环（坚持半年后可停）', descEn: '1000 jumps daily, vibration clears meridians, promotes qi and blood flow (stop after 6 months)',
        icon: Icons.fitness_center, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '八段锦', nameEn: 'Baduanjin',
        descCn: '传统养生功法，通过八个动作调理气血、疏通经络、强健筋骨', descEn: 'Traditional wellness exercise, 8 movements to regulate qi and blood',
        icon: Icons.accessibility_new, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '拉伸操', nameEn: 'Stretching',
        descCn: '全身拉伸，放松肌肉筋膜，缓解僵硬，为经络疏通打基础', descEn: 'Full body stretching, relax fascia, relieve stiffness',
        icon: Icons.straighten, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '胃经疏通', nameEn: 'Stomach Meridian',
        descCn: '按摩、拍打胃经沿线，促进脾胃运化，改善消化吸收', descEn: 'Massage and tap stomach meridian, improve digestion',
        icon: Icons.restaurant, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '夹颈关疏通', nameEn: 'Neck Meridian',
        descCn: '疏通颈部经络，缓解颈椎压力，改善头部供血供氧', descEn: 'Clear neck meridians, relieve cervical pressure, improve blood flow to head',
        icon: Icons.account_circle, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '瑜伽', nameEn: 'Yoga',
        descCn: '通过体式拉伸和呼吸调节，平衡身心，疏通经络', descEn: 'Asanas and breathwork, balance body and mind',
        icon: Icons.spa, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
      MeridianItem(
        nameCn: '打坐', nameEn: 'Meditation',
        descCn: '静坐冥想，尽量双盘，静心养神，疏通任督二脉', descEn: 'Sitting meditation, preferably double lotus, calm mind',
        icon: Icons.self_improvement, hasGuide: true, hasAudio: false, hasVideo: false, hasCoach: false,
      ),
    ],
  ),
  LifestyleGuideline(
    id: 4,
    titleCn: '早吃早餐', titleEn: 'Early Breakfast',
    targetCn: '7点前吃早餐（馒头、面条、粥、藕粉）', targetEn: 'Breakfast before 7am (steamed bun, noodles, porridge, lotus root)',
    icon: Icons.breakfast_dining, color: Color(0xFFE17055),
    levelsCn: ['不吃早餐', '8点前吃', '7点前吃', '7点前+温食'],
    levelsEn: ['Skip breakfast', 'Eat by 8am', 'Eat by 7am', 'Before 7am + warm food'],
    nextStepCn: ['即使吃点也好，养成吃早餐习惯', '把早餐时间提前到7点半', '选择粥、面条等温热食物', '已达到理想状态，继续保持！'],
    nextStepEn: ['Eat something, build the habit', 'Move breakfast to 7:30am', 'Choose warm porridge or noodles', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 5,
    titleCn: '七分饱', titleEn: 'Eat to 70% Full',
    targetCn: '吃5分饱（最多7分），细嚼慢咽，低于体温不吃，超过50度不吃', targetEn: '50% full (max 70%), chew slowly, food 37-50°C only',
    icon: Icons.restaurant, color: Color(0xFFFF9A8B),
    levelsCn: ['经常吃撑', '8分饱', '7分饱', '5分饱+适温'],
    levelsEn: ['Often overeat', '80% full', '70% full', '50% full + right temp'],
    nextStepCn: ['每顿少吃一口，留点余地', '吃到8分饱就停', '细嚼慢咽，感受饱腹信号', '已达到理想状态，继续保持！'],
    nextStepEn: ['Eat one bite less each meal', 'Stop at 80% full', 'Chew slowly, feel fullness', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 6,
    titleCn: '适量饮水', titleEn: 'Mindful Drinking',
    targetCn: '每天1000mL以内（37-45℃），一次不超过200mL，不渴不喝', targetEn: 'Under 1000mL/day (37-45°C), max 200mL/sip, drink only when thirsty',
    icon: Icons.opacity, color: Color(0xFF0984E3),
    levelsCn: ['随意乱喝', '渴了才喝', '温水小口', '1000mL内+适温'],
    levelsEn: ['Drinking randomly', 'Only when thirsty', 'Warm water, small sips', 'Under 1000mL + warm'],
    nextStepCn: ['先做到不渴不喝', '改喝温水，避免冰水', '一次小口200mL以内', '已达到理想状态，继续保持！'],
    nextStepEn: ['Start: drink only when thirsty', 'Switch to warm water', 'Small sips under 200mL', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 7,
    titleCn: '严格忌口', titleEn: 'Strict Abstinence',
    targetCn: '不抽烟、不喝酒，少吃水果', targetEn: 'No smoking, no alcohol, less fruit',
    icon: Icons.no_drinks, color: Color(0xFFD63031),
    levelsCn: ['抽烟喝酒', '减少烟酒', '已戒一项', '全戒+少水果'],
    levelsEn: ['Smoke & drink', 'Reduced', 'Quit one', 'Quit all + less fruit'],
    nextStepCn: ['先减少频率，不必立刻戒断', '继续减少，向戒断靠拢', '尝试戒掉另一项', '已达到理想状态，继续保持！'],
    nextStepEn: ['Reduce frequency first', 'Keep cutting down', 'Try quitting the other', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 8,
    titleCn: '午时午休', titleEn: 'Noon Rest',
    targetCn: '午时前吃午饭，午时午睡1小时', targetEn: 'Lunch before noon, nap 1 hour at noon',
    icon: Icons.bedtime, color: Color(0xFF74B9FF),
    levelsCn: ['不午休', '短暂休息', '午时前午饭', '午时前+午睡1h'],
    levelsEn: ['No nap', 'Brief rest', 'Lunch before noon', 'Before noon + 1h nap'],
    nextStepCn: ['尝试午时闭目养神5分钟', '把午饭时间提前到12点前', '午睡延长到30分钟', '已达到理想状态，继续保持！'],
    nextStepEn: ['Try 5 min eye rest at noon', 'Move lunch before 12pm', 'Extend nap to 30 min', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 9,
    titleCn: '过午不食', titleEn: 'No Eating After Noon',
    targetCn: '日落前2小时解决吃饭，落山后不吃，落山2小时后不喝水，落山3小时内入睡', targetEn: 'Eat before 2h pre-sunset, no food after, no water 2h after, sleep within 3h',
    icon: Icons.nights_stay, color: Color(0xFF2D3436),
    levelsCn: ['晚吃晚睡', '18点前吃', '日落前吃', '过午不食+早睡'],
    levelsEn: ['Late eat & sleep', 'Eat by 6pm', 'Eat before sunset', 'Fast + early sleep'],
    nextStepCn: ['把晚餐提前到19点', '18点前吃完晚餐', '日落后不再进食', '已达到理想状态，继续保持！'],
    nextStepEn: ['Move dinner to 7pm', 'Finish dinner by 6pm', 'No food after sunset', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 10,
    titleCn: '避风保暖', titleEn: 'Avoid Wind & Cold',
    targetCn: '尽量不吹空调风扇（空调27℃+长裤长袖长袜）', targetEn: 'Avoid AC/fan (AC 27°C + long sleeves, pants, socks)',
    icon: Icons.ac_unit, color: Color(0xFF81C784),
    levelsCn: ['常吹空调', '减少使用', '27℃+长袖', '不吹空调'],
    levelsEn: ['AC always on', 'Reduced use', '27°C + long sleeves', 'No AC'],
    nextStepCn: ['把空调温度调高到27℃', '避免直接对着吹', '穿长裤长袖长袜保暖', '已达到理想状态，继续保持！'],
    nextStepEn: ['Set AC to 27°C', 'Avoid direct airflow', 'Wear long sleeves & socks', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 11,
    titleCn: '少用或停用护肤品', titleEn: 'Reduce or Stop Skincare',
    targetCn: '少用或停用一切护肤品、化妆品、保健品（爽肤水、面膜、洗面奶、防晒霜、纯露）', targetEn: 'Reduce or stop all skincare, cosmetics, supplements',
    icon: Icons.face_retouching_off, color: Color(0xFFB08CFF),
    levelsCn: ['多种护肤品', '减少使用', '仅基础清洁', '全停用'],
    levelsEn: ['Many products', 'Reduced', 'Basic cleanse only', 'All stopped'],
    nextStepCn: ['先停用面膜和精华', '逐步减少护肤品种类', '只用清水洗脸', '已达到理想状态，继续保持！'],
    nextStepEn: ['Stop masks & serums first', 'Reduce product types', 'Wash with water only', 'Reached ideal state, keep it up!'],
  ),
  LifestyleGuideline(
    id: 12,
    titleCn: '修心向善', titleEn: 'Cultivate Kindness',
    targetCn: '修善心，少说话，不生气，不执念，不计较得失，待人真诚，多行善事', targetEn: 'Kind heart, less talk, no anger, no attachment, be sincere, do good',
    icon: Icons.favorite, color: Color(0xFFE84393),
    levelsCn: ['易怒计较', '偶尔波动', '较平和', '善心常在'],
    levelsEn: ['Easily angered', 'Some ups & downs', 'Fairly peaceful', 'Kindness constant'],
    nextStepCn: ['生气前先深呼吸3次', '练习不计较得失', '少说话，多倾听', '已达到理想状态，继续保持！'],
    nextStepEn: ['Breathe 3x before anger', 'Practice non-attachment', 'Talk less, listen more', 'Reached ideal state, keep it up!'],
  ),
];

class AppLocalizations {
  final Language language;
  AppLocalizations(this.language);

  String get createAvatar => language == Language.chinese ? '创建形象' : 'Create Avatar';
  String get uploadPhoto => language == Language.chinese ? '上传照片' : 'Upload Photo';
  String get generating => language == Language.chinese ? '正在生成...' : 'Generating...';
  String get generatingSubtitle => language == Language.chinese ? 'AI正在为你打造专属Mini Me' : 'AI is crafting your Mini Me';
  String get selectStyle => language == Language.chinese ? '选择风格' : 'Select Style';
  String get styleCute => language == Language.chinese ? '可爱' : 'Cute';
  String get styleCool => language == Language.chinese ? '帅气' : 'Cool';
  String get styleGentle => language == Language.chinese ? '温柔' : 'Gentle';
  String get confirm => language == Language.chinese ? '确认' : 'Confirm';
  String get avatarCreated => language == Language.chinese ? '形象创建成功！' : 'Avatar created!';
  
  String get foodRecognition => language == Language.chinese ? '拍照识别' : 'Photo Scan';
  String get takePhoto => language == Language.chinese ? '拍照' : 'Take Photo';
  String get fromGallery => language == Language.chinese ? '从相册选择' : 'From Gallery';
  String get recognizing => language == Language.chinese ? '识别中...' : 'Recognizing...';
  String get recognitionResult => language == Language.chinese ? '识别结果' : 'Result';
  String get calories => language == Language.chinese ? '热量' : 'Calories';
  String get protein => language == Language.chinese ? '蛋白质' : 'Protein';
  String get carbs => language == Language.chinese ? '碳水' : 'Carbs';
  String get fat => language == Language.chinese ? '脂肪' : 'Fat';
  String get addRecord => language == Language.chinese ? '添加记录' : 'Add Record';
  String get accuracy => language == Language.chinese ? '识别准确率' : 'Accuracy';
  
  String get chatWithMiniMe => language == Language.chinese ? '和Mini Me聊天' : 'Chat with Mini Me';
  String get typeMessage => language == Language.chinese ? '输入消息...' : 'Type a message...';
  String get send => language == Language.chinese ? '发送' : 'Send';
  
  String get healthStatus => language == Language.chinese ? '健康状态' : 'Health Status';
  String get darkCircles => language == Language.chinese ? '黑眼圈' : 'Dark Circles';
  String get complexion => language == Language.chinese ? '气色' : 'Complexion';
  String get expression => language == Language.chinese ? '表情' : 'Expression';
  String get energy => language == Language.chinese ? '活力' : 'Energy';
  String get posture => language == Language.chinese ? '体态' : 'Posture';
  
  String get sleep => language == Language.chinese ? '睡眠' : 'Sleep';
  String get sleepHours => language == Language.chinese ? '睡眠时长' : 'Sleep Hours';
  String get sleepQuality => language == Language.chinese ? '睡眠质量' : 'Sleep Quality';
  String get diet => language == Language.chinese ? '饮食' : 'Diet';
  String get exercise => language == Language.chinese ? '运动' : 'Exercise';
  String get exerciseMinutes => language == Language.chinese ? '运动时长' : 'Exercise Minutes';
  String get exerciseType => language == Language.chinese ? '运动类型' : 'Exercise Type';
  String get stress => language == Language.chinese ? '压力' : 'Stress';
  String get stressLevel => language == Language.chinese ? '压力水平' : 'Stress Level';
  String get mood => language == Language.chinese ? '情绪' : 'Mood';
  String get moodLevel => language == Language.chinese ? '情绪状态' : 'Mood Level';
  String get water => language == Language.chinese ? '喝水' : 'Water';
  String get days => language == Language.chinese ? '天' : 'Days';
  String get dietScore => language == Language.chinese ? '饮食评分' : 'Diet Score';
  String get exerciseScore => language == Language.chinese ? '运动评分' : 'Exercise Score';
  String get stressScore => language == Language.chinese ? '压力评分' : 'Stress Score';
  String get moodScore => language == Language.chinese ? '情绪评分' : 'Mood Score';
  
  String get home => language == Language.chinese ? '首页' : 'Home';
  String get record => language == Language.chinese ? '记录' : 'Record';
  String get chat => language == Language.chinese ? '聊天' : 'Chat';
  String get advice => language == Language.chinese ? '健康养成' : 'Health Cultivation';
  String get profile => language == Language.chinese ? '我的' : 'Profile';
  
  String get goodMorning => language == Language.chinese ? '早上好！☀️' : 'Good Morning! ☀️';
  String get goodAfternoon => language == Language.chinese ? '下午好！🌤️' : 'Good Afternoon! 🌤️';
  String get goodEvening => language == Language.chinese ? '晚上好！🌙' : 'Good Evening! 🌙';
  String get goodNight => language == Language.chinese ? '晚安！💤' : 'Good Night! 💤';
  
  String get healthScore => language == Language.chinese ? '健康评分' : 'Health Score';
  String get today => language == Language.chinese ? '今日' : "Today";
  String get streak => language == Language.chinese ? '连续天数' : 'Streak';
  
  String get todayStatus => language == Language.chinese ? '今日状态' : 'Today\'s Status';
  String get statusHealthy => language == Language.chinese ? '状态很棒！' : 'Feeling great!';
  String get statusNormal => language == Language.chinese ? '还不错' : 'Doing okay';
  String get statusTired => language == Language.chinese ? '有点累了' : 'A bit tired';
  String get statusUnhealthy => language == Language.chinese ? '需要注意' : 'Need attention';
  String get statusStressed => language == Language.chinese ? '压力山大' : 'Stressed out';

  String get healthAdvice => language == Language.chinese ? '健康建议' : 'Health Advice';
  String get personalizedGoal => language == Language.chinese ? '我的目标' : 'My Goal';
  String get enterGoal => language == Language.chinese ? '写下你想要的状态或改变...' : 'Write your desired state or change...';
  String get generateAdvice => language == Language.chinese ? '生成个性化建议' : 'Generate Personalized Advice';
  String get contactHuman => language == Language.chinese ? '联系人工顾问' : 'Contact Human Advisor';
  String get contactHumanDesc => language == Language.chinese ? '需要更专业的建议？' : 'Need more professional advice?';
  String get todayAnalysis => language == Language.chinese ? '今日分析' : 'Today\'s Analysis';
  String get dietAdvice => language == Language.chinese ? '饮食建议' : 'Diet Advice';
  String get exerciseAdvice => language == Language.chinese ? '运动建议' : 'Exercise Advice';
  String get stressAdvice => language == Language.chinese ? '压力调节' : 'Stress Relief';
  String get moodAdvice => language == Language.chinese ? '情绪管理' : 'Mood Management';
  String get overallScore => language == Language.chinese ? '综合评分' : 'Overall Score';
  String get improving => language == Language.chinese ? '进步中' : 'Improving';
  String get keepGoing => language == Language.chinese ? '继续保持' : 'Keep Going';
  String get needAttention => language == Language.chinese ? '需要关注' : 'Needs Attention';

  // 生活方式指南（13条养生建议，梯度化展示）
  String get lifestyleGuide => language == Language.chinese ? '生活方式指南' : 'Lifestyle Guide';
  String get lifestyleGuideSubtitle => language == Language.chinese ? '12条养生原则 · 循序渐进，不必强求' : '12 wellness principles · gradual, no pressure';
  String get currentLevel => language == Language.chinese ? '当前阶段' : 'Current Stage';
  String get targetState => language == Language.chinese ? '理想状态' : 'Ideal State';
  String get nextStep => language == Language.chinese ? '下一步建议' : 'Next Step';
  String get level1 => language == Language.chinese ? '尚未开始' : 'Not started';
  String get level2 => language == Language.chinese ? '初步尝试' : 'Beginning';
  String get level3 => language == Language.chinese ? '经常做到' : 'Regular';
  String get level4 => language == Language.chinese ? '接近理想' : 'Near ideal';
  String get tapToAdjust => language == Language.chinese ? '点击调整你的阶段' : 'Tap to adjust your stage';
  String get alreadyIdeal => language == Language.chinese ? '已达到理想状态，继续保持！' : 'Reached ideal state, keep it up!';

  // 游戏闯关模式
  String get startGame => language == Language.chinese ? '开始闯关' : 'Start Journey';
  String get gameIntroTitle => language == Language.chinese ? '欢迎来到健康闯关！' : 'Welcome to Health Journey!';
  String get gameIntroMsg => language == Language.chinese ? '我是你的健康伙伴Mini Me！让我们一起探索你的生活方式，找到最适合你的改进方向吧~' : 'Hi! I am Mini Me, your health companion! Let\'s explore your lifestyle together and find the best improvement path for you~';
  String get gameReady => language == Language.chinese ? '准备好了吗？' : 'Are you ready?';
  String get gameQuestionIntro => language == Language.chinese ? '好的！让我先了解一下你的情况...' : 'Great! Let me learn about your current situation first...';
  String get gameQuestionPrefix => language == Language.chinese ? '对于' : 'For';
  String get gameQuestionSuffix => language == Language.chinese ? '，你目前能做到什么程度？' : ', how well can you currently do it?';
  String get gameConfirmLevel => language == Language.chinese ? '确认这个程度' : 'Confirm this level';
  String get gameNext => language == Language.chinese ? '下一条' : 'Next';
  String get gameDone => language == Language.chinese ? '太棒了！你已完成所有自评~' : 'Awesome! You completed all self-assessments!';
  String get gameAnalyzing => language == Language.chinese ? '正在分析你的情况，生成专属建议...' : 'Analyzing your situation, generating personalized advice...';
  String get gamePlanTitle => language == Language.chinese ? '你的专属改进计划' : 'Your Personalized Improvement Plan';
  String get gamePlanMsg => language == Language.chinese ? '根据你的情况，我为你制定了以下每日改进计划，每天只需要完成1-3条就好！' : 'Based on your situation, I\'ve created the following daily improvement plan. Just complete 1-3 items each day!';
  String get gameSelectPlan => language == Language.chinese ? '点击选择你今天想挑战的项目（最多3个）' : 'Tap to select items you want to challenge today (max 3)';
  String get gameStartToday => language == Language.chinese ? '开始今日挑战' : 'Start Today\'s Challenge';
  String get gameDailyTitle => language == Language.chinese ? '今日挑战' : 'Today\'s Challenge';
  String get gameCompleteOne => language == Language.chinese ? '完成一项！继续加油~' : 'One done! Keep going~';
  String get gameAllDone => language == Language.chinese ? '🎉 恭喜！今天的挑战全部完成！' : '🎉 Congratulations! You completed today\'s challenge!';
  String get gameRewardMsg => language == Language.chinese ? '我也变得更有活力了！谢谢你的努力~' : 'I feel more energetic too! Thank you for your effort~';
  String get gameContinue => language == Language.chinese ? '明天继续' : 'Continue Tomorrow';
  String get gameAgain => language == Language.chinese ? '再来一次' : 'Play Again';
  String get gameRetry => language == Language.chinese ? '重新开始' : 'Restart';
}

class HealthData {
  double sleepHours = 7.0;
  int sleepQuality = 70;
  int calories = 1800;
  int waterMl = 1500;
  int vegetableServings = 3;
  int fruitServings = 2;
  int exerciseMinutes = 30;
  int stressLevel = 3;
  int moodLevel = 4;
  bool hasSleptWell = true;
  bool hasEatenWell = true;
}

class FoodItem {
  final String name;
  final String nameEn;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final String category;

  FoodItem({
    required this.name,
    required this.nameEn,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.category,
  });
}

class MiniMeAvatar {
  MiniMeExpression expression = MiniMeExpression.happy;
  MiniMeState state = MiniMeState.healthy;
  int darkCircleLevel = 0;
  int complexionLevel = 5;
  int energyLevel = 8;
  int postureLevel = 7;

  /// 由上传照片提取的特征色，运行期为空表示尚未创建或未提取到
  Color? photoSkinColor;
  Color? photoHairColor;
  Color? photoClothColor;

  /// 完整的照片特征数据（包含脸型、发型、眼睛等详细特征）
  PhotoFeatures? photoFeatures;

  /// 将照片特征应用到头像
  void applyPhotoFeatures(PhotoFeatures features) {
    photoSkinColor = features.skinColor;
    photoHairColor = features.hairColor;
    photoClothColor = features.clothColor;
    photoFeatures = features;
  }
}


class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime time;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
  });
}

final List<FoodItem> chineseDishes = [
  FoodItem(name: '红烧肉', nameEn: 'Braised Pork', calories: 450, protein: 25, carbs: 15, fat: 35, category: '肉类'),
  FoodItem(name: '宫保鸡丁', nameEn: 'Kung Pao Chicken', calories: 320, protein: 28, carbs: 20, fat: 18, category: '肉类'),
  FoodItem(name: '糖醋里脊', nameEn: 'Sweet & Sour Pork', calories: 380, protein: 22, carbs: 35, fat: 20, category: '肉类'),
  FoodItem(name: '麻婆豆腐', nameEn: 'Mapo Tofu', calories: 280, protein: 18, carbs: 15, fat: 18, category: '豆制品'),
  FoodItem(name: '鱼香肉丝', nameEn: 'Fish Fragrant Pork', calories: 350, protein: 24, carbs: 22, fat: 20, category: '肉类'),
  FoodItem(name: '水煮鱼', nameEn: 'Sichuan Boiled Fish', calories: 380, protein: 35, carbs: 12, fat: 22, category: '鱼类'),
  FoodItem(name: '清蒸鲈鱼', nameEn: 'Steamed Sea Bass', calories: 180, protein: 32, carbs: 2, fat: 5, category: '鱼类'),
  FoodItem(name: '北京烤鸭', nameEn: 'Peking Duck', calories: 420, protein: 28, carbs: 20, fat: 28, category: '肉类'),
  FoodItem(name: '扬州炒饭', nameEn: 'Yangzhou Fried Rice', calories: 380, protein: 12, carbs: 55, fat: 12, category: '主食'),
  FoodItem(name: '担担面', nameEn: 'Dandan Noodles', calories: 420, protein: 18, carbs: 55, fat: 15, category: '主食'),
  FoodItem(name: '兰州拉面', nameEn: 'Lanzhou Noodles', calories: 450, protein: 22, carbs: 60, fat: 12, category: '主食'),
  FoodItem(name: '小笼包', nameEn: 'Xiaolongbao', calories: 250, protein: 12, carbs: 28, fat: 10, category: '面点'),
  FoodItem(name: '饺子', nameEn: 'Dumplings', calories: 280, protein: 15, carbs: 32, fat: 10, category: '面点'),
  FoodItem(name: '包子', nameEn: 'Steamed Buns', calories: 220, protein: 8, carbs: 38, fat: 5, category: '面点'),
  FoodItem(name: '煎饼果子', nameEn: 'Jianbing', calories: 350, protein: 12, carbs: 45, fat: 15, category: '早餐'),
  FoodItem(name: '豆浆油条', nameEn: 'Soy Milk & Fritters', calories: 380, protein: 15, carbs: 40, fat: 18, category: '早餐'),
  FoodItem(name: '皮蛋瘦肉粥', nameEn: 'Congee with Pork', calories: 180, protein: 12, carbs: 25, fat: 5, category: '粥类'),
  FoodItem(name: '白粥', nameEn: 'Plain Congee', calories: 80, protein: 2, carbs: 18, fat: 0, category: '粥类'),
  FoodItem(name: '麻辣烫', nameEn: 'Malatang', calories: 400, protein: 20, carbs: 30, fat: 22, category: '小吃'),
  FoodItem(name: '螺蛳粉', nameEn: 'Luosifen', calories: 380, protein: 15, carbs: 50, fat: 14, category: '主食'),
  FoodItem(name: '火锅', nameEn: 'Hot Pot', calories: 600, protein: 35, carbs: 40, fat: 35, category: '特色'),
  FoodItem(name: '烧烤', nameEn: 'BBQ', calories: 450, protein: 30, carbs: 15, fat: 30, category: '小吃'),
  FoodItem(name: '番茄炒蛋', nameEn: 'Tomato Egg', calories: 180, protein: 12, carbs: 10, fat: 12, category: '素菜'),
  FoodItem(name: '炒青菜', nameEn: 'Stir-fried Greens', calories: 80, protein: 3, carbs: 8, fat: 5, category: '素菜'),
  FoodItem(name: '地三鲜', nameEn: 'Di San Xian', calories: 220, protein: 5, carbs: 25, fat: 12, category: '素菜'),
  FoodItem(name: '凉拌黄瓜', nameEn: 'Cucumber Salad', calories: 50, protein: 2, carbs: 6, fat: 3, category: '凉菜'),
  FoodItem(name: '口水鸡', nameEn: 'Saliva Chicken', calories: 280, protein: 28, carbs: 8, fat: 16, category: '凉菜'),
  FoodItem(name: '回锅肉', nameEn: 'Twice Cooked Pork', calories: 480, protein: 25, carbs: 12, fat: 38, category: '肉类'),
  FoodItem(name: '东坡肉', nameEn: 'Dongpo Pork', calories: 520, protein: 22, carbs: 18, fat: 42, category: '肉类'),
  FoodItem(name: '佛跳墙', nameEn: 'Buddha Jumps', calories: 380, protein: 28, carbs: 15, fat: 25, category: '特色'),
  FoodItem(name: '白切鸡', nameEn: 'Poached Chicken', calories: 200, protein: 30, carbs: 2, fat: 8, category: '肉类'),
  FoodItem(name: '文昌鸡', nameEn: 'Wenchang Chicken', calories: 220, protein: 28, carbs: 5, fat: 10, category: '肉类'),
  FoodItem(name: '盐焗鸡', nameEn: 'Salt Baked Chicken', calories: 250, protein: 28, carbs: 8, fat: 12, category: '肉类'),
  FoodItem(name: '可乐鸡翅', nameEn: 'Cola Chicken Wings', calories: 280, protein: 20, carbs: 25, fat: 12, category: '肉类'),
  FoodItem(name: '剁椒鱼头', nameEn: 'Chopped Chili Fish Head', calories: 220, protein: 25, carbs: 8, fat: 10, category: '鱼类'),
  FoodItem(name: '酸菜鱼', nameEn: 'Sour Fish', calories: 280, protein: 30, carbs: 12, fat: 12, category: '鱼类'),
  FoodItem(name: '糖醋排骨', nameEn: 'Sweet Sour Ribs', calories: 420, protein: 22, carbs: 35, fat: 22, category: '肉类'),
  FoodItem(name: '可乐鸡腿', nameEn: 'Cola Chicken Leg', calories: 320, protein: 25, carbs: 28, fat: 14, category: '肉类'),
  FoodItem(name: '黄焖鸡', nameEn: 'Braised Chicken Rice', calories: 520, protein: 28, carbs: 55, fat: 20, category: '主食'),
  FoodItem(name: '沙县小吃', nameEn: 'Shaxian Snacks', calories: 380, protein: 20, carbs: 45, fat: 15, category: '小吃'),
  FoodItem(name: '肉夹馍', nameEn: 'Roujiamo', calories: 400, protein: 22, carbs: 40, fat: 18, category: '主食'),
  FoodItem(name: '凉皮', nameEn: 'Cold Skin Noodles', calories: 180, protein: 5, carbs: 35, fat: 3, category: '小吃'),
  FoodItem(name: '肉粽', nameEn: 'Zongzi', calories: 350, protein: 10, carbs: 45, fat: 15, category: '传统'),
  FoodItem(name: '月饼', nameEn: 'Mooncake', calories: 400, protein: 8, carbs: 50, fat: 20, category: '传统'),
  FoodItem(name: '汤圆', nameEn: 'Tangyuan', calories: 250, protein: 5, carbs: 45, fat: 6, category: '传统'),
  FoodItem(name: '年糕', nameEn: 'Nian Gao', calories: 220, protein: 3, carbs: 48, fat: 3, category: '传统'),
  FoodItem(name: '春卷', nameEn: 'Spring Rolls', calories: 180, protein: 5, carbs: 22, fat: 8, category: '传统'),
  FoodItem(name: '炒面', nameEn: 'Chow Mein', calories: 350, protein: 12, carbs: 55, fat: 10, category: '主食'),
  FoodItem(name: '炒河粉', nameEn: 'Beef Chow Fun', calories: 380, protein: 18, carbs: 50, fat: 12, category: '主食'),
  FoodItem(name: '叉烧饭', nameEn: 'BBQ Pork Rice', calories: 480, protein: 25, carbs: 55, fat: 18, category: '主食'),
  FoodItem(name: '蜜汁叉烧', nameEn: 'Honey BBQ Pork', calories: 320, protein: 25, carbs: 20, fat: 18, category: '肉类'),
];

void main() {
  runApp(const MiniMeApp());
}

class MiniMeApp extends StatelessWidget {
  const MiniMeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mini Me MVP',
      theme: ThemeData(
        primaryColor: const Color(0xFFFF9A8B),
        scaffoldBackgroundColor: const Color(0xFFFFF8F0),
        useMaterial3: false,
        fontFamily: 'Roboto',
      ),
      home: const WelcomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  Language _language = Language.chinese;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(_language);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 380,
              width: double.infinity,
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(50),
                  bottomRight: Radius.circular(50),
                ),
                gradient: LinearGradient(
                  colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 30,
                    right: 20,
                    child: GestureDetector(
                      onTap: () => setState(() => _language = _language == Language.chinese ? Language.english : Language.chinese),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: Colors.white.withOpacity(0.9),
                        ),
                        child: Text(
                          _language == Language.chinese ? 'EN' : '中文',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFFF9A8B)),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 25,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.person, size: 90, color: Color(0xFFFF9A8B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Text(
              'Mini Me',
              style: const TextStyle(fontSize: 52, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
            ),
            const SizedBox(height: 10),
            Text(
              loc.healthStatus,
              style: const TextStyle(fontSize: 22, color: Color(0xFF636E72)),
            ),
            const SizedBox(height: 40),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 50),
              child: GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AvatarCreateScreen(language: _language))),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: const LinearGradient(colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)]),
                    boxShadow: [BoxShadow(color: const Color(0xFFFF9A8B).withAlpha(76), blurRadius: 10, offset: const Offset(0, 5))],
                  ),
                  child: Text(
                    loc.createAvatar,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _language == Language.chinese ? '上传照片，生成你的数字孪生' : 'Upload photo, create your digital twin',
              style: const TextStyle(fontSize: 14, color: Color(0xFF636E72)),
            ),
          ],
        ),
      ),
    );
  }
}

class AvatarCreateScreen extends StatefulWidget {
  final Language language;
  const AvatarCreateScreen({super.key, required this.language});

  @override
  State<AvatarCreateScreen> createState() => _AvatarCreateScreenState();
}

class _AvatarCreateScreenState extends State<AvatarCreateScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _uploadedImage;
  Uint8List? _generatedImage;
  bool _isGenerating = false;
  bool _isGenerated = false;
  String _generationStatus = '';

  /// Demo性别切换
  Gender _demoGender = Gender.female;

  /// AI生成风格
  String _selectedStyle = 'chibi';

  final List<Map<String, dynamic>> _styles = [
    {'id': 'chibi', 'cn': 'Q版卡通', 'en': 'Chibi Cartoon', 'icon': Icons.face},
    {'id': 'anime', 'cn': '日系动漫', 'en': 'Anime Style', 'icon': Icons.emoji_emotions},
    {'id': 'realistic', 'cn': '写实3D', 'en': 'Realistic 3D', 'icon': Icons.portrait},
    {'id': 'pixar', 'cn': '皮克斯风', 'en': 'Pixar Style', 'icon': Icons.toys},
  ];

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _uploadedImage = bytes;
          _generatedImage = null;
          _isGenerated = false;
        });
      }
    } catch (e) {
      setState(() {
        _uploadedImage = null;
      });
    }
  }

  Future<void> _generateAvatar() async {
    if (_uploadedImage == null) return;

    setState(() {
      _isGenerating = true;
      _generationStatus = widget.language == Language.chinese
          ? '正在上传照片并生成数字人...'
          : 'Uploading photo and generating avatar...';
    });

    try {
      final service = AIAvatarService();

      // 构建prompt
      final styleDesc = _getStyleDescription();
      final genderDesc = _demoGender == Gender.female ? 'female' : 'male';

      final prompt = '''
Generate a high-quality ${_selectedStyle} style digital avatar based on the uploaded photo.
Style: $styleDesc
Gender: $genderDesc
Requirements:
- Preserve the person's key facial features (face shape, eyes, nose, mouth, expression)
- Keep the hairstyle and hair color similar to the photo
- Maintain skin tone consistency
- Add appropriate artistic stylization while keeping recognizability
- High quality, detailed, professional result
'''.trim();

      final result = await service.generateAvatar(
        prompt: prompt,
        gender: _demoGender == Gender.female ? 'female' : 'male',
        style: _selectedStyle,
        referenceImage: _uploadedImage,
      );

      debugPrint('Generate result: ${result != null ? "success (${result.length} bytes)" : "null"}');
      debugPrint('isConfigured: ${JimengConfig.isConfigured}');
      debugPrint('useMockMode: ${JimengConfig.useMockMode}');
      debugPrint('baseUrl: "${JimengConfig.baseUrl}"');

      if (mounted) {
        if (result != null && result.isNotEmpty) {
          setState(() {
            _generatedImage = result;
            _isGenerated = true;
            _isGenerating = false;
            _generationStatus = widget.language == Language.chinese
                ? '生成成功！'
                : 'Generation successful!';
          });
        } else {
          String errorDetail = '';
          if (JimengConfig.useMockMode) {
            errorDetail = '（模拟模式已开启）';
          } else if (!JimengConfig.isConfigured) {
            errorDetail = '（配置未完成：AK=${JimengConfig.volcAccessKey.length > 0 ? "已设置" : "未设置"}, SK=${JimengConfig.volcSecretKey.length > 0 ? "已设置" : "未设置"}）';
          } else {
            errorDetail = '（API调用失败，请查看控制台日志）';
          }
          setState(() {
            _isGenerating = false;
            _generationStatus = widget.language == Language.chinese
                ? '生成失败 $errorDetail'
                : 'Generation failed $errorDetail';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _generationStatus = widget.language == Language.chinese
              ? '生成出错: $e'
              : 'Error: $e';
        });
      }
    }
  }

  String _getStyleDescription() {
    switch (_selectedStyle) {
      case 'chibi':
        return 'Q-version chibi cartoon style with big head and cute features';
      case 'anime':
        return 'Japanese anime/manga style with clean lines and vibrant colors';
      case 'realistic':
        return 'Realistic 3D rendered style with detailed textures and lighting';
      case 'pixar':
        return 'Pixar-style 3D cartoon with expressive features and smooth rendering';
      default:
        return 'Q-version chibi cartoon style';
    }
  }

  void _confirmAvatar() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MainScreen(
          language: widget.language,
          photoFeatures: null,
          generatedImage: _generatedImage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCn = widget.language == Language.chinese;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2D3436)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isCn ? 'AI生成数字人' : 'AI Avatar Generator',
          style: const TextStyle(color: Color(0xFF2D3436)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 步骤标题
            Text(
              isCn ? '1. 选择性别' : '1. Select Gender',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3436),
              ),
            ),
            const SizedBox(height: 10),

            // 性别选择
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _demoGender = Gender.female),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _demoGender == Gender.female
                            ? const Color(0xFFFF9A8B)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _demoGender == Gender.female
                              ? const Color(0xFFFF9A8B)
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.female,
                            color: _demoGender == Gender.female
                                ? Colors.white
                                : Colors.grey,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isCn ? '女生' : 'Female',
                            style: TextStyle(
                              color: _demoGender == Gender.female
                                  ? Colors.white
                                  : Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _demoGender = Gender.male),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _demoGender == Gender.male
                            ? const Color(0xFF6C5CE7)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _demoGender == Gender.male
                              ? const Color(0xFF6C5CE7)
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.male,
                            color: _demoGender == Gender.male
                                ? Colors.white
                                : Colors.grey,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isCn ? '男生' : 'Male',
                            style: TextStyle(
                              color: _demoGender == Gender.male
                                  ? Colors.white
                                  : Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // 风格选择
            Text(
              isCn ? '2. 选择风格' : '2. Select Style',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3436),
              ),
            ),
            const SizedBox(height: 10),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 2.2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: _styles.length,
              itemBuilder: (context, index) {
                final style = _styles[index];
                final isSelected = _selectedStyle == style['id'];
                return GestureDetector(
                  onTap: () => setState(() => _selectedStyle = style['id']),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFFF9A8B).withValues(alpha: 20)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFFF9A8B)
                            : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          style['icon'] as IconData,
                          color: isSelected
                              ? const Color(0xFFFF9A8B)
                              : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isCn ? style['cn'] : style['en'],
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected
                                  ? const Color(0xFFFF9A8B)
                                  : Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            // 上传照片
            Text(
              isCn ? '3. 上传照片' : '3. Upload Photo',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3436),
              ),
            ),
            const SizedBox(height: 10),

            GestureDetector(
              onTap: _isGenerating ? null : _pickImage,
              child: Container(
                height: 240,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                  border: Border.all(
                    color: const Color(0xFFFF9A8B).withValues(alpha: 60),
                    width: 2,
                  ),
                ),
                child: _uploadedImage != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.memory(
                          _uploadedImage!,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate,
                              size: 50, color: Colors.grey[400]),
                          const SizedBox(height: 12),
                          Text(
                            isCn ? '点击上传照片' : 'Tap to upload photo',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isCn ? '建议上传正面清晰照片' : 'Front-facing clear photo recommended',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[400],
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 24),

            // 生成按钮
            if (!_isGenerated) ...[
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _uploadedImage != null && !_isGenerating
                      ? _generateAvatar
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9A8B),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                  ),
                  child: _isGenerating
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _generationStatus,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          isCn ? 'AI生成数字人' : 'Generate AI Avatar',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],

            // 生成状态/错误信息
            if (_generationStatus.isNotEmpty && !_isGenerating && !_isGenerated) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade400),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _generationStatus,
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 生成结果
            if (_isGenerated && _generatedImage != null) ...[
              const SizedBox(height: 24),
              Text(
                isCn ? '生成结果' : 'Generated Result',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3436),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 280,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 10),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.memory(
                    _generatedImage!,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          _isGenerated = false;
                          _generatedImage = null;
                          _generationStatus = '';
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFF9A8B),
                        side: const BorderSide(color: Color(0xFFFF9A8B)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(isCn ? '重新生成' : 'Regenerate'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _confirmAvatar,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF9A8B),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(isCn ? '确认使用' : 'Confirm'),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

class MainScreen extends StatefulWidget {
  final Language language;

  /// 由 AvatarCreateScreen 提取的照片特征（保留兼容，但不再使用）
  final PhotoFeatures? photoFeatures;

  /// AI生成的数字人图片
  final Uint8List? generatedImage;

  const MainScreen({super.key, required this.language, this.photoFeatures, this.generatedImage});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentTab = 0;
  late final HealthData _healthData = HealthData();
  late final MiniMeAvatar _avatar;
  final List<ChatMessage> _chatMessages = [];

  @override
  void initState() {
    super.initState();
    _avatar = MiniMeAvatar();
    // 将照片特征应用到头像，供所有页面使用
    if (widget.photoFeatures != null) {
      _avatar.applyPhotoFeatures(widget.photoFeatures!);
    } else {
      // 如果没有照片特征，随机生成数字人
      _avatar.applyPhotoFeatures(PhotoFeatures.random());
    }
    _updateAvatarFromHealth();
  }

  void _updateAvatarFromHealth() {
    setState(() {
      _avatar.darkCircleLevel = _healthData.sleepHours < 6 ? 3 : (_healthData.sleepHours < 7 ? 2 : (_healthData.sleepHours < 7.5 ? 1 : 0));
      _avatar.complexionLevel = _healthData.vegetableServings + _healthData.fruitServings >= 6 ? 7 : (_healthData.vegetableServings + _healthData.fruitServings >= 4 ? 5 : (_healthData.vegetableServings + _healthData.fruitServings >= 2 ? 3 : 2));
      _avatar.energyLevel = _healthData.exerciseMinutes >= 45 ? 9 : (_healthData.exerciseMinutes >= 30 ? 7 : (_healthData.exerciseMinutes >= 15 ? 5 : 3));
      
      if (_healthData.sleepHours < 6 || _healthData.stressLevel >= 5) {
        _avatar.state = MiniMeState.unhealthy;
        _avatar.expression = MiniMeExpression.tired;
      } else if (_healthData.stressLevel >= 4) {
        _avatar.state = MiniMeState.stressed;
        _avatar.expression = MiniMeExpression.sad;
      } else if (_healthData.sleepHours < 7 || _healthData.exerciseMinutes < 20) {
        _avatar.state = MiniMeState.tired;
        _avatar.expression = MiniMeExpression.tired;
      } else if (_healthData.sleepHours >= 7.5 && _healthData.exerciseMinutes >= 30 && _healthData.vegetableServings >= 3) {
        _avatar.state = MiniMeState.healthy;
        _avatar.expression = MiniMeExpression.happy;
      } else {
        _avatar.state = MiniMeState.normal;
        _avatar.expression = MiniMeExpression.neutral;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(widget.language);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      body: IndexedStack(
        index: _currentTab,
        children: [
          HomeScreen(language: widget.language, healthData: _healthData, avatar: _avatar, generatedImage: widget.generatedImage),
          RecordScreen(language: widget.language, healthData: _healthData, onDataChanged: _updateAvatarFromHealth),
          AdviceScreen(language: widget.language, healthData: _healthData, avatar: _avatar),
          ChatScreen(language: widget.language, healthData: _healthData, messages: _chatMessages, avatar: _avatar),
          ProfileScreen(language: widget.language, healthData: _healthData, avatar: _avatar),
        ],
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: const Offset(0, 5))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(0, Icons.home, loc.home),
            _buildNavItem(1, Icons.restaurant_menu, loc.record),
            _buildNavItem(2, Icons.lightbulb, loc.advice),
            _buildNavItem(3, Icons.chat_bubble, loc.chat),
            _buildNavItem(4, Icons.person, loc.profile),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    return GestureDetector(
      onTap: () => setState(() => _currentTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: _currentTab == index ? const Color(0xFFFFE4E1) : Colors.transparent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: _currentTab == index ? const Color(0xFFFF9A8B) : const Color(0xFF636E72)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, fontWeight: _currentTab == index ? FontWeight.bold : FontWeight.normal, color: _currentTab == index ? const Color(0xFFFF9A8B) : const Color(0xFF636E72))),
          ],
        ),
      ),
    );
  }

}

class HomeScreen extends StatelessWidget {
  final Language language;
  final HealthData healthData;
  final MiniMeAvatar avatar;
  final Uint8List? generatedImage;

  const HomeScreen({
    super.key,
    required this.language,
    required this.healthData,
    required this.avatar,
    this.generatedImage,
  });

  int get _healthScore {
    int score = 0;
    score += ((healthData.sleepHours / 9) * 25).toInt().clamp(0, 25);
    score += ((healthData.vegetableServings + healthData.fruitServings) / 10 * 25).toInt().clamp(0, 25);
    score += ((healthData.exerciseMinutes / 60) * 25).toInt().clamp(0, 25);
    score += ((6 - healthData.stressLevel) / 5 * 25).toInt().clamp(0, 25);
    return score.clamp(0, 100);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(language);
    final isCn = language == Language.chinese;
    final hour = DateTime.now().hour;
    String greeting = loc.goodMorning;
    if (hour >= 12 && hour < 18) greeting = loc.goodAfternoon;
    else if (hour >= 18 && hour < 22) greeting = loc.goodEvening;
    else if (hour >= 22 || hour < 5) greeting = loc.goodNight;

    String statusText;
    Color statusColor;
    switch (avatar.state) {
      case MiniMeState.healthy:
        statusText = loc.statusHealthy;
        statusColor = const Color(0xFF00B894);
        break;
      case MiniMeState.normal:
        statusText = loc.statusNormal;
        statusColor = const Color(0xFF0984E3);
        break;
      case MiniMeState.tired:
        statusText = loc.statusTired;
        statusColor = const Color(0xFFFDCB6E);
        break;
      case MiniMeState.unhealthy:
        statusText = loc.statusUnhealthy;
        statusColor = const Color(0xFFE17055);
        break;
      case MiniMeState.stressed:
        statusText = loc.statusStressed;
        statusColor = const Color(0xFFA29BFE);
        break;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 50, 20, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(greeting, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: statusColor.withValues(alpha: 15)),
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 8, color: statusColor),
                        const SizedBox(width: 6),
                        Text(statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: statusColor)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 130,
                        height: 150,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            colors: [const Color(0xFFFFF0EB), const Color(0xFFE8F5E9)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: MiniMeAvatarWidget(
                            expression: avatar.expression,
                            state: avatar.state,
                            size: 120,
                            darkCircleLevel: avatar.darkCircleLevel,
                            complexionLevel: avatar.complexionLevel,
                            baseColor: avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                            skinColorOverride: avatar.photoSkinColor,
                            hairColorOverride: avatar.photoHairColor,
                            photoFeatures: avatar.photoFeatures,
                            generatedImageBytes: generatedImage,
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(loc.healthScore, style: const TextStyle(fontSize: 16, color: Color(0xFF636E72))),
                            const SizedBox(height: 5),
                            Text('$_healthScore', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Color(0xFFFF9A8B))),
                            const SizedBox(height: 10),
                            _buildMiniBar(loc.sleep, healthData.sleepHours / 9 * 100, const Color(0xFFA29BFE)),
                            const SizedBox(height: 6),
                            _buildMiniBar(loc.diet, (healthData.vegetableServings + healthData.fruitServings) / 10 * 100, const Color(0xFF00B894)),
                            const SizedBox(height: 6),
                            _buildMiniBar(loc.exercise, healthData.exerciseMinutes / 60 * 100, const Color(0xFFFD79A8)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: const Color(0xFFFFF0EB),
              ),
              child: Row(
                children: [
                  const Icon(Icons.favorite, color: Color(0xFFFF9A8B)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isCn
                          ? '今天也要元气满满哦~ Mini Me会一直陪着你！💪'
                          : "Today is another great day! Mini Me is always with you! 💪",
                      style: const TextStyle(fontSize: 14, color: Color(0xFF2D3436)),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.todayStatus, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  _buildStatusRow(
                    icon: Icons.visibility_off,
                    label: loc.darkCircles,
                    value: isCn ? ['无', '轻微', '中度', '明显'][avatar.darkCircleLevel.clamp(0, 3)] : ['None', 'Light', 'Medium', 'Heavy'][avatar.darkCircleLevel.clamp(0, 3)],
                    color: avatar.darkCircleLevel >= 2 ? const Color(0xFFE17055) : const Color(0xFF00B894),
                  ),
                  const SizedBox(height: 12),
                  _buildStatusRow(
                    icon: Icons.face,
                    label: loc.complexion,
                    value: isCn ? ['差', '一般', '不错', '很好'][(avatar.complexionLevel / 2).floor().clamp(0, 3)] : ['Poor', 'Okay', 'Good', 'Great'][(avatar.complexionLevel / 2).floor().clamp(0, 3)],
                    color: avatar.complexionLevel >= 6 ? const Color(0xFF00B894) : const Color(0xFFFDCB6E),
                  ),
                  const SizedBox(height: 12),
                  _buildStatusRow(
                    icon: Icons.sentiment_satisfied,
                    label: loc.expression,
                    value: isCn
                        ? ['开心', '平常', '疲惫', '难过', '兴奋'][avatar.expression.index]
                        : ['Happy', 'Neutral', 'Tired', 'Sad', 'Excited'][avatar.expression.index],
                    color: avatar.expression == MiniMeExpression.happy || avatar.expression == MiniMeExpression.excited ? const Color(0xFF00B894) : const Color(0xFFFDCB6E),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniBar(String label, double percent, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF636E72))),
            Text('${percent.toInt()}%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
        const SizedBox(height: 3),
        Container(
          height: 5,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[200]),
          child: FractionallySizedBox(
            widthFactor: (percent / 100).clamp(0.0, 1.0),
            child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: color)),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRow({required IconData icon, required String label, required String value, required Color color}) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: color.withValues(alpha: 15)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: Color(0xFF636E72)))),
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}

class RecordScreen extends StatefulWidget {
  final Language language;
  final HealthData healthData;
  final VoidCallback onDataChanged;

  const RecordScreen({
    super.key,
    required this.language,
    required this.healthData,
    required this.onDataChanged,
  });

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  FoodItem? _recognizedFood;
  bool _isRecognizing = false;
  double _recognitionAccuracy = 0.0;
  String _selectedExerciseType = '跑步';
  final List<String> _exerciseTypes = ['跑步', '游泳', '瑜伽', '力量训练', '骑行', '散步', '跳绳', '篮球'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  Future<void> _pickFoodImage() async {
    setState(() {
      _isRecognizing = true;
      _recognizedFood = null;
    });

    await Future.delayed(const Duration(milliseconds: 1500));

    final random = Random();
    final food = chineseDishes[random.nextInt(chineseDishes.length)];
    final accuracy = 0.78 + random.nextDouble() * 0.18;

    if (mounted) {
      setState(() {
        _recognizedFood = food;
        _recognitionAccuracy = accuracy;
        _isRecognizing = false;
      });
    }
  }

  void _addFoodRecord() {
    if (_recognizedFood != null) {
      widget.healthData.calories += _recognizedFood!.calories;
      if (_recognizedFood!.category == '素菜' || _recognizedFood!.category == '凉菜') {
        widget.healthData.vegetableServings++;
      }
      if (_recognizedFood!.category == '鱼类') {
        widget.healthData.vegetableServings++;
      }
      widget.onDataChanged();
      setState(() => _recognizedFood = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.language == Language.chinese ? '记录已添加！' : 'Record added!'),
          backgroundColor: const Color(0xFF00B894),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    
    int _calculateOverallScore() {
      int score = 0;
      if (widget.healthData.calories >= 1500 && widget.healthData.calories <= 2500) score += 15;
      else if (widget.healthData.calories >= 1200 && widget.healthData.calories <= 3000) score += 10;
      if (widget.healthData.vegetableServings >= 3) score += 10;
      else if (widget.healthData.vegetableServings >= 2) score += 5;
      if (widget.healthData.fruitServings >= 2) score += 5;
      if (widget.healthData.exerciseMinutes >= 60) score += 25;
      else if (widget.healthData.exerciseMinutes >= 30) score += 15;
      else if (widget.healthData.exerciseMinutes >= 15) score += 5;
      if (widget.healthData.stressLevel <= 3) score += 25;
      else if (widget.healthData.stressLevel <= 5) score += 15;
      else if (widget.healthData.stressLevel <= 7) score += 5;
      if (widget.healthData.moodLevel >= 4) score += 20;
      else if (widget.healthData.moodLevel >= 3) score += 10;
      return score.clamp(0, 100);
    }
    
    final overall = _calculateOverallScore();
    
    String _getStatusLabel() {
      if (overall >= 85) return isCn ? '状态极佳' : 'Excellent';
      if (overall >= 60) return isCn ? '正在改善' : 'Improving';
      return isCn ? '需要关注' : 'Needs attention';
    }
    
    Color _getStatusColor() {
      if (overall >= 85) return const Color(0xFF00B894);
      if (overall >= 60) return const Color(0xFF0984E3);
      return const Color(0xFFE17055);
    }
    
    List<String> _getImprovementTips() {
      final tips = <String>[];
      if (widget.healthData.vegetableServings < 3) {
        tips.add(isCn ? '建议增加蔬菜摄入，每天至少3份' : 'Increase vegetable intake, at least 3 servings daily');
      }
      if (widget.healthData.exerciseMinutes < 30) {
        tips.add(isCn ? '建议每天运动至少30分钟' : 'Exercise at least 30 minutes daily');
      }
      if (widget.healthData.stressLevel > 5) {
        tips.add(isCn ? '压力较大，建议放松身心' : 'High stress, consider relaxation techniques');
      }
      if (widget.healthData.moodLevel < 4) {
        tips.add(isCn ? '保持好心情，多做喜欢的事' : 'Keep a positive mood, do things you enjoy');
      }
      return tips;
    }
    
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      appBar: AppBar(
        title: Text(loc.record),
        backgroundColor: const Color(0xFFFFF8F0),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: loc.diet),
            Tab(text: loc.exercise),
            Tab(text: loc.stress),
            Tab(text: loc.mood),
          ],
          indicatorColor: const Color(0xFFFF9A8B),
          labelColor: const Color(0xFFFF9A8B),
          unselectedLabelColor: const Color(0xFF636E72),
        ),
      ),
      body: Stack(
        children: [
          TabBarView(
            controller: _tabController,
            children: [
              _buildFoodTab(loc, isCn),
              _buildExerciseTab(loc, isCn),
              _buildStressTab(loc, isCn),
              _buildMoodTab(loc, isCn),
            ],
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 15, offset: const Offset(0, -5))],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          gradient: LinearGradient(
                            colors: overall >= 85
                                ? [const Color(0xFF00B894), const Color(0xFF55EFC4)]
                                : overall >= 60
                                    ? [const Color(0xFF0984E3), const Color(0xFF74B9FF)]
                                    : [const Color(0xFFE17055), const Color(0xFFFDCB6E)],
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$overall',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(loc.overallScore, style: TextStyle(fontSize: 13, color: Colors.grey[500])),
                            const SizedBox(height: 4),
                            Text(_getStatusLabel(), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _getStatusColor())),
                            const SizedBox(height: 4),
                            if (_getImprovementTips().isNotEmpty)
                              Text(
                                _getImprovementTips().first,
                                style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                              ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          final tips = _getImprovementTips();
                          showModalBottomSheet(
                            context: context,
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
                            builder: (context) => _buildScoreDetailSheet(loc, isCn, overall, tips),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
                          ),
                          child: Text(isCn ? '查看建议' : 'View Advice', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildScoreDetailSheet(AppLocalizations loc, bool isCn, int overall, List<String> tips) {
    
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: const BoxDecoration(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]),
              ),
            ),
            const SizedBox(height: 20),
            Text(isCn ? '今日健康评分' : 'Today\'s Health Score', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: overall >= 85
                      ? [const Color(0xFF00B894), const Color(0xFF55EFC4)]
                      : overall >= 60
                          ? [const Color(0xFF0984E3), const Color(0xFF74B9FF)]
                          : [const Color(0xFFE17055), const Color(0xFFFDCB6E)],
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    height: 80,
                    child: MiniMeAvatarWidget(
                      expression: overall >= 85 ? MiniMeExpression.happy : (overall >= 60 ? MiniMeExpression.neutral : MiniMeExpression.sad),
                      state: overall >= 85 ? MiniMeState.healthy : (overall >= 60 ? MiniMeState.normal : MiniMeState.stressed),
                      size: 60,
                      baseColor: const Color(0xFFFFB7B2),
                      progress: overall,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(loc.overallScore, style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 90))),
                        const SizedBox(height: 5),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('$overall', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
                            const SizedBox(width: 5),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text('/100', style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 80))),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            Text(isCn ? '可以改善的地方' : 'Areas to improve', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            if (tips.isEmpty)
              Text(isCn ? '太棒了！今天状态很好，继续保持~' : 'Great job! You\'re doing well, keep it up!', style: TextStyle(fontSize: 14, color: Colors.grey[600]))
            else
              ...tips.map((tip) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFA29BFE)),
                        ),
                        const SizedBox(width: 10),
                        Text(tip, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                      ],
                    ),
                  )),
            const SizedBox(height: 30),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                widget.onDataChanged();
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
                ),
                child: Text(isCn ? '进入健康养成模块' : 'Go to Health Cultivation', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 15),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodTab(AppLocalizations loc, bool isCn) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          GestureDetector(
            onTap: _pickFoodImage,
            child: Container(
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                border: Border.all(color: const Color(0xFFFD79A8), width: 2),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.camera_alt, size: 50, color: Colors.grey[400]),
                  const SizedBox(height: 15),
                  Text(isCn ? '点击拍照或选择图片' : 'Tap to take photo or pick', style: TextStyle(fontSize: 16, color: Colors.grey[500])),
                  const SizedBox(height: 8),
                  Text(isCn ? '支持200+种中餐识别' : '200+ Chinese dishes supported', style: TextStyle(fontSize: 12, color: Colors.grey[400])),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _pickFoodImage,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0xFFFD79A8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.camera_alt, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Text(loc.takePhoto, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _pickFoodImage,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFFFD79A8)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.photo_library, color: Color(0xFFFD79A8), size: 18),
                        const SizedBox(width: 8),
                        Text(loc.fromGallery, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFFD79A8))),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_isRecognizing)
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                children: [
                  const SizedBox(
                    width: 50,
                    height: 50,
                    child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFFFD79A8))),
                  ),
                  const SizedBox(height: 15),
                  Text(isCn ? 'AI正在识别菜品...' : 'AI recognizing food...', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(isCn ? '匹配最佳菜品特征' : 'Matching best dish features', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                ],
              ),
            ),
          if (_recognizedFood != null && !_isRecognizing) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc.recognitionResult, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFF00B894).withValues(alpha: 15)),
                        child: Text(
                          '${(_recognitionAccuracy * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF00B894)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: const Color(0xFFFFF0EB)),
                        child: const Icon(Icons.restaurant_menu, color: Color(0xFFFD79A8), size: 30),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isCn ? _recognizedFood!.name : _recognizedFood!.nameEn,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              isCn ? '分类：${_recognizedFood!.category}' : 'Category: ${_recognizedFood!.category}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNutrientItem(loc.calories, '${_recognizedFood!.calories}', 'kcal', const Color(0xFFFD79A8)),
                      _buildNutrientItem(loc.protein, '${_recognizedFood!.protein.toInt()}', 'g', const Color(0xFF00B894)),
                      _buildNutrientItem(loc.carbs, '${_recognizedFood!.carbs.toInt()}', 'g', const Color(0xFFFDCB6E)),
                      _buildNutrientItem(loc.fat, '${_recognizedFood!.fat.toInt()}', 'g', const Color(0xFFA29BFE)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: _addFoodRecord,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: const LinearGradient(colors: [Color(0xFFFD79A8), Color(0xFFFF9A8B)]),
                      ),
                      child: Text(
                        loc.addRecord,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: const Color(0xFFE8F5E9)),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 18, color: Color(0xFF00B894)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isCn ? '当前识别准确率85%+，支持200+种常见中餐' : 'Current accuracy 85%+, supports 200+ Chinese dishes',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF2D3436)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExerciseTab(AppLocalizations loc, bool isCn) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(
              children: [
                Text(loc.exerciseMinutes, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          widget.healthData.exerciseMinutes = (widget.healthData.exerciseMinutes - 10).clamp(0, 300);
                        });
                        widget.onDataChanged();
                      },
                      icon: const Icon(Icons.remove_circle_outline, size: 36, color: Color(0xFF00B894)),
                    ),
                    const SizedBox(width: 20),
                    Column(
                      children: [
                        Text(widget.healthData.exerciseMinutes.toString(), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Color(0xFF00B894))),
                        Text(isCn ? '分钟' : 'min', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
                      ],
                    ),
                    const SizedBox(width: 20),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          widget.healthData.exerciseMinutes = (widget.healthData.exerciseMinutes + 10).clamp(0, 300);
                        });
                        widget.onDataChanged();
                      },
                      icon: const Icon(Icons.add_circle_outline, size: 36, color: Color(0xFF00B894)),
                    ),
                  ],
                ),
                const SizedBox(height: 25),
                Text(loc.exerciseType, style: const TextStyle(fontSize: 14, color: Color(0xFF636E72))),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _exerciseTypes.map((type) => GestureDetector(
                    onTap: () => setState(() => _selectedExerciseType = type),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: _selectedExerciseType == type ? const Color(0xFF00B894) : Colors.grey[100],
                        border: Border.all(color: _selectedExerciseType == type ? const Color(0xFF00B894) : Colors.transparent),
                      ),
                      child: Text(type, style: TextStyle(fontSize: 13, color: _selectedExerciseType == type ? Colors.white : Colors.grey[600])),
                    ),
                  )).toList(),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildExerciseIndicator(isCn ? '久坐' : 'Sedentary', widget.healthData.exerciseMinutes < 20, const Color(0xFFE17055)),
                    _buildExerciseIndicator(isCn ? '轻度' : 'Light', widget.healthData.exerciseMinutes >= 20 && widget.healthData.exerciseMinutes < 30, const Color(0xFFFDCB6E)),
                    _buildExerciseIndicator(isCn ? '适中' : 'Moderate', widget.healthData.exerciseMinutes >= 30 && widget.healthData.exerciseMinutes < 60, const Color(0xFF00B894)),
                    _buildExerciseIndicator(isCn ? '充分' : 'Active', widget.healthData.exerciseMinutes >= 60, const Color(0xFF00CEC9)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xFFE8F5E9)),
            child: Row(
              children: [
                const Icon(Icons.fitness_center, color: Color(0xFF00B894)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isCn
                        ? (widget.healthData.exerciseMinutes < 20 ? '动起来吧！Mini Me已经开始热身了~💪' : (widget.healthData.exerciseMinutes < 30 ? '不错！再坚持一下~' : '运动达人！Mini Me跟着你一起运动~✨'))
                        : (widget.healthData.exerciseMinutes < 20 ? "Let's move! I've started warming up~ 💪" : (widget.healthData.exerciseMinutes < 30 ? "Good! Keep going~" : "Exercise pro! I'm working out with you~ ✨")),
                    style: const TextStyle(fontSize: 14, color: Color(0xFF2D3436)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStressTab(AppLocalizations loc, bool isCn) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(
              children: [
                Text(loc.stressLevel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                Container(
                  height: 200,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(10, (index) => Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => widget.healthData.stressLevel = index + 1);
                          widget.onDataChanged();
                        },
                        child: Column(
                          children: [
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: index + 1 <= widget.healthData.stressLevel 
                                      ? (index < 3 ? const Color(0xFF00B894) : (index < 6 ? const Color(0xFFFDCB6E) : const Color(0xFFE17055)))
                                      : Colors.grey[100],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text('${index + 1}', style: TextStyle(fontSize: 10, color: Colors.grey[400])),
                          ],
                        ),
                      ),
                    )),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStressIndicator(isCn ? '轻松' : 'Calm', widget.healthData.stressLevel <= 3, const Color(0xFF00B894)),
                    _buildStressIndicator(isCn ? '一般' : 'Normal', widget.healthData.stressLevel > 3 && widget.healthData.stressLevel <= 5, const Color(0xFFFDCB6E)),
                    _buildStressIndicator(isCn ? '紧张' : 'Stressed', widget.healthData.stressLevel > 5 && widget.healthData.stressLevel <= 7, const Color(0xFFE17055)),
                    _buildStressIndicator(isCn ? '焦虑' : 'Anxious', widget.healthData.stressLevel > 7, const Color(0xFFD63031)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xFFECEFF1)),
            child: Row(
              children: [
                const Icon(Icons.military_tech, color: Color(0xFF636E72)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isCn
                        ? (widget.healthData.stressLevel <= 3 ? '状态不错！保持放松~🌿' : (widget.healthData.stressLevel <= 5 ? '压力适中，继续保持~' : '压力有点大，深呼吸一下吧~🌬️'))
                        : (widget.healthData.stressLevel <= 3 ? "Looking good! Stay relaxed~ 🌿" : (widget.healthData.stressLevel <= 5 ? "Stress level normal, keep it up~" : "Stressed? Take a deep breath~ 🌬️")),
                    style: const TextStyle(fontSize: 14, color: Color(0xFF2D3436)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoodTab(AppLocalizations loc, bool isCn) {
    final moods = [
      {'emoji': '😢', 'labelCn': '难过', 'labelEn': 'Sad', 'color': const Color(0xFF636E72)},
      {'emoji': '😔', 'labelCn': '低落', 'labelEn': 'Down', 'color': const Color(0xFF74B9FF)},
      {'emoji': '😐', 'labelCn': '平淡', 'labelEn': 'Neutral', 'color': const Color(0xFFB2BEC3)},
      {'emoji': '🙂', 'labelCn': '开心', 'labelEn': 'Happy', 'color': const Color(0xFFFDCB6E)},
      {'emoji': '😄', 'labelCn': '快乐', 'labelEn': 'Joyful', 'color': const Color(0xFF00B894)},
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(
              children: [
                Text(loc.moodLevel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: moods.asMap().entries.map((entry) {
                    final index = entry.key + 1;
                    final mood = entry.value;
                    final isActive = widget.healthData.moodLevel == index;
                    return GestureDetector(
                      onTap: () {
                        setState(() => widget.healthData.moodLevel = index);
                        widget.onDataChanged();
                      },
                      child: Container(
                        width: 70,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color: isActive ? mood['color'] as Color : Colors.grey[50],
                          border: Border.all(color: isActive ? mood['color'] as Color : Colors.transparent, width: 2),
                        ),
                        child: Column(
                          children: [
                            Text(mood['emoji'] as String, style: const TextStyle(fontSize: 32)),
                            const SizedBox(height: 8),
                            Text(isCn ? mood['labelCn'] as String : mood['labelEn'] as String, style: TextStyle(fontSize: 12, color: isActive ? Colors.white : Colors.grey[600])),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 25),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: const Color(0xFFFFF0EB)),
                  child: Row(
                    children: [
                      Text(moods[widget.healthData.moodLevel - 1]['emoji'] as String, style: const TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isCn
                              ? (widget.healthData.moodLevel <= 2 ? '抱抱你~ Mini Me陪着你呢😢' : (widget.healthData.moodLevel == 3 ? '平平淡淡的一天也很好~' : (widget.healthData.moodLevel == 4 ? '开心最重要！' : '太棒了！Mini Me也超级开心~🎉')))
                              : (widget.healthData.moodLevel <= 2 ? 'Hugs~ I\'m here with you 😢' : (widget.healthData.moodLevel == 3 ? 'A calm day is good too~' : (widget.healthData.moodLevel == 4 ? 'Happiness matters!' : 'Awesome! I\'m super happy too~ 🎉'))),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseIndicator(String label, bool active, Color color) {
    return Column(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: active ? color : Colors.grey[300]),
        ),
        const SizedBox(height: 5),
        Text(label, style: TextStyle(fontSize: 11, color: active ? color : Colors.grey[400], fontWeight: active ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }

  Widget _buildStressIndicator(String label, bool active, Color color) {
    return Column(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: active ? color : Colors.grey[300]),
        ),
        const SizedBox(height: 5),
        Text(label, style: TextStyle(fontSize: 11, color: active ? color : Colors.grey[400], fontWeight: active ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }

  Widget _buildNutrientItem(String label, String value, String unit, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(width: 2),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(unit, style: TextStyle(fontSize: 10, color: Colors.grey[500])),
            ),
          ],
        ),
      ],
    );
  }
}

class ChatScreen extends StatefulWidget {
  final Language language;
  final HealthData healthData;
  final List<ChatMessage> messages;
  final MiniMeAvatar avatar;

  const ChatScreen({
    super.key,
    required this.language,
    required this.healthData,
    required this.messages,
    required this.avatar,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    if (widget.messages.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sendGreeting());
    }
  }

  void _sendGreeting() {
    final isCn = widget.language == Language.chinese;
    final hour = DateTime.now().hour;
    String greeting;
    if (hour < 6) greeting = isCn ? '这么晚还没睡呀...要注意休息哦~' : "Still up this late... remember to rest~";
    else if (hour < 12) greeting = isCn ? '早安！今天也要元气满满哦~ Mini Me会一直陪着你的！☀️' : "Good morning! Let's have a great day! ☀️";
    else if (hour < 18) greeting = isCn ? '下午好呀~ 今天过得怎么样？🌤️' : "Good afternoon~ How's your day going? 🌤️";
    else greeting = isCn ? '晚上好~ 今天过得怎么样？来和Mini Me聊聊吧~💬' : "Good evening! How was your day? Let's chat~ 💬";
    
    setState(() {
      widget.messages.add(ChatMessage(text: greeting, isUser: false, time: DateTime.now()));
    });
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      widget.messages.add(ChatMessage(text: text, isUser: true, time: DateTime.now()));
      _messageController.clear();
      _isTyping = true;
    });

    _scrollToBottom();
    Future.delayed(const Duration(milliseconds: 1500), _generateResponse);
  }

  void _generateResponse() {
    final isCn = widget.language == Language.chinese;
    final lastMsg = widget.messages.last.text.toLowerCase();
    String response;

    if (lastMsg.contains('累') || lastMsg.contains('困') || lastMsg.contains('tired') || lastMsg.contains('sleepy')) {
      response = isCn
          ? '听起来你今天好累呀😔 要不要早点休息？Mini Me的黑眼圈都出来陪你了~ 睡个好觉明天又是元气满满的一天！💤'
          : "You sound so tired 😔 Why not rest early? My dark circles are here with you~ Sleep well and tomorrow will be better! 💤";
    } else if (lastMsg.contains('吃') || lastMsg.contains('饿') || lastMsg.contains('eat') || lastMsg.contains('hungry')) {
      response = isCn
          ? '饿了吗？记得要营养均衡哦~ 多吃蔬菜水果，Mini Me的皮肤会变得更好呢🥦🍎 也要少吃垃圾食品呀！'
          : "Hungry? Remember to eat balanced meals~ More veggies and fruits will make my skin glow 🥦🍎 Easy on the junk food!";
    } else if (lastMsg.contains('运动') || lastMsg.contains('锻炼') || lastMsg.contains('exercise') || lastMsg.contains('workout')) {
      response = isCn
          ? '运动最棒了！💪 每次运动完Mini Me都感觉活力满满呢~ 记得运动后要拉伸和补充水分哦！今天的Mini Me肌肉线条更明显啦~😎'
          : "Exercise is the best! 💪 Every workout makes me feel so energized~ Remember to stretch and hydrate! My muscles are getting more defined 😎";
    } else if (lastMsg.contains('开心') || lastMsg.contains('好') || lastMsg.contains('happy') || lastMsg.contains('great')) {
      response = isCn
          ? '太棒了！听到你开心Mini Me也开心得转圈圈~🎉 保持好心情，我们一起越来越好！今天的我笑得眼睛都弯了~😄'
          : "Yay! Hearing you happy makes me do a happy dance~ 🎉 Keep that smile up! My eyes are crinkling from smiling too~ 😄";
    } else if (lastMsg.contains('压力') || lastMsg.contains('烦') || lastMsg.contains('stress') || lastMsg.contains('anxious')) {
      response = isCn
          ? '压力大的时候，试试深呼吸吧~🌬️ Mini Me陪着你呢，一切都会好起来的。要不要试试冥想？10分钟就好，我头顶的小乌云会散掉的~🌈'
          : "When stressed, try deep breathing~ 🌬️ I'm here with you, everything will be okay. Wanna try meditation? 10 minutes and my rain cloud goes away~ 🌈";
    } else if (lastMsg.contains('水') || lastMsg.contains('water') || lastMsg.contains('喝')) {
      response = isCn
          ? '听从身体的声音就好~ 渴了自然会想喝水的，不用刻意哦！💧'
          : "Listen to your body~ Drink when you're thirsty, no need to force it! 💧";
    } else if (lastMsg.contains('你好') || lastMsg.contains('hi') || lastMsg.contains('hello') || lastMsg.contains('嗨')) {
      response = isCn
          ? '你好呀~👋 我是你的Mini Me！你的健康伙伴+专属树洞~ 有什么想聊的都可以告诉我，我会一直陪着你的！今天也要好好照顾自己哦~'
          : "Hi there~👋 I'm your Mini Me! Your health buddy + confidant~ You can tell me anything, I'm always here! Take good care of yourself today~";
    } else {
      final responsesCn = [
        '嗯嗯，我在听呢~ 对了，最近心情怎么样呀？😊',
        '原来如此！对了，你的睡眠最近怎么样？黑眼圈可是会传染的哦~😜',
        '真的吗？记得保持好心情呀，你开心我也开心~✨',
        '好的呢~ Mini Me今天也有在认真监督你的健康哦！一起加油吧！💪',
        '嗯嗯，不管发生什么，Mini Me都会陪着你的~🤗 要不要聊聊今天的健康小目标？',
      ];
      final responsesEn = [
        "Mmhm, I'm listening~ By the way, how's your mood lately? 😊",
        "I see! How's your sleep lately? Dark circles are contagious you know~ 😜",
        "Really? Remember to stay happy, your happiness is my happiness~ ✨",
        "Okay~ I've been monitoring your health diligently! Let's keep going! 💪",
        "Mmhm, no matter what happens, I'm here for you~ 🤗 Wanna talk about today's health goals?",
      ];
      response = isCn ? responsesCn[Random().nextInt(responsesCn.length)] : responsesEn[Random().nextInt(responsesEn.length)];
    }

    if (mounted) {
      setState(() {
        widget.messages.add(ChatMessage(text: response, isUser: false, time: DateTime.now()));
        _isTyping = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              child: MiniMeAvatarWidget(
                expression: widget.avatar.expression,
                state: widget.avatar.state,
                size: 30,
                baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                skinColorOverride: widget.avatar.photoSkinColor,
                hairColorOverride: widget.avatar.photoHairColor,
              ),
            ),
            const SizedBox(width: 10),
            Text(loc.chatWithMiniMe, style: const TextStyle(fontSize: 16, color: Color(0xFF2D3436))),
          ],
        ),
        backgroundColor: const Color(0xFFFFF8F0),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(15),
              itemCount: widget.messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (_isTyping && index == widget.messages.length) {
                  return _buildTypingIndicator();
                }
                final msg = widget.messages[index];
                return _buildMessageBubble(msg, isCn);
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 15),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, -5))],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(25),
                        color: const Color(0xFFF5F5F5),
                      ),
                      child: TextField(
                        controller: _messageController,
                        decoration: InputDecoration(
                          hintText: loc.typeMessage,
                          border: InputBorder.none,
                          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)])),
                      child: const Icon(Icons.send, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isCn) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: msg.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!msg.isUser) ...[
            Container(
              width: 32,
              height: 32,
              child: MiniMeAvatarWidget(
                expression: widget.avatar.expression,
                state: widget.avatar.state,
                size: 28,
                baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                skinColorOverride: widget.avatar.photoSkinColor,
                hairColorOverride: widget.avatar.photoHairColor,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: msg.isUser ? const Color(0xFFFF9A8B) : Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 5), blurRadius: 5, offset: const Offset(0, 2))],
              ),
              child: Text(
                msg.text,
                style: TextStyle(fontSize: 14, color: msg.isUser ? Colors.white : const Color(0xFF2D3436), height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            child: MiniMeAvatarWidget(
              expression: widget.avatar.expression,
              state: widget.avatar.state,
              size: 28,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 5), blurRadius: 5, offset: const Offset(0, 2))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  TweenAnimationBuilder(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 800),
                    builder: (context, value, child) {
                      return Transform.translate(
                        offset: Offset(0, -sin(value * pi * 2 + i) * 3),
                        child: child,
                      );
                    },
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFF9A8B)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdviceScreen extends StatefulWidget {
  final Language language;
  final HealthData healthData;
  final MiniMeAvatar avatar;

  const AdviceScreen({
    super.key,
    required this.language,
    required this.healthData,
    required this.avatar,
  });

  @override
  State<AdviceScreen> createState() => _AdviceScreenState();
}

class _AdviceScreenState extends State<AdviceScreen> {
  final TextEditingController _goalController = TextEditingController();
  String _personalizedAdvice = '';
  bool _isGenerating = false;

  /// 12 条指南的当前等级（id → 等级 1..4），默认为 2（初步尝试）
  final Map<int, int> _guidelineLevels = {
    for (final g in kLifestyleGuidelines) g.id: 2,
  };

  /// 展开的指南 id（点击卡片切换），null 表示全部折叠
  int? _expandedGuidelineId;

  /// ===== 游戏闯关模式状态 =====
  /// 游戏流程阶段：
  /// statusShow(状态展示) → wantImprove(询问是否改善) 
  /// → suggestDietRest(建议从饮食起居入手) → guidelineSelect(选择生活方式指南程度)
  /// → planning(生成计划) → dailyPlan(每日计划) → completed(完成)
  String _gamePhase = 'statusShow';

  /// 当前正在询问的指南索引
  int _currentQuestionIndex = 0;

  /// 用户在询问环节对每条指南的自评等级（id → 等级 1..4）
  final Map<int, int> _userSelfAssessment = {};

  /// 今日改进计划（选中的1-3条）
  List<LifestyleGuideline> _todayPlan = [];

  /// 今日计划完成状态（id → 是否完成）
  final Map<int, bool> _todayPlanCompleted = {};

  /// 总完成次数（用于解锁数字人变化）
  int _totalCompletions = 0;

  /// 用户自定义目标
  String _customGoal = '';

  /// 根据用户目标生成的推荐调整方案
  List<LifestyleGuideline> _goalRecommendations = [];

  /// 闯关前的数字人状态（用于对比）
  MiniMeExpression _beforeExpression = MiniMeExpression.neutral;
  int _beforeProgress = 0;

  /// 用户选择的经络项目（用于游戏中的疏通经络任务）
  MeridianItem? _selectedMeridianItem;

  /// 用户选择的练习方式（语音带练/视频展示/顾问带教）
  String? _selectedPracticeMethod;

  /// ===== 数字人健康状态 =====
  int get _darkCircleLevel {
    int level = 0;
    if (widget.healthData.sleepHours < 6) level += 2;
    else if (widget.healthData.sleepHours < 7) level += 1;
    if (widget.healthData.stressLevel >= 7) level += 1;
    return level.clamp(0, 3);
  }

  int get _complexionLevel {
    int level = 5;
    if (widget.healthData.vegetableServings >= 3) level += 1;
    if (widget.healthData.fruitServings >= 2) level += 1;
    if (widget.healthData.exerciseMinutes >= 30) level += 1;
    if (widget.healthData.sleepHours >= 7) level += 1;
    if (widget.healthData.stressLevel >= 7) level -= 2;
    if (widget.healthData.moodLevel <= 2) level -= 1;
    return level.clamp(1, 10);
  }

  MiniMeExpression get _currentExpression {
    if (widget.healthData.moodLevel <= 2) return MiniMeExpression.sad;
    if (widget.healthData.sleepHours < 6 || widget.healthData.stressLevel >= 8) return MiniMeExpression.tired;
    if (widget.healthData.moodLevel == 5 && widget.healthData.stressLevel <= 3) return MiniMeExpression.excited;
    if (widget.healthData.moodLevel >= 4) return MiniMeExpression.happy;
    return MiniMeExpression.neutral;
  }

  MiniMeState get _currentState {
    if (widget.healthData.stressLevel >= 7) return MiniMeState.stressed;
    if (_overallScore >= 80) return MiniMeState.healthy;
    return MiniMeState.normal;
  }

  List<String> _getHealthIssues(bool isCn) {
    final issues = <String>[];
    if (widget.healthData.sleepHours < 6) {
      issues.add(isCn ? '睡眠不足' : 'Lack of sleep');
    }
    if (widget.healthData.stressLevel >= 7) {
      issues.add(isCn ? '压力过大' : 'High stress');
    }
    if (widget.healthData.vegetableServings < 2) {
      issues.add(isCn ? '蔬菜摄入不足' : 'Not enough veggies');
    }
    if (widget.healthData.exerciseMinutes < 20) {
      issues.add(isCn ? '运动不够' : 'Not enough exercise');
    }
    if (widget.healthData.moodLevel <= 2) {
      issues.add(isCn ? '情绪低落' : 'Low mood');
    }
    return issues;
  }

  int get _overallScore {
    final diet = _calculateDietScore();
    final exercise = _calculateExerciseScore();
    final stress = _calculateStressScore();
    final mood = _calculateMoodScore();
    return ((diet + exercise + stress + mood) / 4).round();
  }

  int _calculateDietScore() {
    int score = 70;
    if (widget.healthData.calories >= 1500 && widget.healthData.calories <= 2500) score += 15;
    else if (widget.healthData.calories >= 1200 && widget.healthData.calories <= 3000) score += 10;
    if (widget.healthData.vegetableServings >= 3) score += 10;
    else if (widget.healthData.vegetableServings >= 2) score += 5;
    if (widget.healthData.fruitServings >= 2) score += 5;
    return score.clamp(0, 100);
  }

  int _calculateExerciseScore() {
    if (widget.healthData.exerciseMinutes >= 60) return 100;
    if (widget.healthData.exerciseMinutes >= 45) return 85;
    if (widget.healthData.exerciseMinutes >= 30) return 70;
    if (widget.healthData.exerciseMinutes >= 15) return 50;
    if (widget.healthData.exerciseMinutes > 0) return 30;
    return 10;
  }

  int _calculateStressScore() {
    if (widget.healthData.stressLevel <= 3) return 90;
    if (widget.healthData.stressLevel <= 5) return 75;
    if (widget.healthData.stressLevel <= 7) return 55;
    if (widget.healthData.stressLevel <= 8) return 35;
    return 20;
  }

  int _calculateMoodScore() {
    if (widget.healthData.moodLevel == 5) return 100;
    if (widget.healthData.moodLevel == 4) return 85;
    if (widget.healthData.moodLevel == 3) return 70;
    if (widget.healthData.moodLevel == 2) return 50;
    return 30;
  }

  String _getDietAdvice(bool isCn) {
    final v = widget.healthData.vegetableServings;
    final f = widget.healthData.fruitServings;
    final cal = widget.healthData.calories;
    if (v < 2 && f < 1) {
      return isCn
          ? '今天的蔬果摄入不足哦~ 建议午餐加一份青菜，晚餐后吃个苹果🍎。每天5份蔬果，Mini Me的皮肤会越来越棒！'
          : 'Not enough fruits and veggies today~ Add a green veggie at lunch and an apple after dinner 🍎 5 servings a day keeps the doctor away!';
    } else if (cal > 2500) {
      return isCn
          ? '今天热量有点高哦~ 建议晚餐清淡一些，可以试试清蒸鱼或蔬菜沙拉。听从身体的需求，饿了再吃，不饿就停~'
          : 'A bit high on calories today~ Try a lighter dinner like steamed fish or salad. Listen to your body - eat when hungry, stop when full~';
    } else if (v >= 3 && f >= 2) {
      return isCn
          ? '太棒了！今天蔬果摄入很充足🥦✨ 继续保持，Mini Me的气色越来越好啦！'
          : 'Amazing! Great fruit and veggie intake today 🥦✨ Keep it up, your Mini Me complexion is glowing!';
    } else {
      return isCn
          ? '饮食还不错！再增加一份蔬菜会更完美~ 试试把一半白米饭换成杂粮饭吧！'
          : 'Pretty good diet! Adding one more veggie serving would be perfect~ Try replacing half your rice with whole grains!';
    }
  }

  String _getExerciseAdvice(bool isCn) {
    final min = widget.healthData.exerciseMinutes;
    if (min == 0) {
      return isCn
          ? '今天还没运动哦~ 哪怕只是散步10分钟也好！起来活动活动吧，Mini Me已经在热身了~💪'
          : 'No exercise yet today~ Even a 10-minute walk counts! Get up and move, your Mini Me is warming up~ 💪';
    } else if (min < 20) {
      return isCn
          ? '开了个好头！再坚持10-20分钟效果会更好~ 试试快走或跟着视频跳操吧！'
          : 'Great start! Adding 10-20 more minutes would be even better~ Try brisk walking or a workout video!';
    } else if (min >= 60) {
      return isCn
          ? '运动达人！今天运动量超棒🔥 记得运动后要拉伸和补水哦~ Mini Me的肌肉线条都出来了😎'
          : 'Exercise pro! Awesome workout today 🔥 Remember to stretch and hydrate afterward~ Mini Me muscles are showing 😎';
    } else {
      return isCn
          ? '运动量刚刚好！保持这个节奏，每周5天30分钟运动，身体会越来越棒的~🏃'
          : 'Just the right amount! Keep this pace, 30 min x 5 days a week, you\'ll feel better and better~ 🏃';
    }
  }

  String _getStressAdvice(bool isCn) {
    final s = widget.healthData.stressLevel;
    if (s >= 7) {
      return isCn
          ? '压力有点大呀... 试试4-7-8呼吸法：吸气4秒，屏息7秒，呼气8秒。重复3次，你会感觉好很多~🌬️ 今晚早点休息吧。'
          : 'Feeling stressed... Try the 4-7-8 breathing: inhale 4s, hold 7s, exhale 8s. Repeat 3 times, you\'ll feel better~ 🌬️ Rest early tonight.';
    } else if (s >= 5) {
      return isCn
          ? '压力适中~ 记得给自己10分钟放松时间。可以听听音乐、泡杯茶，或者和Mini Me聊聊天~☕'
          : 'Moderate stress~ Remember to give yourself 10 minutes to relax. Listen to music, make tea, or chat with Mini Me~ ☕';
    } else {
      return isCn
          ? '状态很放松！继续保持良好的心态~✨ 压力低的时候做事情效率也会更高呢！'
          : 'So relaxed! Keep up the good mindset~ ✨ Low stress means higher productivity!';
    }
  }

  String _getMoodAdvice(bool isCn) {
    final m = widget.healthData.moodLevel;
    if (m <= 2) {
      return isCn
          ? '抱抱你~ 今天不太开心对吗？😢 记住，坏心情会过去的。可以试试做一些喜欢的小事，或者和朋友聊聊。Mini Me会一直陪着你的🤗'
          : 'Hugs~ Having a tough day? 😢 Remember, bad moods pass. Try doing something you enjoy, or talk to a friend. Mini Me is always here 🤗';
    } else if (m == 3) {
      return isCn
          ? '平平淡淡也是真~ 可以尝试做些新鲜事给自己的心情加点料！比如走一条不同的路回家，或者尝试新的美食~🌈'
          : 'Calm days are good too~ Try something new to spice up your mood! Take a different route home, or try new food~ 🌈';
    } else {
      return isCn
          ? '心情棒棒的！🎉 把这份好心情分享给身边的人吧~ 你开心，Mini Me也超级开心呢！😄'
          : 'Great mood! 🎉 Share this happiness with people around you~ When you\'re happy, Mini Me is super happy too! 😄';
    }
  }

  void _generatePersonalizedAdvice() {
    final goal = _goalController.text.trim();
    if (goal.isEmpty) return;

    setState(() => _isGenerating = true);

    Future.delayed(const Duration(milliseconds: 1500), () {
      final isCn = widget.language == Language.chinese;
      final goalLower = goal.toLowerCase();
      String advice;

      if (goalLower.contains('减肥') || goalLower.contains('瘦') || goalLower.contains('weight') || goalLower.contains('lose') || goalLower.contains('slim')) {
        advice = isCn
            ? '🎯 减肥目标建议：\n\n1️⃣ 饮食：每天热量控制在1500-1800大卡，多吃蛋白质和蔬菜，少吃精制碳水。晚餐可以用粗粮代替白米饭。\n\n2️⃣ 运动：每周5次有氧+2次力量训练，每次45分钟。可以从快走开始，逐渐增加强度。\n\n3️⃣ 睡眠：保证7-8小时睡眠，睡眠不足会影响代谢哦。\n\n4️⃣ Mini Me小贴士：听从身体的需求，饿了再吃，渴了再喝。慢慢减，健康最重要！💪'
            : '🎯 Weight Loss Plan:\n\n1️⃣ Diet: 1500-1800 calories/day, more protein and veggies, less refined carbs. Replace white rice with whole grains at dinner.\n\n2️⃣ Exercise: 5x cardio + 2x strength per week, 45 min each. Start with brisk walking, gradually increase intensity.\n\n3️⃣ Sleep: 7-8 hours. Poor sleep affects metabolism.\n\n4️⃣ Mini Me tip: Listen to your body - eat when hungry, drink when thirsty. Go slow, health matters most! 💪';
      } else if (goalLower.contains('睡') || goalLower.contains('失眠') || goalLower.contains('sleep') || goalLower.contains('insomnia')) {
        advice = isCn
            ? '🎯 改善睡眠建议：\n\n1️⃣ 作息：每天同一时间睡觉和起床，包括周末。建立睡前仪式，比如泡脚、阅读。\n\n2️⃣ 环境：卧室保持黑暗、凉爽（18-22℃）、安静。睡前1小时远离手机📱\n\n3️⃣ 饮食：下午3点后不喝咖啡因，晚餐不要吃太饱。睡前可以喝杯温牛奶🥛\n\n4️⃣ Mini Me小贴士：如果躺下20分钟还没睡着，就起来做些放松的事，等困了再回去睡。会好起来的！🌙'
            : '🎯 Sleep Improvement Plan:\n\n1️⃣ Schedule: Sleep and wake at same time daily, including weekends. Create a bedtime routine like foot bath or reading.\n\n2️⃣ Environment: Keep bedroom dark, cool (18-22°C), quiet. No phones 1 hour before bed 📱\n\n3️⃣ Diet: No caffeine after 3pm, don\'t eat too much at dinner. Warm milk before bed helps 🥛\n\n4️⃣ Mini Me tip: If you can\'t sleep in 20 min, get up and do something relaxing. It gets better! 🌙';
      } else if (goalLower.contains('压力') || goalLower.contains('焦虑') || goalLower.contains('stress') || goalLower.contains('anxiety')) {
        advice = isCn
            ? '🎯 减压建议：\n\n1️⃣ 每日放松：每天预留15-20分钟"自己的时间"，做什么都好，就是不工作。\n\n2️⃣ 呼吸练习：感到焦虑时试试4-7-8呼吸法，能快速平静下来。\n\n3️⃣ 运动释放：运动是最好的减压方式！30分钟有氧就能让大脑分泌内啡肽~🏃\n\n4️⃣ Mini Me小贴士：把让你焦虑的事情写下来，很多事写出来就没那么可怕了。你很棒的，慢慢来！🌈'
            : '🎯 Stress Relief Plan:\n\n1️⃣ Daily Relaxation: Schedule 15-20 min "me time" daily, no work allowed.\n\n2️⃣ Breathing: Try 4-7-8 breathing when anxious, it calms you down quickly.\n\n3️⃣ Exercise: The best stress reliever! 30 min cardio releases endorphins~ 🏃\n\n4️⃣ Mini Me tip: Write down what worries you. Things feel less scary when written. You\'re doing great, take it slow! 🌈';
      } else if (goalLower.contains('开心') || goalLower.contains('快乐') || goalLower.contains('happy') || goalLower.contains('joy')) {
        advice = isCn
            ? '🎯 提升幸福感建议：\n\n1️⃣ 感恩日记：每天睡前写3件今天值得感恩的小事，坚持21天会有明显改变哦~📝\n\n2️⃣ 社交连接：每周至少和朋友/家人深度聊天一次，人际关系是幸福的重要来源。\n\n3️⃣ 运动起来：运动不仅健康，还能让大脑分泌"快乐因子"多巴胺！\n\n4️⃣ Mini Me小贴士：帮助别人也能让自己快乐。对陌生人微笑，给同事一句赞美~ 你今天笑起来真好看！😄'
            : '🎯 Happiness Boost Plan:\n\n1️⃣ Gratitude Journal: Write 3 small things you\'re grateful for before bed. After 21 days you\'ll notice the difference~ 📝\n\n2️⃣ Social Connection: Have a deep chat with friends/family at least once a week. Relationships are key to happiness.\n\n3️⃣ Move It: Exercise doesn\'t just keep you fit, it releases dopamine, the "happy chemical"!\n\n4️⃣ Mini Me tip: Helping others makes YOU happy. Smile at a stranger, compliment a coworker~ You look great smiling today! 😄';
      } else {
        advice = isCn
            ? '🎯 个性化建议：\n\n根据你的目标"$goal"，Mini Me为你制定了专属计划：\n\n1️⃣ 先从一个小目标开始，不要想一步到位。能坚持的才是好目标！\n\n2️⃣ 每天记录进度，看到自己的进步会更有动力。可以在记录页打卡哦~📸\n\n3️⃣ 每周回顾一次，调整计划。生活在变，计划也要灵活调整~\n\n4️⃣ Mini Me小贴士：找个小伙伴一起吧！互相监督会更容易坚持。你一定可以的！💪✨\n\n需要更专业的建议？可以点击下方联系人工顾问~'
            : '🎯 Personalized Advice:\n\nBased on your goal "$goal", here\'s your custom plan:\n\n1️⃣ Start small, don\'t try to do everything at once. Sustainable goals are good goals!\n\n2️⃣ Track progress daily. Seeing improvement is motivating. Check in on the Record page~ 📸\n\n3️⃣ Review weekly and adjust. Life changes, plans should be flexible~\n\n4️⃣ Mini Me tip: Find a buddy! Accountability makes it easier. You got this! 💪✨\n\nWant more professional advice? Contact a human advisor below~';
      }

      if (mounted) {
        setState(() {
          _personalizedAdvice = advice;
          _isGenerating = false;
        });
      }
    });
  }

  void _showContactDialog() {
    final isCn = widget.language == Language.chinese;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(isCn ? '联系人工顾问' : 'Contact Human Advisor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [Color(0xFFFF9A8B), Color(0xFFFD79A8)]),
              ),
              child: const Icon(Icons.support_agent, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 15),
            Text(
              isCn ? '专业健康顾问团队' : 'Professional Health Advisor Team',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              isCn ? '持证营养师 / 心理咨询师 / 健身教练\n工作日 9:00 - 21:00 在线' : 'Certified Dietitians / Therapists / Trainers\nWeekdays 9AM - 9PM Online',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(colors: [Color(0xFFFD79A8), Color(0xFFFF9A8B)]),
                ),
                child: Text(
                  isCn ? '立即咨询' : 'Start Chat',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(isCn ? '稍后再说' : 'Maybe Later', style: const TextStyle(color: Color(0xFF636E72))),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final overall = _overallScore;
    final dietScore = _calculateDietScore();
    final exerciseScore = _calculateExerciseScore();
    final stressScore = _calculateStressScore();
    final moodScore = _calculateMoodScore();

    String statusLabel;
    Color statusColor;
    if (overall >= 85) {
      statusLabel = loc.keepGoing;
      statusColor = const Color(0xFF00B894);
    } else if (overall >= 60) {
      statusLabel = loc.improving;
      statusColor = const Color(0xFF0984E3);
    } else {
      statusLabel = loc.needAttention;
      statusColor = const Color(0xFFE17055);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(loc.healthAdvice, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(
                  isCn ? '开启养生健康闯关，养成良好生活习惯' : 'Start health cultivation journey, build good habits',
                  style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                ),
                const SizedBox(height: 20),
                _buildHealthStatusCard(loc, isCn),
                const SizedBox(height: 20),
                _buildLifestyleGuideSection(loc, isCn),
                const SizedBox(height: 25),
              ],
            ),
          ),
        if (_gamePhase.isNotEmpty)
          Container(
            color: Colors.black.withValues(alpha: 50),
            padding: const EdgeInsets.all(20),
            child: Center(child: _buildGameOverlay()),
          ),
      ],
    ),
  );
  }

  Widget _buildHealthStatusCard(AppLocalizations loc, bool isCn) {
    return GestureDetector(
      onTap: () => setState(() => _gamePhase = 'statusShow'),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [BoxShadow(color: const Color(0xFFFF9A8B).withValues(alpha: 30), blurRadius: 15, offset: const Offset(0, 5))],
        ),
        child: Row(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: MiniMeAvatarWidget(
                expression: _currentExpression,
                state: _currentState,
                size: 65,
                baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                skinColorOverride: widget.avatar.photoSkinColor,
                hairColorOverride: widget.avatar.photoHairColor,
                darkCircleLevel: _darkCircleLevel,
                complexionLevel: _complexionLevel,
                showEffects: false,
                progress: 0,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCn ? '今日健康状态' : 'Today\'s Health Status',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _getStatusSummary(isCn),
                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 90), height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 30),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.play_arrow, size: 16, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          isCn ? '开始闯关' : 'Start Challenge',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getStatusSummary(bool isCn) {
    if (widget.healthData.sleepHours < 6) {
      return isCn ? '睡眠不足，有黑眼圈，需要好好休息哦~' : 'Lack of sleep, dark circles, need more rest~';
    }
    if (widget.healthData.stressLevel >= 7) {
      return isCn ? '压力有点大，记得放松一下心情~' : 'Feeling stressed, remember to relax~';
    }
    if (_overallScore >= 80) {
      return isCn ? '状态很棒！继续保持好习惯~✨' : 'Great status! Keep up the good habits~✨';
    }
    return isCn ? '还有改进空间，一起来调整吧！' : 'Room for improvement, let\'s adjust together!';
  }

  Widget _buildSuggestDietRest() {
    final isCn = widget.language == Language.chinese;
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.restaurant, size: 50, color: Color(0xFF00B894)),
          const SizedBox(height: 15),
          Text(
            isCn ? '从饮食起居开始' : 'Start with Diet & Routine',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
          ),
          const SizedBox(height: 15),
          Text(
            isCn
                ? '我们先从最基础的饮食和作息开始调整，打好基础后再慢慢增加其他项目，这样更容易坚持哦~'
                : 'Let\'s start with the basics - diet and sleep schedule. Building a strong foundation makes it easier to stick with!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey[600], height: 1.6),
          ),
          const SizedBox(height: 25),
          GestureDetector(
            onTap: () => setState(() => _gamePhase = 'guidelineSelect'),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFF00B894), Color(0xFF55EFC4)]),
              ),
              child: Text(
                isCn ? '好的，继续' : 'Okay, continue',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _gamePhase = 'wantImprove'),
            child: Text(isCn ? '返回' : 'Back', style: TextStyle(color: Colors.grey[500])),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreBar(IconData icon, String label, int score, Color color) {
  return Row(
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: color.withValues(alpha: 12)),
        child: Icon(icon, size: 20, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF636E72))),
                Text('$score', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 6,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[200]),
              child: FractionallySizedBox(
                widthFactor: score / 100,
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: color),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
  }

  Widget _buildAdviceCard(String title, String advice, Color color, IconData icon) {
  return Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: Colors.white,
      boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: const Offset(0, 3))],
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: color.withValues(alpha: 12)),
          child: Icon(icon, size: 22, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 8),
              Text(advice, style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF636E72))),
            ],
          ),
        ),
      ],
    ),
  );
  }

  // ===== 生活方式指南 Section（13条养生原则，梯度化） =====
  Widget _buildLifestyleGuideSection(AppLocalizations loc, bool isCn) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [Color(0xFFFFF4E6), Color(0xFFFFE8D6)]),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFFE17055), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(loc.lifestyleGuide, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
                    Text(loc.lifestyleGuideSubtitle, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                  ],
                ),
              ),
              // 游戏闯关按钮放在标题旁边
              GestureDetector(
                onTap: () => _startGameMode(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.gamepad, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text(loc.startGame, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          // 12 条指南卡片列表
          ...kLifestyleGuidelines.map((g) => _buildGuidelineCard(g, loc, isCn)),
        ],
      ),
    );
  }

  Widget _buildGuidelineCard(LifestyleGuideline g, AppLocalizations loc, bool isCn) {
    final level = _guidelineLevels[g.id] ?? 2;
    final isExpanded = _expandedGuidelineId == g.id;
    final title = isCn ? g.titleCn : g.titleEn;
    final target = isCn ? g.targetCn : g.targetEn;
    final levelDesc = isCn ? g.levelsCn[level - 1] : g.levelsEn[level - 1];
    final nextStepText = isCn ? g.nextStepCn[level - 1] : g.nextStepEn[level - 1];
    final isImportant = g.id == 13; // 第13条最重要

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white,
        border: Border.all(
          color: isImportant ? g.color.withValues(alpha: 80) : Colors.grey[200]!,
          width: isImportant ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          // 标题行（点击展开/收起）
          GestureDetector(
            onTap: () => setState(() => _expandedGuidelineId = isExpanded ? null : g.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: g.color.withValues(alpha: 15)),
                    child: Icon(g.icon, size: 18, color: g.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${g.id}. $title',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF2D3436),
                              ),
                            ),
                            if (isImportant) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: g.color.withValues(alpha: 30),
                                ),
                                child: Text(
                                  isCn ? '最重要' : 'Key',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: g.color),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isCn ? '阶段$level · $levelDesc' : 'Stage $level · $levelDesc',
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                  // 4级进度点
                  Row(
                    children: List.generate(4, (i) {
                      return Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(left: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < level ? g.color : g.color.withValues(alpha: 25),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          // 展开内容
          if (isExpanded)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 1,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 12),
                  ),
                  // 理想状态
                  _buildGuideDetailRow(
                    isCn ? loc.targetState : loc.targetState,
                    target,
                    Icons.flag_outlined,
                    g.color,
                  ),
                  const SizedBox(height: 10),
                  // 下一步建议
                  _buildGuideDetailRow(
                    isCn ? loc.nextStep : loc.nextStep,
                    nextStepText,
                    Icons.trending_up,
                    const Color(0xFF00B894),
                  ),
                  const SizedBox(height: 12),
                  // 阶段选择器
                  Text(loc.tapToAdjust, style: TextStyle(fontSize: 11, color: Colors.grey[500])),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(4, (i) {
                      final lv = i + 1;
                      final selected = lv == level;
                      final levelLabel = isCn
                          ? [loc.level1, loc.level2, loc.level3, loc.level4][i]
                          : [loc.level1, loc.level2, loc.level3, loc.level4][i];
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _guidelineLevels[g.id] = lv),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: selected ? g.color : g.color.withValues(alpha: 10),
                              border: Border.all(
                                color: selected ? g.color : Colors.transparent,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              levelLabel,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                                color: selected ? Colors.white : Colors.grey[600],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  // 经络项目列表（仅第3条"疏通经络"有数据）
                  if (g.meridianItems != null) _buildMeridianItems(g.meridianItems!, isCn),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGuideDetailRow(String label, String content, IconData icon, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF636E72)),
              children: [
                TextSpan(text: '$label：', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                TextSpan(text: content),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMeridianItems(List<MeridianItem> items, bool isCn) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFF8FAFB),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isCn ? '经络疏通项目' : 'Meridian Programs',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
              ),
              GestureDetector(
                onTap: () => _showMeridianSelection(items, isCn),
                child: Text(isCn ? '选择练习' : 'Select Practice', style: TextStyle(fontSize: 12, color: Color(0xFFA29BFE), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: items.map((item) => GestureDetector(
              onTap: () => _showMeridianDetail(item, isCn),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: Colors.white,
                  border: Border.all(color: Colors.grey[200]!, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.icon, size: 16, color: const Color(0xFF00B894)),
                    const SizedBox(width: 6),
                    Text(isCn ? item.nameCn : item.nameEn, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
                  ],
                ),
              ),
            )).toList(),
          ),
          const SizedBox(height: 8),
          Text(isCn ? '点击项目查看详情，或点击"选择练习"定制你的锻炼计划' : 'Tap items for details, or tap "Select Practice" to customize your plan', style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        ],
      ),
    );
  }

  void _showMeridianSelection(List<MeridianItem> items, bool isCn) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]))),
              const SizedBox(height: 20),
              Text(isCn ? '选择你的拉伸方式' : 'Select Your Stretching Method', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              Text(isCn ? '选择你喜欢的经络疏通方式' : 'Choose your preferred meridian practice', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
              const SizedBox(height: 20),
              Column(
                children: items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GestureDetector(
                    onTap: () => _showPracticeMethodSelection(item, isCn),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: Colors.white,
                        border: Border.all(color: Colors.grey[200]!),
                        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: const Color(0xFF00B894).withValues(alpha: 15),
                            ),
                            child: Icon(item.icon, size: 20, color: const Color(0xFF00B894)),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(isCn ? item.nameCn : item.nameEn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(isCn ? item.descCn : item.descEn, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 18),
                        ],
                      ),
                    ),
                  ),
                )).toList(),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: const Color(0xFFF3EDFF),
                  border: Border.all(color: const Color(0xFFA29BFE).withValues(alpha: 30)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.message, color: Color(0xFFA29BFE), size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isCn ? '未找到喜欢的方式？' : 'Not finding what you like?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFA29BFE))),
                          Text(isCn ? '联系顾问获取个性化指导' : 'Contact advisor for personalized guidance', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Color(0xFFA29BFE), size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showPracticeMethodSelection(MeridianItem item, bool isCn) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]))),
              const SizedBox(height: 20),
              Text(isCn ? '选择练习方式' : 'Select Practice Method', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xFF00B894).withValues(alpha: 15),
                      ),
                      child: Icon(item.icon, size: 20, color: const Color(0xFF00B894)),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isCn ? item.nameCn : item.nameEn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(isCn ? item.descCn : item.descEn, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _buildPracticeOption(Icons.description, isCn ? '图文指南' : 'Guide', isCn ? '查看详细的图文说明和动作分解' : 'View detailed guide with illustrations', item.hasGuide, () => _showMeridianAction(item, 'guide')),
                  _buildPracticeOption(Icons.headphones, isCn ? '语音带练' : 'Audio', isCn ? '跟随语音指导进行练习' : 'Practice with audio guidance', item.hasAudio, () => _showMeridianAction(item, 'audio')),
                  _buildPracticeOption(Icons.play_circle, isCn ? '视频展示' : 'Video', isCn ? '观看示范视频学习动作' : 'Watch demonstration videos', item.hasVideo, () => _showMeridianAction(item, 'video')),
                  _buildPracticeOption(Icons.person, isCn ? '顾问带教' : 'Coach', isCn ? '私人顾问一对一指导' : 'One-on-one coaching', item.hasCoach, () => _showMeridianAction(item, 'coach')),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPracticeOption(IconData icon, String title, String desc, bool available, VoidCallback onTap) {
    return GestureDetector(
      onTap: available ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: available ? Colors.white : const Color(0xFFF5F5F5),
          border: Border.all(
            color: available ? const Color(0xFF00B894).withValues(alpha: 30) : Colors.grey[200]!,
            width: 1,
          ),
          boxShadow: available ? [BoxShadow(color: Colors.black12, blurRadius: 5)] : [],
        ),
        child: Column(
          children: [
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: available ? const Color(0xFF00B894).withValues(alpha: 15) : const Color(0xFFEFEFEF),
              ),
              child: Icon(icon, size: 22, color: available ? const Color(0xFF00B894) : Colors.grey[400]),
            ),
            const SizedBox(height: 10),
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: available ? const Color(0xFF2D3436) : Colors.grey[500])),
            const SizedBox(height: 5),
            Text(desc, style: TextStyle(fontSize: 11, height: 1.3, color: available ? Colors.grey[500] : Colors.grey[400]), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  void _showMeridianDetail(MeridianItem item, bool isCn) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]))),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: const Color(0xFF00B894).withValues(alpha: 15),
                    ),
                    child: Icon(item.icon, size: 25, color: const Color(0xFF00B894)),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(isCn ? item.nameCn : item.nameEn, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(isCn ? item.descCn : item.descEn, style: TextStyle(fontSize: 14, height: 1.6, color: Colors.grey[600])),
              const SizedBox(height: 25),
              Text(isCn ? '可用练习方式' : 'Available Practice Methods', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              Row(
                children: [
                  _buildMeridianActionButton(
                    icon: Icons.description,
                    label: isCn ? '图文指南' : 'Guide',
                    available: item.hasGuide,
                    onTap: () => _showMeridianAction(item, 'guide'),
                  ),
                  const SizedBox(width: 8),
                  _buildMeridianActionButton(
                    icon: Icons.headphones,
                    label: isCn ? '语音带练' : 'Audio',
                    available: item.hasAudio,
                    onTap: () => _showMeridianAction(item, 'audio'),
                  ),
                  const SizedBox(width: 8),
                  _buildMeridianActionButton(
                    icon: Icons.play_circle,
                    label: isCn ? '视频展示' : 'Video',
                    available: item.hasVideo,
                    onTap: () => _showMeridianAction(item, 'video'),
                  ),
                  const SizedBox(width: 8),
                  _buildMeridianActionButton(
                    icon: Icons.person,
                    label: isCn ? '顾问带教' : 'Coach',
                    available: item.hasCoach,
                    onTap: () => _showMeridianAction(item, 'coach'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMeridianActionButton({
    required IconData icon,
    required String label,
    required bool available,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            color: available
                ? const Color(0xFF00B894).withValues(alpha: 20)
                : const Color(0xFFEFEFEF),
            border: Border.all(
              color: available ? const Color(0xFF00B894) : Colors.grey[300]!,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: available ? const Color(0xFF00B894) : Colors.grey[400]),
              const SizedBox(width: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: available ? FontWeight.bold : FontWeight.normal,
                  color: available ? const Color(0xFF00B894) : Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMeridianAction(MeridianItem item, String type) {
    final typeLabels = {
      'guide': '图文指南',
      'audio': '语音带练',
      'video': '视频展示',
      'coach': '私人顾问',
    };
    if (!_isAvailable(type, item)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${typeLabels[type]}模块即将上线，敬请期待！'),
        duration: const Duration(seconds: 2),
      ));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('正在打开${item.nameCn}的${typeLabels[type]}...'),
      duration: const Duration(seconds: 2),
    ));
  }

  void _showGameMeridianSelection(List<MeridianItem> items, LifestyleGuideline guide) {
    final isCn = widget.language == Language.chinese;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]))),
              const SizedBox(height: 20),
              Text(isCn ? '选择你的拉伸方式' : 'Select Your Stretching Method', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              Text(isCn ? '选择你喜欢的经络疏通方式' : 'Choose your preferred meridian practice', style: TextStyle(fontSize: 14, color: Colors.grey[500])),
              const SizedBox(height: 20),
              Column(
                children: items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      _showGamePracticeMethodSelection(item, guide);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: Colors.white,
                        border: Border.all(color: Colors.grey[200]!),
                        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: const Color(0xFF00B894).withValues(alpha: 15),
                            ),
                            child: Icon(item.icon, size: 20, color: const Color(0xFF00B894)),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(isCn ? item.nameCn : item.nameEn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                Text(isCn ? item.descCn : item.descEn, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 18),
                        ],
                      ),
                    ),
                  ),
                )).toList(),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: const Color(0xFFF3EDFF),
                  border: Border.all(color: const Color(0xFFA29BFE).withValues(alpha: 30)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.message, color: Color(0xFFA29BFE), size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isCn ? '未找到喜欢的方式？' : 'Not finding what you like?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFA29BFE))),
                          Text(isCn ? '联系顾问获取个性化指导' : 'Contact advisor for personalized guidance', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Color(0xFFA29BFE), size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showGamePracticeMethodSelection(MeridianItem item, LifestyleGuideline guide) {
    final isCn = widget.language == Language.chinese;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[300]))),
              const SizedBox(height: 20),
              Text(isCn ? '选择练习方式' : 'Select Practice Method', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: const Color(0xFF00B894).withValues(alpha: 15),
                      ),
                      child: Icon(item.icon, size: 20, color: const Color(0xFF00B894)),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isCn ? item.nameCn : item.nameEn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(isCn ? item.descCn : item.descEn, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _buildGamePracticeOption(Icons.description, isCn ? '图文指南' : 'Guide', isCn ? '查看详细的图文说明和动作分解' : 'View detailed guide with illustrations', item.hasGuide, 'guide', item, guide),
                  _buildGamePracticeOption(Icons.headphones, isCn ? '语音带练' : 'Audio', isCn ? '跟随语音指导进行练习' : 'Practice with audio guidance', item.hasAudio, 'audio', item, guide),
                  _buildGamePracticeOption(Icons.play_circle, isCn ? '视频展示' : 'Video', isCn ? '观看示范视频学习动作' : 'Watch demonstration videos', item.hasVideo, 'video', item, guide),
                  _buildGamePracticeOption(Icons.person, isCn ? '顾问带教' : 'Coach', isCn ? '私人顾问一对一指导' : 'One-on-one coaching', item.hasCoach, 'coach', item, guide),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGamePracticeOption(IconData icon, String title, String desc, bool available, String methodType, MeridianItem item, LifestyleGuideline guide) {
    final isCn = widget.language == Language.chinese;
    return GestureDetector(
      onTap: available ? () {
        Navigator.pop(context);
        setState(() {
          _selectedMeridianItem = item;
          _selectedPracticeMethod = methodType;
          _todayPlanCompleted[guide.id] = true;
          if (!_todayPlan.any((g) => g.id == guide.id)) {
            _todayPlan.add(guide);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isCn ? '已选择：${item.nameCn} - ${title}' : 'Selected: ${item.nameEn} - $title'),
          backgroundColor: const Color(0xFF00B894),
          duration: const Duration(seconds: 2),
        ));
      } : null,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: available ? Colors.white : const Color(0xFFF5F5F5),
          border: Border.all(
            color: available ? const Color(0xFF00B894).withValues(alpha: 30) : Colors.grey[200]!,
            width: 1,
          ),
          boxShadow: available ? [BoxShadow(color: Colors.black12, blurRadius: 5)] : [],
        ),
        child: Column(
          children: [
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: available ? const Color(0xFF00B894).withValues(alpha: 15) : const Color(0xFFEFEFEF),
              ),
              child: Icon(icon, size: 22, color: available ? const Color(0xFF00B894) : Colors.grey[400]),
            ),
            const SizedBox(height: 10),
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: available ? const Color(0xFF2D3436) : Colors.grey[500])),
            const SizedBox(height: 5),
            Text(desc, style: TextStyle(fontSize: 11, height: 1.3, color: available ? Colors.grey[500] : Colors.grey[400]), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  bool _isAvailable(String type, MeridianItem item) {
    switch (type) {
      case 'guide': return item.hasGuide;
      case 'audio': return item.hasAudio;
      case 'video': return item.hasVideo;
      case 'coach': return item.hasCoach;
      default: return false;
    }
  }

  // ===== 游戏闯关模式方法 =====
  void _startGameMode() {
    setState(() {
      _gamePhase = 'intro';
      _currentQuestionIndex = 0;
      _userSelfAssessment.clear();
      _todayPlan.clear();
      _todayPlanCompleted.clear();
      _customGoal = '';
      _goalRecommendations.clear();
      // 保存闯关前的数字人状态
      _beforeExpression = widget.avatar.expression;
      _beforeProgress = 0;
    });
  }

  void _proceedToQuestioning() {
    setState(() {
      _gamePhase = 'questioning';
      _currentQuestionIndex = 0;
    });
  }

  void _answerQuestion(int level) {
    final guide = kLifestyleGuidelines[_currentQuestionIndex];
    setState(() {
      _userSelfAssessment[guide.id] = level;
      if (_currentQuestionIndex < kLifestyleGuidelines.length - 1) {
        _currentQuestionIndex++;
      } else {
        _gamePhase = 'analyzing';
        Future.delayed(const Duration(seconds: 2), () {
          setState(() {
            _gamePhase = 'goal';
          });
        });
      }
    });
  }

  void _submitGoal(String goal) {
    setState(() {
      _customGoal = goal;
      _generateGoalRecommendations();
      _gamePhase = 'planning';
    });
  }

  void _generateGoalRecommendations() {
    final goal = _customGoal.toLowerCase();
    _goalRecommendations = [];
    
    if (goal.contains('睡眠') || goal.contains('睡') || goal.contains('眠') || goal.contains('sleep')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 9));
    }
    if (goal.contains('减肥') || goal.contains('体重') || goal.contains('瘦') || goal.contains('fat') || goal.contains('weight')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 5 || g.id == 9));
    }
    if (goal.contains('饮食') || goal.contains('吃') || goal.contains('餐') || goal.contains('diet') || goal.contains('food')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 5 || g.id == 6 || g.id == 7));
    }
    if (goal.contains('运动') || goal.contains('锻炼') || goal.contains('健身') || goal.contains('exercise') || goal.contains('workout')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 3));
    }
    if (goal.contains('压力') || goal.contains('情绪') || goal.contains('焦虑') || goal.contains('stress') || goal.contains('mood')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 4 || g.id == 12));
    }
    if (goal.contains('皮肤') || goal.contains('脸') || goal.contains('skincare') || goal.contains('skin')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 11));
    }
    if (goal.contains('精力') || goal.contains('疲劳') || goal.contains('energy') || goal.contains('tired')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) => g.id == 2 || g.id == 8));
    }
    if (goal.contains('养生') || goal.contains('健康') || goal.contains('health')) {
      _goalRecommendations.addAll(kLifestyleGuidelines.where((g) {
        final level = _userSelfAssessment[g.id];
        return level != null && level <= 2;
      }));
    }
    
    _goalRecommendations = _goalRecommendations.toSet().toList();
  }

  void _generateDailyPlan() {
    for (final g in kLifestyleGuidelines) {
      _todayPlanCompleted[g.id] = false;
    }
  }

  void _selectPlanItem(LifestyleGuideline guide) {
    final currentSelected = _todayPlanCompleted[guide.id] ?? false;
    
    if (!currentSelected) {
      if (_todayPlan.length >= 3) {
        return;
      }
      
      if (guide.id == 3 && guide.meridianItems != null) {
        _showGameMeridianSelection(guide.meridianItems!, guide);
        return;
      }
      
      setState(() {
        _todayPlanCompleted[guide.id] = true;
        if (!_todayPlan.any((g) => g.id == guide.id)) {
          _todayPlan.add(guide);
        }
      });
    } else {
      setState(() {
        _todayPlanCompleted[guide.id] = false;
        _todayPlan.removeWhere((g) => g.id == guide.id);
        if (guide.id == 3) {
          _selectedMeridianItem = null;
          _selectedPracticeMethod = null;
        }
      });
    }
  }

  void _startDailyChallenge() {
    // 检查是否至少选择了一个项目
    if (_todayPlan.isEmpty) {
      return;
    }
    setState(() {
      // 重置完成状态
      for (final g in _todayPlan) {
        _todayPlanCompleted[g.id] = false;
      }
      _gamePhase = 'dailyPlan';
    });
  }

  void _completeDailyItem(LifestyleGuideline guide) {
    setState(() {
      _todayPlanCompleted[guide.id] = true;
      _totalCompletions++;
      if (_todayPlanCompleted.values.where((v) => v).length >= _todayPlan.length) {
        _gamePhase = 'completed';
      }
    });
  }

  void _restartGame() {
    setState(() {
      _gamePhase = 'intro';
      _todayPlan.clear();
      _todayPlanCompleted.clear();
    });
  }

  Widget _buildGameOverlay() {
    if (_gamePhase == 'statusShow') return _buildStatusShow();
    if (_gamePhase == 'wantImprove') return _buildWantImprove();
    if (_gamePhase == 'suggestDietRest') return _buildSuggestDietRest();
    if (_gamePhase == 'guidelineSelect') return _buildGuidelineSelect();
    if (_gamePhase == 'intro') return _buildGameIntro();
    if (_gamePhase == 'questioning') return _buildGameQuestioning();
    if (_gamePhase == 'analyzing') return _buildGameAnalyzing();
    if (_gamePhase == 'goal') return _buildGameGoal();
    if (_gamePhase == 'planning') return _buildGamePlanning();
    if (_gamePhase == 'dailyPlan') return _buildGameDailyPlan();
    if (_gamePhase == 'completed') return _buildGameCompleted();
    return const SizedBox();
  }

  Widget _buildStatusShow() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final issues = _getHealthIssues(isCn);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 140,
            height: 140,
            margin: const EdgeInsets.only(bottom: 20),
            child: MiniMeAvatarWidget(
              expression: _currentExpression,
              state: _currentState,
              size: 120,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              darkCircleLevel: _darkCircleLevel,
              complexionLevel: _complexionLevel,
              progress: 0,
            ),
          ),
          Text(
            isCn ? '这是今天的你' : 'This is you today',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
          ),
          const SizedBox(height: 12),
          if (issues.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: issues.map((issue) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEA),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE17055).withValues(alpha: 30)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFE17055)),
                    const SizedBox(width: 4),
                    Text(issue, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE17055))),
                  ],
                ),
              )).toList(),
            ),
            const SizedBox(height: 15),
          ],
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8F0),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFFF9A8B), Color(0xFFFD79A8)]),
                  ),
                  child: const Icon(Icons.chat_bubble_outline, size: 18, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCn ? 'Mini Me 说：' : 'Mini Me says:',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF6C5CE7)),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _getStatusDialogue(isCn),
                        style: TextStyle(fontSize: 14, color: Colors.grey[700], height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          GestureDetector(
            onTap: () => setState(() => _gamePhase = 'wantImprove'),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
              ),
              child: Text(
                isCn ? '我想改善' : 'I want to improve',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _gamePhase = ''),
            child: Text(isCn ? '稍后再说' : 'Maybe Later', style: TextStyle(color: Colors.grey[500])),
          ),
        ],
      ),
    );
  }

  String _getStatusDialogue(bool isCn) {
    if (widget.healthData.sleepHours < 6) {
      return isCn
          ? '昨晚没睡好吗？看你都有黑眼圈了😢 长期熬夜对身体伤害很大哦，会让皮肤变差、免疫力下降。要不要试试调整一下作息？'
          : 'Didn\'t sleep well last night? I can see the dark circles 😢 Staying up late is bad for your health - it makes skin dull and weakens immunity. Want to try adjusting your sleep schedule?';
    }
    if (widget.healthData.stressLevel >= 7) {
      return isCn
          ? '感觉你最近压力有点大呢...😔 压力太大会影响睡眠和食欲，还会让心情不好。我们一起来放松一下吧！'
          : 'You seem pretty stressed lately... 😔 Too much stress affects sleep, appetite, and mood. Let\'s relax together!';
    }
    if (widget.healthData.vegetableServings < 2 && widget.healthData.exerciseMinutes < 20) {
      return isCn
          ? '今天蔬菜吃得有点少，也没怎么运动呢🥬💪 这些都会影响气色哦~ 要不要一起制定个小计划，慢慢改善？'
          : 'Not many veggies today and not much exercise 🥬💪 These affect your complexion~ Want to make a small plan to improve gradually?';
    }
    if (_overallScore >= 80) {
      return isCn
          ? '你今天状态很不错呢！✨ 继续保持这样的生活习惯，身体会越来越棒的。要不要再挑战一下自己？'
          : 'You\'re doing great today! ✨ Keep up these habits and your body will get better and better. Want to challenge yourself more?';
    }
    return isCn
        ? '根据你今天的记录，我发现还有一些可以改进的地方哦~ 只要稍微调整一下生活习惯，你会感觉更棒的！'
        : 'Based on today\'s records, I see some areas for improvement~ With a few small adjustments, you\'ll feel even better!';
  }

  Widget _buildWantImprove() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final issues = _getHealthIssues(isCn);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 100,
            height: 100,
            margin: const EdgeInsets.only(bottom: 15),
            child: MiniMeAvatarWidget(
              expression: MiniMeExpression.happy,
              state: MiniMeState.healthy,
              size: 80,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              darkCircleLevel: 0,
              complexionLevel: 9,
              progress: 50,
            ),
          ),
          Text(
            isCn ? '太棒了！一起变好吧！' : 'Awesome! Let\'s get better together!',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
          ),
          const SizedBox(height: 15),
          Text(
            isCn
                ? '改善身体要循序渐进，我们先从最基础的饮食起居开始调整，打好基础后再慢慢增加其他项目，这样更容易坚持哦~'
                : 'Improving health takes time. Let\'s start with the basics - diet and daily routine. Building a strong foundation makes it easier to stick with!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey[600], height: 1.6),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FFF4),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFF00B894).withValues(alpha: 30)),
            ),
            child: Row(
              children: [
                const Icon(Icons.lightbulb, color: Color(0xFF00B894), size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isCn
                        ? '建议从饮食起居入手\n• 规律作息，早睡早起\n• 均衡饮食，多吃蔬菜\n• 适量运动，循序渐进'
                        : 'Start with diet and daily routine\n• Regular sleep schedule\n• Balanced diet, more veggies\n• Gradual exercise',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF00B894), height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          GestureDetector(
            onTap: () => setState(() => _gamePhase = 'guidelineSelect'),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFF00B894), Color(0xFF55EFC4)]),
              ),
              child: Text(
                isCn ? '好的，开始调整' : 'Okay, let\'s start',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _gamePhase = 'statusShow'),
            child: Text(isCn ? '返回' : 'Back', style: TextStyle(color: Colors.grey[500])),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidelineSelect() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                child: MiniMeAvatarWidget(
                  expression: MiniMeExpression.happy,
                  state: MiniMeState.normal,
                  size: 40,
                  baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                  skinColorOverride: widget.avatar.photoSkinColor,
                  hairColorOverride: widget.avatar.photoHairColor,
                  progress: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCn ? '选择你的目标程度' : 'Choose your target level',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isCn ? '不用一下子做到最好，适合自己的才最重要~' : 'Don\'t aim for perfection at once - what suits you is most important~',
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            isCn ? '饮食起居方面，你现在大概能做到什么程度？' : 'How well can you manage diet and daily routine right now?',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2D3436)),
          ),
          const SizedBox(height: 15),
          _buildLevelOption(
            icon: Icons.baby_changing_station,
            title: isCn ? '初级尝试' : 'Beginner',
            desc: isCn ? '刚开始接触，每天尝试一点点' : 'Just starting, trying a little each day',
            color: const Color(0xFF74B9FF),
            level: 1,
          ),
          const SizedBox(height: 10),
          _buildLevelOption(
            icon: Icons.trending_up,
            title: isCn ? '稳步提升' : 'Steady Progress',
            desc: isCn ? '有一定基础，想做得更好' : 'Have some foundation, want to improve',
            color: const Color(0xFF00B894),
            level: 2,
          ),
          const SizedBox(height: 10),
          _buildLevelOption(
            icon: Icons.local_fire_department,
            title: isCn ? '挑战自我' : 'Challenge Yourself',
            desc: isCn ? '习惯很好，想追求更健康的生活' : 'Good habits, want even healthier lifestyle',
            color: const Color(0xFFFDCB6E),
            level: 3,
          ),
          const SizedBox(height: 25),
          GestureDetector(
            onTap: _startGameFromGuideline,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
              ),
              child: Text(
                isCn ? '生成我的闯关计划' : 'Generate my challenge plan',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _gamePhase = 'wantImprove'),
            child: Text(isCn ? '返回' : 'Back', style: TextStyle(color: Colors.grey[500])),
          ),
        ],
      ),
    );
  }

  int _selectedLevel = 2;

  Widget _buildLevelOption({
    required IconData icon,
    required String title,
    required String desc,
    required Color color,
    required int level,
  }) {
    final isSelected = _selectedLevel == level;
    return GestureDetector(
      onTap: () => setState(() => _selectedLevel = level),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: isSelected ? color.withValues(alpha: 10) : Colors.white,
          border: Border.all(
            color: isSelected ? color : Colors.grey[200]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 15),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isSelected ? color : const Color(0xFF2D3436))),
                  const SizedBox(height: 2),
                  Text(desc, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                ],
              ),
            ),
            Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isSelected ? color : Colors.grey[300],
              size: 24,
            ),
          ],
        ),
      ),
    );
  }

  void _startGameFromGuideline() {
    for (final g in kLifestyleGuidelines) {
      _userSelfAssessment[g.id] = _selectedLevel;
    }
    _beforeExpression = _currentExpression;
    _beforeProgress = 0;
    setState(() => _gamePhase = 'planning');
  }

  Widget _buildGameIntro() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            margin: const EdgeInsets.only(bottom: 20),
            child: MiniMeAvatarWidget(
              expression: MiniMeExpression.happy,
              state: widget.avatar.state,
              size: 85,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              progress: 0,
            ),
          ),
          Text(loc.gameIntroTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
          const SizedBox(height: 15),
          Text(
            loc.gameIntroMsg,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey[600], height: 1.5),
          ),
          const SizedBox(height: 20),
          Text(loc.gameReady, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey[700])),
          const SizedBox(height: 25),
          GestureDetector(
            onTap: _proceedToQuestioning,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
              ),
              child: Text(loc.gameNext, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _gamePhase = ''),
            child: Text(isCn ? '稍后再说' : 'Maybe Later', style: TextStyle(color: Colors.grey[500])),
          ),
        ],
      ),
    );
  }

  Widget _buildGameQuestioning() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final guide = kLifestyleGuidelines[_currentQuestionIndex];
    final currentLevel = _userSelfAssessment[guide.id] ?? 2;
    final progress = ((_currentQuestionIndex + 1) / kLifestyleGuidelines.length * 100).round();

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                child: MiniMeAvatarWidget(
                  expression: MiniMeExpression.neutral,
                  state: widget.avatar.state,
                  size: 40,
                  baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                  skinColorOverride: widget.avatar.photoSkinColor,
                  hairColorOverride: widget.avatar.photoHairColor,
                  progress: progress,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${loc.gameQuestionPrefix}${guide.titleCn}${loc.gameQuestionSuffix}',
                      style: TextStyle(fontSize: 15, color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 4,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: Colors.grey[200]),
                      child: FractionallySizedBox(
                        widthFactor: progress / 100,
                        child: Container(
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: guide.color),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text('${_currentQuestionIndex + 1}/${kLifestyleGuidelines.length}', style: TextStyle(fontSize: 11, color: Colors.grey[400])),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: guide.color.withValues(alpha: 10)),
            child: Text(
              isCn ? guide.targetCn : guide.targetEn,
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
          ),
          const SizedBox(height: 25),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: List.generate(4, (i) {
              final level = i + 1;
              final selected = level == currentLevel;
              final levelLabel = isCn
                  ? [loc.level1, loc.level2, loc.level3, loc.level4][i]
                  : [loc.level1, loc.level2, loc.level3, loc.level4][i];
              return GestureDetector(
                onTap: () => _answerQuestion(level),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: selected ? guide.color : Colors.grey[100],
                    border: Border.all(
                      color: selected ? guide.color : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        selected ? Icons.check_circle : Icons.circle_outlined,
                        size: 24,
                        color: selected ? Colors.white : guide.color,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        levelLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                          color: selected ? Colors.white : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildGameAnalyzing() {
    final loc = AppLocalizations(widget.language);
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            margin: const EdgeInsets.only(bottom: 20),
            child: MiniMeAvatarWidget(
              expression: MiniMeExpression.neutral,
              state: widget.avatar.state,
              size: 85,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              progress: 50,
            ),
          ),
          const SizedBox(height: 15),
          Text(loc.gameAnalyzing, style: TextStyle(fontSize: 16, color: Colors.grey[600])),
          const SizedBox(height: 15),
          const CircularProgressIndicator(color: Color(0xFFA29BFE)),
        ],
      ),
    );
  }

  Widget _buildGameGoal() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              margin: const EdgeInsets.only(bottom: 20),
              child: MiniMeAvatarWidget(
                expression: MiniMeExpression.excited,
                state: widget.avatar.state,
                size: 85,
                baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                skinColorOverride: widget.avatar.photoSkinColor,
                hairColorOverride: widget.avatar.photoHairColor,
                progress: 70,
              ),
            ),
            Text(isCn ? '设定你的目标' : 'Set Your Goal', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
            const SizedBox(height: 10),
            Text(
              isCn ? '告诉我你想改善什么，我会为你定制专属调整方案' : 'Tell me what you want to improve, and I will create a personalized plan for you',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.grey[100],
                border: Border.all(color: Colors.grey[200] ?? Colors.grey),
              ),
              child: TextField(
                onChanged: (value) => _customGoal = value,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: isCn ? '例如：改善睡眠质量、减肥、缓解压力...' : 'e.g., Improve sleep quality, lose weight, reduce stress...',
                  hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFFF3EDFF),
              ),
              child: Column(
                children: [
                  Text(isCn ? '常见目标推荐：' : 'Common goals:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFA29BFE))),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      _buildGoalChip('改善睡眠', isCn),
                      _buildGoalChip('减轻体重', isCn),
                      _buildGoalChip('缓解压力', isCn),
                      _buildGoalChip('改善皮肤', isCn),
                      _buildGoalChip('增加精力', isCn),
                      _buildGoalChip('养生调理', isCn),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            GestureDetector(
              onTap: () => _submitGoal(_customGoal),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
                ),
                child: Text(isCn ? '生成专属方案' : 'Generate Plan', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => _submitGoal(''),
              child: Text(isCn ? '跳过，查看综合建议' : 'Skip, show general advice', style: TextStyle(color: Colors.grey[500])),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalChip(String label, bool isCn) {
    return GestureDetector(
      onTap: () {
        setState(() => _customGoal = label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: _customGoal == label ? const Color(0xFFA29BFE) : Colors.white,
          border: Border.all(color: const Color(0xFFA29BFE)),
        ),
        child: Text(
          isCn ? label : _translateGoal(label),
          style: TextStyle(
            fontSize: 12,
            color: _customGoal == label ? Colors.white : const Color(0xFFA29BFE),
          ),
        ),
      ),
    );
  }

  String _translateGoal(String cn) {
    switch (cn) {
      case '改善睡眠': return 'Better sleep';
      case '减轻体重': return 'Lose weight';
      case '缓解压力': return 'Reduce stress';
      case '改善皮肤': return 'Better skin';
      case '增加精力': return 'More energy';
      case '养生调理': return 'Health care';
      default: return cn;
    }
  }

  Widget _buildGamePlanning() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 100,
            height: 100,
            margin: const EdgeInsets.only(bottom: 20),
            child: MiniMeAvatarWidget(
              expression: MiniMeExpression.happy,
              state: widget.avatar.state,
              size: 85,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              progress: 60,
            ),
          ),
          Text(loc.gamePlanTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
          const SizedBox(height: 10),
          Text(loc.gamePlanMsg, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
          const SizedBox(height: 10),
          // 显示用户目标
          if (_customGoal.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFFA29BFE).withValues(alpha: 15),
              ),
              child: Row(
                children: [
                  const Icon(Icons.flag, color: Color(0xFFA29BFE), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    isCn ? '你的目标：$_customGoal' : 'Your goal: $_customGoal',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFA29BFE)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
          ],
          // 显示已选择数量
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: _todayPlan.isNotEmpty ? const Color(0xFF00B894).withValues(alpha: 20) : Colors.grey[100],
            ),
            child: Text(
              isCn ? '已选择 ${_todayPlan.length} 项（最多3项）' : 'Selected ${_todayPlan.length} items (max 3)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: _todayPlan.isNotEmpty ? const Color(0xFF00B894) : Colors.grey[500],
              ),
            ),
          ),
          const SizedBox(height: 15),
          Text(loc.gameSelectPlan, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
          const SizedBox(height: 20),
          Column(
            children: () {
              final guides = List<LifestyleGuideline>.from(kLifestyleGuidelines);
              guides.sort((a, b) {
                final aInGoal = _goalRecommendations.any((g) => g.id == a.id);
                final bInGoal = _goalRecommendations.any((g) => g.id == b.id);
                if (aInGoal && !bInGoal) return -1;
                if (!aInGoal && bInGoal) return 1;
                return 0;
              });
              return guides.map((guide) {
                final selected = _todayPlanCompleted[guide.id] ?? false;
                final userLevel = _userSelfAssessment[guide.id] ?? 2;
                final isGoalRecommended = _goalRecommendations.any((g) => g.id == guide.id);
                final isRecommended = isGoalRecommended || userLevel <= 2;
                return GestureDetector(
                  onTap: () {
                    if (!selected && _todayPlan.length >= 3) {
                      return;
                    }
                    _selectPlanItem(guide);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: selected ? guide.color.withValues(alpha: 20) : Colors.grey[50],
                      border: Border.all(
                        color: selected ? guide.color : (isRecommended ? guide.color.withValues(alpha: 50) : Colors.transparent),
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: guide.color.withValues(alpha: 15)),
                          child: Icon(guide.icon, size: 18, color: guide.color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(guide.titleCn, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
                                  if (isGoalRecommended) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        color: const Color(0xFFA29BFE).withValues(alpha: 20),
                                      ),
                                      child: Text(
                                        isCn ? '优先' : 'Priority',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFFA29BFE)),
                                      ),
                                    ),
                                  ],
                                  if (!isGoalRecommended && isRecommended) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        color: const Color(0xFFFF9A8B).withValues(alpha: 20),
                                      ),
                                      child: Text(
                                        isCn ? '推荐' : 'Recommended',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFFFF9A8B)),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isCn ? '当前阶段: ${guide.levelsCn[userLevel - 1]}' : 'Current: ${guide.levelsEn[userLevel - 1]}',
                                style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected ? Icons.check_circle : (_todayPlan.length >= 3 ? Icons.do_not_disturb_on_outlined : Icons.circle_outlined),
                          size: 24,
                          color: selected ? guide.color : (_todayPlan.length >= 3 ? Colors.grey[300] : Colors.grey[400]),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList();
            }(),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: _todayPlan.isEmpty ? null : _startDailyChallenge,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: _todayPlan.isEmpty 
                    ? LinearGradient(colors: [Colors.grey[300]!, Colors.grey[400]!])
                    : const LinearGradient(colors: [Color(0xFF00B894), Color(0xFF55EFC4)]),
              ),
              child: Text(
                _todayPlan.isEmpty 
                    ? (isCn ? '请选择挑战项目' : 'Select items first')
                    : loc.gameStartToday,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildGameDailyPlan() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final completedCount = _todayPlanCompleted.values.where((v) => v).length;
    final practiceMethodLabels = {
      'guide': isCn ? '图文指南' : 'Guide',
      'audio': isCn ? '语音带练' : 'Audio',
      'video': isCn ? '视频展示' : 'Video',
      'coach': isCn ? '顾问带教' : 'Coach',
    };

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            margin: const EdgeInsets.only(bottom: 20),
            child: MiniMeAvatarWidget(
              expression: completedCount >= _todayPlan.length ? MiniMeExpression.happy : MiniMeExpression.neutral,
              state: widget.avatar.state,
              size: 85,
              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
              skinColorOverride: widget.avatar.photoSkinColor,
              hairColorOverride: widget.avatar.photoHairColor,
              showEffects: completedCount >= _todayPlan.length,
              progress: _todayPlan.isEmpty ? 0 : (completedCount * 100 ~/ _todayPlan.length),
            ),
          ),
          Text(loc.gameDailyTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < _todayPlan.length; i++) ...[
                Container(
                  width: 20,
                  height: 20,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _todayPlanCompleted[_todayPlan[i].id] ?? false
                        ? const Color(0xFF00B894)
                        : Colors.grey[300],
                  ),
                  child: _todayPlanCompleted[_todayPlan[i].id] ?? false
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : null,
                ),
              ],
              const SizedBox(width: 10),
              Text(
                '$completedCount/${_todayPlan.length}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF00B894)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Column(
            children: _todayPlan.map((guide) {
              final completed = _todayPlanCompleted[guide.id] ?? false;
              final isMeridian = guide.id == 3;
              final meridianItem = isMeridian ? _selectedMeridianItem : null;
              final practiceMethod = isMeridian ? _selectedPracticeMethod : null;
              
              return GestureDetector(
                onTap: completed ? null : () => _completeDailyItem(guide),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: completed ? const Color(0xFFF0FFF4) : Colors.grey[50],
                    border: Border.all(
                      color: completed ? const Color(0xFF00B894) : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: completed ? const Color(0xFF00B894).withValues(alpha: 20) : guide.color.withValues(alpha: 15),
                            ),
                            child: Icon(
                              completed ? Icons.check : (meridianItem != null ? meridianItem.icon : guide.icon),
                              size: 20,
                              color: completed ? const Color(0xFF00B894) : guide.color,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      meridianItem != null ? (isCn ? meridianItem.nameCn : meridianItem.nameEn) : guide.titleCn,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: completed ? const Color(0xFF00B894) : const Color(0xFF2D3436),
                                      ),
                                    ),
                                    if (completed) const SizedBox(width: 8),
                                    if (completed)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(6),
                                          color: const Color(0xFF00B894).withValues(alpha: 20),
                                        ),
                                        child: const Text('已完成', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF00B894))),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                if (practiceMethod != null)
                                  Text(
                                    isCn ? '练习方式：${practiceMethodLabels[practiceMethod]}' : 'Practice: ${practiceMethodLabels[practiceMethod]}',
                                    style: TextStyle(fontSize: 11, color: const Color(0xFF00B894), fontWeight: FontWeight.bold),
                                  ),
                                const SizedBox(height: 5),
                                Text(
                                  isCn ? guide.nextStepCn[(_userSelfAssessment[guide.id] ?? 1) - 1] : guide.nextStepEn[(_userSelfAssessment[guide.id] ?? 1) - 1],
                                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            completed ? Icons.check_circle : Icons.circle_outlined,
                            size: 24,
                            color: completed ? const Color(0xFF00B894) : Colors.grey[300],
                          ),
                        ],
                      ),
                      if (meridianItem != null && !completed) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: const Color(0xFFF8FAFB),
                          ),
                          child: Row(
                            children: [
                              Icon(meridianItem.icon, size: 18, color: const Color(0xFF00B894)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isCn ? meridianItem.descCn : meridianItem.descEn,
                                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildGameCompleted() {
    final loc = AppLocalizations(widget.language);
    final isCn = widget.language == Language.chinese;
    final improvements = _getImprovements(isCn);

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(loc.gameAllDone, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF2D3436))),
            const SizedBox(height: 15),
            Text(loc.gameRewardMsg, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.grey[600])),
            const SizedBox(height: 25),
            
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xFFF3EDFF), Color(0xFFE8DAEF)]),
              ),
              child: Column(
                children: [
                  Text(isCn ? '🌟 状态变化对比' : '🌟 Status Comparison', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF6C5CE7))),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              color: Colors.white,
                              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 5)],
                            ),
                            child: MiniMeAvatarWidget(
                              expression: _beforeExpression,
                              state: _currentState,
                              size: 80,
                              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                              skinColorOverride: widget.avatar.photoSkinColor,
                              hairColorOverride: widget.avatar.photoHairColor,
                              darkCircleLevel: _darkCircleLevel,
                              complexionLevel: _complexionLevel,
                              progress: _beforeProgress,
                            ),
                          ),
                          Text(isCn ? '改进前' : 'Before', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey[500])),
                          const SizedBox(height: 5),
                          Text(_getExpressionLabel(_beforeExpression, isCn), style: TextStyle(fontSize: 11, color: Colors.grey[400])),
                        ],
                      ),
                      Column(
                        children: [
                          const Icon(Icons.arrow_right_alt, color: Color(0xFFA29BFE), size: 36),
                          const SizedBox(height: 5),
                          Text(isCn ? '→' : '→', style: TextStyle(fontSize: 20, color: Color(0xFFA29BFE))),
                        ],
                      ),
                      Column(
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              color: Colors.white,
                              gradient: const LinearGradient(colors: [Color(0xFF00B894), Color(0xFF55EFC4)]),
                              boxShadow: [BoxShadow(color: const Color(0xFF00B894).withValues(alpha: 50), blurRadius: 10)],
                            ),
                            child: MiniMeAvatarWidget(
                              expression: MiniMeExpression.happy,
                              state: MiniMeState.healthy,
                              size: 80,
                              baseColor: widget.avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                              skinColorOverride: widget.avatar.photoSkinColor,
                              hairColorOverride: widget.avatar.photoHairColor,
                              darkCircleLevel: 0,
                              complexionLevel: 9,
                              showEffects: true,
                              progress: 100,
                            ),
                          ),
                          Text(isCn ? '改进后' : 'After', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF00B894))),
                          const SizedBox(height: 5),
                          Text(isCn ? '活力满满' : 'Full of energy', style: TextStyle(fontSize: 11, color: Color(0xFF00B894))),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            if (improvements.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xFFFFF8F0),
                  border: Border.all(color: const Color(0xFFFDCB6E).withValues(alpha: 50)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.celebration, color: Color(0xFFE17055), size: 22),
                        const SizedBox(width: 8),
                        Text(
                          isCn ? '今日改善' : 'Today\'s Improvements',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFE17055)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...improvements.asMap().entries.map((entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [Color(0xFF00B894), Color(0xFF55EFC4)]),
                            ),
                            child: Center(
                              child: Text(
                                '${entry.key + 1}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(fontSize: 13, color: Colors.grey[700], height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0xFFF0FFF4)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.emoji_events, color: Color(0xFF00B894), size: 24),
                  const SizedBox(width: 10),
                  Text(
                    isCn ? '累计完成 $_totalCompletions 次' : 'Total completed: $_totalCompletions',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF00B894)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            GestureDetector(
              onTap: _restartGame,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: const LinearGradient(colors: [Color(0xFFA29BFE), Color(0xFF6C5CE7)]),
                ),
                child: Text(loc.gameAgain, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() => _gamePhase = ''),
              child: Text(isCn ? '返回主界面' : 'Back to home', style: TextStyle(color: Colors.grey[500])),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _getImprovements(bool isCn) {
    final improvements = <String>[];
    for (final guide in _todayPlan) {
      if (_todayPlanCompleted[guide.id] == true) {
        if (isCn) {
          improvements.add('完成了「${guide.titleCn}」，身体正在变得更健康！');
        } else {
          improvements.add('Completed "${guide.titleEn}", your body is getting healthier!');
        }
      }
    }
    if (_darkCircleLevel > 0) {
      improvements.add(isCn ? '黑眼圈变淡了，气色越来越好~' : 'Dark circles fading, complexion improving~');
    }
    if (_complexionLevel < 8) {
      improvements.add(isCn ? '皮肤更有光泽了，整个人都精神了！' : 'Skin more radiant, you look refreshed!');
    }
    return improvements;
  }

  String _getExpressionLabel(MiniMeExpression expression, bool isCn) {
    switch (expression) {
      case MiniMeExpression.happy: return isCn ? '开心' : 'Happy';
      case MiniMeExpression.neutral: return isCn ? '平静' : 'Neutral';
      case MiniMeExpression.sad: return isCn ? '难过' : 'Sad';
      case MiniMeExpression.excited: return isCn ? '兴奋' : 'Excited';
      default: return isCn ? '普通' : 'Normal';
    }
  }
}

class ProfileScreen extends StatelessWidget {
  final Language language;
  final HealthData healthData;
  final MiniMeAvatar avatar;

  const ProfileScreen({
    super.key,
    required this.language,
    required this.healthData,
    required this.avatar,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(language);
    final isCn = language == Language.chinese;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0),
      appBar: AppBar(
        title: Text(loc.profile),
        backgroundColor: const Color(0xFFFFF8F0),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)]),
              ),
              child: Row(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: MiniMeAvatarWidget(
                      expression: avatar.expression,
                      state: avatar.state,
                      size: 80,
                      baseColor: avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                      skinColorOverride: avatar.photoSkinColor,
                      hairColorOverride: avatar.photoHairColor,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Mini Me', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 5),
                        Text(
                          isCn ? '你的数字孪生伙伴' : 'Your digital twin buddy',
                          style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 80)),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _buildProfileStat('23', loc.days, Colors.white),
                            const SizedBox(width: 20),
                            _buildProfileStat('75', loc.healthScore, Colors.white),
                            const SizedBox(width: 20),
                            _buildProfileStat('8', '🏅', Colors.white),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isCn ? '今日评分' : "Today's Scores", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  _buildScoreCard(Icons.restaurant, loc.dietScore, _calculateDietScore(), const Color(0xFFFD79A8)),
                  const SizedBox(height: 12),
                  _buildScoreCard(Icons.fitness_center, loc.exerciseScore, _calculateExerciseScore(), const Color(0xFF00B894)),
                  const SizedBox(height: 12),
                  _buildScoreCard(Icons.military_tech, loc.stressScore, _calculateStressScore(), const Color(0xFF636E72)),
                  const SizedBox(height: 12),
                  _buildScoreCard(Icons.sentiment_satisfied, loc.moodScore, _calculateMoodScore(), const Color(0xFFFDCB6E)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.healthStatus, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  SizedBox(
                    height: 100,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: 5,
                      itemBuilder: (context, index) {
                        final states = [
                          {'state': MiniMeState.healthy, 'labelCn': '健康', 'labelEn': 'Healthy'},
                          {'state': MiniMeState.normal, 'labelCn': '正常', 'labelEn': 'Normal'},
                          {'state': MiniMeState.tired, 'labelCn': '疲惫', 'labelEn': 'Tired'},
                          {'state': MiniMeState.unhealthy, 'labelCn': '欠佳', 'labelEn': 'Poor'},
                          {'state': MiniMeState.stressed, 'labelCn': '压力', 'labelEn': 'Stressed'},
                        ];
                        final s = states[index];
                        final isActive = avatar.state == s['state'];
                        return Container(
                          margin: const EdgeInsets.only(right: 12),
                          width: 80,
                          child: Column(
                            children: [
                              Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  color: isActive ? const Color(0xFFFFF0EB) : Colors.grey[100],
                                  border: Border.all(color: isActive ? const Color(0xFFFF9A8B) : Colors.transparent, width: 2),
                                ),
                                child: MiniMeAvatarWidget(
                                  expression: index == 0 ? MiniMeExpression.happy : (index == 1 ? MiniMeExpression.neutral : (index == 2 ? MiniMeExpression.tired : (index == 3 ? MiniMeExpression.tired : MiniMeExpression.sad))),
                                  state: s['state'] as MiniMeState,
                                  size: 55,
                                  darkCircleLevel: index >= 2 ? 2 : 0,
                                  complexionLevel: 5 - index,
                                  baseColor: avatar.photoClothColor ?? const Color(0xFFFFB7B2),
                                  skinColorOverride: avatar.photoSkinColor,
                                  hairColorOverride: avatar.photoHairColor,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                isCn ? s['labelCn'] as String : s['labelEn'] as String,
                                style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.bold : FontWeight.normal, color: isActive ? const Color(0xFFFF9A8B) : Colors.grey[600]),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileStat(String value, String label, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 80))),
      ],
    );
  }

  Widget _buildDataRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: color.withValues(alpha: 12)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: Color(0xFF636E72)))),
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildScoreCard(IconData icon, String label, int score, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: color.withValues(alpha: 12)),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14, color: Color(0xFF636E72))),
                const SizedBox(height: 6),
                Container(
                  height: 6,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: Colors.grey[200]),
                  child: FractionallySizedBox(
                    widthFactor: score / 100,
                    child: Container(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: color),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text('$score', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  int _calculateDietScore() {
    int score = 70;
    if (healthData.calories >= 1500 && healthData.calories <= 2500) score += 15;
    else if (healthData.calories >= 1200 && healthData.calories <= 3000) score += 10;
    if (healthData.vegetableServings >= 3) score += 10;
    else if (healthData.vegetableServings >= 2) score += 5;
    if (healthData.fruitServings >= 2) score += 5;
    return score.clamp(0, 100);
  }

  int _calculateExerciseScore() {
    if (healthData.exerciseMinutes >= 60) return 100;
    if (healthData.exerciseMinutes >= 45) return 85;
    if (healthData.exerciseMinutes >= 30) return 70;
    if (healthData.exerciseMinutes >= 15) return 50;
    if (healthData.exerciseMinutes > 0) return 30;
    return 10;
  }

  int _calculateStressScore() {
    if (healthData.stressLevel <= 3) return 90;
    if (healthData.stressLevel <= 5) return 75;
    if (healthData.stressLevel <= 7) return 55;
    if (healthData.stressLevel <= 8) return 35;
    return 20;
  }

  int _calculateMoodScore() {
    if (healthData.moodLevel == 5) return 100;
    if (healthData.moodLevel == 4) return 85;
    if (healthData.moodLevel == 3) return 70;
    if (healthData.moodLevel == 2) return 50;
    return 30;
  }
}

class MiniMeAvatarWidget extends StatelessWidget {
  final Uint8List? generatedImageBytes;
  final double size;
  final MiniMeAvatar? avatar;
  final MiniMeExpression? expression;
  final MiniMeState? state;
  final int? darkCircleLevel;
  final int? complexionLevel;
  final Color? baseColor;
  final Color? skinColorOverride;
  final Color? hairColorOverride;
  final PhotoFeatures? photoFeatures;
  final int? progress;
  final bool? showEffects;

  const MiniMeAvatarWidget({
    super.key,
    this.generatedImageBytes,
    this.size = 80,
    this.avatar,
    this.expression,
    this.state,
    this.darkCircleLevel,
    this.complexionLevel,
    this.baseColor,
    this.skinColorOverride,
    this.hairColorOverride,
    this.photoFeatures,
    this.progress,
    this.showEffects,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey[200]!, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: generatedImageBytes != null
            ? Image.memory(
                generatedImageBytes!,
                fit: BoxFit.cover,
              )
            : Container(
                color: Colors.grey[100],
                child: const Icon(
                  Icons.person,
                  size: 32,
                  color: Colors.grey,
                ),
              ),
      ),
    );
  }
}