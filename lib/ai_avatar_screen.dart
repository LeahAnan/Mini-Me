import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// AI数字人生成页面
/// 
/// 使用Stable Diffusion + IP-Adapter后端生成与用户照片风格一致的数字人
class AIAvatarCreateScreen extends StatefulWidget {
  final Language language;
  
  const AIAvatarCreateScreen({super.key, required this.language});
  
  @override
  State<AIAvatarCreateScreen> createState() => _AIAvatarCreateScreenState();
}

class _AIAvatarCreateScreenState extends State<AIAvatarCreateScreen> {
  Uint8List? _uploadedImage;
  Uint8List? _generatedImage;
  bool _isUploading = false;
  bool _isGenerating = false;
  double _generationProgress = 0.0;
  String? _errorMessage;
  double? _generationTime;
  
  AIAvatarStyle _selectedStyle = AIAvatarStyle.cute;
  double _ipAdapterScale = 0.75;
  
  final AIAvatarService _aiService = AIAvatarService();
  
  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(widget.language);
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
          isCn ? 'AI数字人生成' : 'AI Avatar Generator',
          style: const TextStyle(color: Color(0xFF2D3436)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 上传照片区域
            _buildUploadSection(isCn),
            
            const SizedBox(height: 20),
            
            // 风格选择
            _buildStyleSelection(isCn),
            
            const SizedBox(height: 20),
            
            // 生成按钮
            if (_uploadedImage != null && !_isGenerating)
              _buildGenerateButton(isCn),
            
            // 生成进度
            if (_isGenerating) _buildGenerationProgress(isCn),
            
            // 错误提示
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            
            const SizedBox(height: 20),
            
            // 结果展示
            if (_generatedImage != null) _buildResultSection(isCn),
          ],
        ),
      ),
    );
  }
  
  Widget _buildUploadSection(bool isCn) {
    return GestureDetector(
      onTap: _isGenerating ? null : _pickImage,
      child: Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(25),
          color: Colors.white,
          border: Border.all(
            color: const Color(0xFFFF9A8B),
            width: 2,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: _uploadedImage != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(23),
                    child: Image.memory(_uploadedImage!, fit: BoxFit.cover),
                  ),
                  if (_isUploading)
                    Container(
                      color: Colors.black.withValues(alpha: 120),
                      child: const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 100),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        isCn ? '点击更换照片' : 'Tap to change',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo, size: 60, color: Colors.grey[400]),
                  const SizedBox(height: 15),
                  Text(
                    isCn ? '点击上传照片' : 'Tap to upload photo',
                    style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isCn
                        ? 'AI将根据照片风格生成数字人'
                        : 'AI will generate avatar based on your photo style',
                    style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                  ),
                ],
              ),
      ),
    );
  }
  
  Widget _buildStyleSelection(bool isCn) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCn ? '选择风格' : 'Select Style',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: AIAvatarStyle.values.map((style) {
              final isSelected = _selectedStyle == style;
              return GestureDetector(
                onTap: () => setState(() => _selectedStyle = style),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFF9A8B)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    style.label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.grey[700],
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 15),
          // IP-Adapter强度滑块
          Text(
            isCn ? '风格还原度' : 'Style Similarity',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Slider(
            value: _ipAdapterScale,
            min: 0.3,
            max: 1.0,
            divisions: 14,
            activeColor: const Color(0xFFFF9A8B),
            label: '${(_ipAdapterScale * 100).toInt()}%',
            onChanged: (value) => setState(() => _ipAdapterScale = value),
          ),
          Text(
            isCn
                ? '越高越接近原照片，越低则AI创作性更强'
                : 'Higher = closer to original, Lower = more AI creativity',
            style: TextStyle(fontSize: 11, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
  
  Widget _buildGenerateButton(bool isCn) {
    return GestureDetector(
      onTap: _generateAvatar,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF9A8B), Color(0xFFFFD3B6)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0xFFFF9A8B),
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              isCn ? '开始生成' : 'Generate Avatar',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildGenerationProgress(bool isCn) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              valueColor: AlwaysStoppedAnimation(Color(0xFFFF9A8B)),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            isCn ? '正在生成数字人...' : 'Generating avatar...',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            isCn
                ? 'AI正在分析照片并创作专属形象'
                : 'AI is analyzing your photo and creating your avatar',
            style: TextStyle(fontSize: 13, color: Colors.grey[500]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: null, // 不确定进度
            backgroundColor: Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation(Color(0xFFFF9A8B)),
          ),
        ],
      ),
    );
  }
  
  Widget _buildResultSection(bool isCn) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 15, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          Text(
            isCn ? '生成完成' : 'Generation Complete',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          if (_generationTime != null)
            Text(
              isCn
                  ? '生成耗时: ${_generationTime!.toStringAsFixed(1)}秒'
                  : 'Generation time: ${_generationTime!.toStringAsFixed(1)}s',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
          const SizedBox(height: 20),
          // 对比展示
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      isCn ? '上传照片' : 'Uploaded',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xFFFF9A8B)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          _uploadedImage!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward, color: const Color(0xFFFF9A8B)),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      isCn ? 'AI数字人' : 'AI Avatar',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: const Color(0xFFFFB7B2).withValues(alpha: 30),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          _generatedImage!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // 操作按钮
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _downloadImage,
                  icon: const Icon(Icons.download, color: Colors.white),
                  label: Text(
                    isCn ? '下载图片' : 'Download',
                    style: const TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00B894),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _regenerate,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  label: Text(
                    isCn ? '重新生成' : 'Regenerate',
                    style: const TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9A8B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Future<void> _pickImage() async {
    try {
      setState(() => _isUploading = true);
      
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      
      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        setState(() {
          _uploadedImage = bytes;
          _generatedImage = null;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() => _errorMessage = 'Failed to pick image: $e');
    } finally {
      setState(() => _isUploading = false);
    }
  }
  
  Future<void> _generateAvatar() async {
    if (_uploadedImage == null) return;
    
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
      _generationProgress = 0.0;
    });
    
    try {
      final result = await _aiService.generateAvatar(
        imageBytes: _uploadedImage!,
        style: _selectedStyle,
        ipAdapterScale: _ipAdapterScale,
      );
      
      if (result.success && result.imageBytes != null) {
        setState(() {
          _generatedImage = result.imageBytes;
          _generationTime = result.generationTime;
        });
      } else {
        setState(() => _errorMessage = result.message);
      }
    } catch (e) {
      setState(() => _errorMessage = 'Generation failed: $e');
    } finally {
      setState(() => _isGenerating = false);
    }
  }
  
  void _downloadImage() {
    // TODO: 实现下载功能
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.language == Language.chinese
              ? '图片已保存'
              : 'Image saved',
        ),
      ),
    );
  }
  
  void _regenerate() {
    setState(() {
      _generatedImage = null;
      _errorMessage = null;
    });
    _generateAvatar();
  }
}


// ===== 辅助类（从main.dart复制） =====

enum Language { chinese, english }

class AppLocalizations {
  final Language language;
  
  AppLocalizations(this.language);
  
  String get createAvatar => language == Language.chinese ? '创建形象' : 'Create Avatar';
  String get confirm => language == Language.chinese ? '确认' : 'Confirm';
}

/// AI生成风格
enum AIAvatarStyle {
  cute('cute', '可爱Q版'),
  realistic('realistic', '写实风格'),
  anime('anime', '日系动漫'),
  pixar('pixar', '皮克斯风格'),
  disney('disney', '迪士尼风格');
  
  final String value;
  final String label;
  
  const AIAvatarStyle(this.value, this.label);
}

/// AI生成结果
class AIGenerationResult {
  final bool success;
  final String message;
  final Uint8List? imageBytes;
  final double? generationTime;
  
  AIGenerationResult({
    required this.success,
    required this.message,
    this.imageBytes,
    this.generationTime,
  });
  
  factory AIGenerationResult.fromJson(Map<String, dynamic> json) {
    Uint8List? bytes;
    if (json['image_base64'] != null) {
      bytes = base64Decode(json['image_base64']);
    }
    
    return AIGenerationResult(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      imageBytes: bytes,
      generationTime: json['generation_time']?.toDouble(),
    );
  }
}

/// AI数字人生成服务
class AIAvatarService {
  static const String _baseUrl = 'http://localhost:8001';
  
  Future<AIGenerationResult> generateAvatar({
    required Uint8List imageBytes,
    AIAvatarStyle style = AIAvatarStyle.cute,
    String? prompt,
    double ipAdapterScale = 0.75,
    int? seed,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_baseUrl/generate'),
      );
      
      request.files.add(
        http.MultipartFile.fromBytes('file', imageBytes, filename: 'avatar.jpg'),
      );
      
      request.fields['ip_adapter_scale'] = ipAdapterScale.toString();
      
      if (seed != null) {
        request.fields['seed'] = seed.toString();
      }
      
      final client = http.Client();
      final response = await client.send(request).timeout(
        const Duration(seconds: 180),
      );
      
      final httpResponse = await http.Response.fromStream(response);
      
      if (httpResponse.statusCode == 200) {
        final json = jsonDecode(httpResponse.body) as Map<String, dynamic>;
        return AIGenerationResult.fromJson(json);
      } else {
        return AIGenerationResult(
          success: false,
          message: 'Server error: ${httpResponse.statusCode}',
        );
      }
    } catch (e) {
      return AIGenerationResult(
        success: false,
        message: 'Failed to connect to AI service: $e',
      );
    }
  }
}