import 'package:flutter/material.dart';

import '../../../equalizer/presentation/widgets/eq_markdown_with_preview.dart';
import '../../../../ai/ai_provider.dart';

class AiAssistantTab extends StatefulWidget {
  const AiAssistantTab({super.key, this.provider});

  final AiProvider? provider;

  @override
  State<AiAssistantTab> createState() => _AiAssistantTabState();
}

class _AiAssistantTabState extends State<AiAssistantTab> {
  final _controller = TextEditingController();
  late final AiProvider? _provider;
  late final bool _ownsProvider;
  bool _loading = false;

  String response = '''# EQ quick guide

พิมพ์สิ่งที่อยากปรับ เช่น เบสแน่น เสียงร้องชัด หรือเสียงแหลมบาดหู

> โหมดออฟไลน์: หากยังไม่ได้ตั้งค่า AI proxy แอปจะแนะนำพื้นฐานจากกฎ EQ เท่านั้น
''';

  @override
  void initState() {
    super.initState();
    if (widget.provider != null) {
      _provider = widget.provider;
      _ownsProvider = false;
    } else {
      try {
        _provider = HttpAiProvider(
          config: AiProviderConfig.fromEnvironment(),
        );
        _ownsProvider = true;
      } on AiProviderException {
        _provider = null;
        _ownsProvider = false;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    if (_ownsProvider && _provider is HttpAiProvider) {
      (_provider as HttpAiProvider).close();
    }
    super.dispose();
  }

  String _offlineAdvice(String query) {
    final normalized = query.toLowerCase();
    if (normalized.contains('เบส') || normalized.contains('bass')) {
      return '- เพิ่ม 32–64 Hz ทีละ 1–2 dB เพื่อเพิ่มแรงปะทะ\n'
          '- ลด 125–250 Hz เล็กน้อยหากเสียงขุ่น\n'
          '- ระวังการเร่งย่านต่ำมากเกินไป เพราะอาจทำให้เสียงแตก';
    }
    if (normalized.contains('ร้อง') || normalized.contains('vocal')) {
      return '- ลองเพิ่ม 1–4 kHz ทีละ 1 dB เพื่อให้เสียงร้องเด่นขึ้น\n'
          '- หากเสียงแข็งหรือบาดหู ให้ลด 2–4 kHz เล็กน้อย\n'
          '- ทดลองกับเพลงหลายแนวก่อนบันทึก preset';
    }
    if (normalized.contains('แหลม') ||
        normalized.contains('treble') ||
        normalized.contains('แสบ')) {
      return '- ลด 4–8 kHz ทีละ 1–2 dB หากเสียงบาดหู\n'
          '- ลด 8–16 kHz เล็กน้อยหากเสียงซ่ารบกวน\n'
          '- ปรับ output gain ลงเมื่อเพิ่มย่านความถี่หลายจุด';
    }
    return '- ปรับทีละย่านครั้งละ 1–2 dB และฟังเทียบก่อน/หลัง\n'
        '- ลดความถี่ที่รบกวนก่อนเพิ่มย่านที่ต้องการ\n'
        '- ใช้ Studio Flat เป็นจุดเริ่มต้นเพื่อเทียบเสียง';
  }

  Future<void> _submit() async {
    final query = _controller.text.trim();
    if (query.isEmpty || _loading) return;
    _controller.clear();

    final provider = _provider;
    if (provider == null) {
      setState(() {
        response = '''# คำแนะนำสำหรับ: $query

${_offlineAdvice(query)}

> โหมดออฟไลน์: ยังไม่ได้ตั้งค่า EQUALIZER_AI_PROXY_URL จึงไม่ได้เรียก AI model
''';
      });
      return;
    }

    setState(() {
      _loading = true;
      response = '# กำลังประมวลผล…';
    });
    try {
      final answer = await provider.complete(query);
      if (!mounted) return;
      setState(() {
        response = '# คำตอบสำหรับ: $query\n\n$answer';
      });
    } on AiProviderException catch (error) {
      if (!mounted) return;
      setState(() {
        response = '''# ใช้คำแนะนำออฟไลน์แทน

AI proxy: ${error.message}

${_offlineAdvice(query)}
''';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: EqMarkdownWithPreview(markdown: response),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFF111720),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  enabled: !_loading,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'ถามเรื่องการปรับ EQ...',
                    hintStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: const Color(0xFF1A1F2A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFC8FF3D),
                  foregroundColor: Colors.black,
                ),
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
