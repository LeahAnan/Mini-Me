import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// ============================================
/// 即梦AI (Jimeng AI) 服务配置 - 火山引擎API
/// ============================================
class JimengConfig {
  /// API服务地址（使用空字符串表示同源请求，由代理服务器同时提供Web和API服务）
  static String baseUrl = '';

  /// 火山引擎 Access Key ID - 从环境变量获取，开发时可在此填写
  static String volcAccessKey = '';

  /// 火山引擎 Secret Access Key - 从环境变量获取，开发时可在此填写
  static String volcSecretKey = '';

  /// 是否使用模拟模式（无API时返回null）
  static bool useMockMode = false;

  /// 检查配置是否有效
  static bool get isConfigured =>
      volcAccessKey.isNotEmpty &&
      volcSecretKey.isNotEmpty;
}

/// AI生成风格
enum AIAvatarStyle {
  chibi('chibi', 'Q版卡通', 'Q-version chibi cartoon, big head, cute, round face'),
  anime('anime', '日系动漫', 'Japanese anime style, detailed, vibrant colors'),
  realistic('realistic', '写实3D', 'realistic 3D render, detailed texture, soft lighting'),
  pixar('pixar', '皮克斯风', 'Pixar 3D cartoon style, expressive, smooth rendering'),
  disney('disney', '迪士尼风', 'Disney animation style, charming, elegant');

  final String id;
  final String labelCn;
  final String promptDesc;

  const AIAvatarStyle(this.id, this.labelCn, this.promptDesc);
}

/// ============================================
/// 即梦AI 数字人生成服务
/// ============================================
class AIAvatarService {
  static final AIAvatarService _instance = AIAvatarService._internal();
  factory AIAvatarService() => _instance;
  AIAvatarService._internal();

  final http.Client _client = http.Client();

  /// 生成数字人头像（图生图模式）
  Future<Uint8List?> generateAvatar({
    required String prompt,
    required String gender,
    required String style,
    Uint8List? referenceImage,
  }) async {
    // 如果未配置，返回null
    if (JimengConfig.useMockMode || !JimengConfig.isConfigured) {
      debugPrint('JimengAI: Mock mode or not configured');
      return null;
    }

    try {
      // 构建即梦AI prompt
      final jimengPrompt = _buildJimengPrompt(
        basePrompt: prompt,
        style: style,
        gender: gender,
      );

      // 图生图模式（上传照片作为参考）
      if (referenceImage != null) {
        return await _callImage2Image(
          prompt: jimengPrompt,
          gender: gender,
          imageBytes: referenceImage,
        );
      } else {
        // 文生图模式（无参考图）
        return await _callText2Image(
          prompt: jimengPrompt,
          gender: gender,
        );
      }
    } catch (e) {
      debugPrint('JimengAI generation error: $e');
      return null;
    }
  }

  /// 构建即梦AI专用prompt
  String _buildJimengPrompt({
    required String basePrompt,
    required String style,
    required String gender,
  }) {
    final styleDesc = _getStyleDescription(style);
    final genderDesc = gender == 'female' ? '女孩' : '男孩';
    final genderFeatures = gender == 'female' 
        ? '长发或女性发型，柔美线条，女性五官特征，精致妆容' 
        : '短发或男性发型，棱角分明的男性脸型，男性五官特征，阳刚气质';
    final clothingHint = gender == 'female' 
        ? '女性服装风格' 
        : '男性服装风格（西装、T恤等）';

    return '''
$genderDesc数字人形象，$styleDesc，
$genderFeatures，
$clothingHint，
保留人物主要面部特征（脸型、五官比例、发型、表情），
高质量，细节丰富，正面半身像，
白色干净背景，无水印，无文字，
$basePrompt
'''.trim();
  }

  String _getStyleDescription(String style) {
    switch (style) {
      case 'chibi':
        return 'Q版卡通风格，大头小身体，圆润可爱，大眼睛，简化五官';
      case 'anime':
        return '日系动漫风格，精致五官，明亮色彩，线条清晰';
      case 'realistic':
        return '写实3D风格，真实质感，细腻光影，专业渲染';
      case 'pixar':
        return '皮克斯3D动画风格，富有表现力，圆润造型，高品质';
      default:
        return 'Q版卡通风格';
    }
  }

  /// 调用即梦图文生图API
  Future<Uint8List?> _callText2Image({
    required String prompt,
    required String gender,
  }) async {
    final url = Uri.parse('${JimengConfig.baseUrl}/text2image/generation');

    final headers = {
      'Content-Type': 'application/json',
      'X-Volc-Access-Key': JimengConfig.volcAccessKey,
      'X-Volc-Secret-Key': JimengConfig.volcSecretKey,
    };

    final negativePrompt = gender == 'female'
        ? '男性特征，短发，胡须，男性服装，西装，阳刚气质，粗犷线条'
        : '女性特征，长发，妆容，口红，耳环，裙子，柔美线条，过度美化';

    final body = {
      'prompt': prompt,
      'negative_prompt': negativePrompt,
      'width': 1024,
      'height': 1024,
      'seed': -1,
      'use_pre_llm': true,
    };

    debugPrint('JimengAI Text2Image: $prompt');
    debugPrint('JimengAI URL: $url');
    debugPrint('JimengAI Headers: $headers');

    try {
      final response = await _client.post(
        url,
        headers: headers,
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 180));

      return await _parseResponse(response);
    } catch (e) {
      debugPrint('JimengAPI request error: $e');
      return null;
    }
  }

  /// 调用即梦图图生图API（保留人物特征更好）
  Future<Uint8List?> _callImage2Image({
    required String prompt,
    required String gender,
    required Uint8List imageBytes,
  }) async {
    final url = Uri.parse('${JimengConfig.baseUrl}/image2image/generation');

    final headers = {
      'Content-Type': 'application/json',
      'X-Volc-Access-Key': JimengConfig.volcAccessKey,
      'X-Volc-Secret-Key': JimengConfig.volcSecretKey,
    };

    final negativePrompt = gender == 'female'
        ? '男性特征，短发，胡须，男性服装，西装，阳刚气质，粗犷线条'
        : '女性特征，长发，妆容，口红，耳环，裙子，柔美线条，过度美化';

    // 将图片转换为base64
    final imageBase64 = base64Encode(imageBytes);

    final body = {
      'prompt': prompt,
      'negative_prompt': negativePrompt,
      'image_base64': imageBase64,
      'width': 1024,
      'height': 1024,
      'seed': -1,
      'use_pre_llm': true,
      // 参考图影响强度（0-1）
      'image_strength': 0.7,
    };

    debugPrint('JimengAI Image2Image: $prompt');
    debugPrint('JimengAI Image2Image URL: $url');

    try {
      final response = await _client.post(
        url,
        headers: headers,
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 180));

      debugPrint('JimengAI Image2Image response status: ${response.statusCode}');
      return await _parseResponse(response);
    } catch (e) {
      debugPrint('JimengAPI Image2Image request error: $e');
      return null;
    }
  }

  Future<Uint8List?> _parseResponse(http.Response response) async {
    if (response.statusCode == 200) {
      try {
        final data = jsonDecode(response.body);
        
        if (data['success'] == true || data['code'] == 10000) {
          if (data['data'] != null) {
            final resultData = data['data'];
            if (resultData['image_base64'] != null) {
              return base64Decode(resultData['image_base64']);
            }
            if (resultData['image_url'] != null) {
              return await _downloadImage(resultData['image_url']);
            }
          }
          if (data['image_base64'] != null) {
            return base64Decode(data['image_base64']);
          }
        } else {
          debugPrint('JimengAPI error: ${data['message'] ?? response.body}');
        }
      } catch (e) {
        debugPrint('JimengAPI parse error: $e');
      }
    } else {
      debugPrint('JimengAPI HTTP error: ${response.statusCode}');
    }
    return null;
  }

  /// 下载图片
  Future<Uint8List?> _downloadImage(String url) async {
    try {
      final response = await _client.get(Uri.parse(url))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (e) {
      debugPrint('Download image error: $e');
    }
    return null;
  }

  void dispose() {
    _client.close();
  }
}
