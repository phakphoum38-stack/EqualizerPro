import 'package:flutter/material.dart';

import '../../../equalizer/presentation/widgets/eq_markdown_with_preview.dart';

class AiAssistantTab extends StatefulWidget {
  const AiAssistantTab({super.key});

  @override
  State<AiAssistantTab> createState() => _AiAssistantTabState();
}

class _AiAssistantTabState extends State<AiAssistantTab> {
  final _controller = TextEditingController();
  String response = '''# EQ quick guide

พิมพ์สิ่งที่อยากปรับ เช่น เบสแน่น เสียงร้องชัด หรือเสียงแหลมบาดหู

> โหมดออฟไลน์: ยังไม่ได้เชื่อมต่อ AI provider จึงให้คำแนะนำพื้นฐานจากกฎ EQ เท่านั้น
''';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    final normalized = query.toLowerCase();
    final String advice;
    if (normalized.contains('เบส') || normalized.contains('bass')) {
      advice =
          '- เพิ่ม 32–64 Hz ทีละ 1–2 dB เพื่อเพิ่มแรงปะทะ\n'
          '- ลด 125–250 Hz เล็กน้อยหากเสียงขุ่น\n'
          '- ระวังการเร่งย่านต่ำมากเกินไป เพราะอาจทำให้เสียงแตก';
    } else if (normalized.contains('ร้อง') || normalized.contains('vocal')) {
      advice =
          '- ลองเพิ่ม 1–4 kHz ทีละ 1 dB เพื่อให้เสียงร้องเด่นขึ้น\n'
          '- หากเสียงแข็งหรือบาดหู ให้ลด 2–4 kHz เล็กน้อย\n'
          '- ทดลองกับเพลงหลายแนวก่อนบันทึก preset';
    } else if (normalized.contains('แหลม') ||
        normalized.contains('treble') ||
        normalized.contains('แสบ')) {
      advice =
          '- ลด 4–8 kHz ทีละ 1–2 dB หากเสียงบาดหู\n'
          '- ลด 8–16 kHz เล็กน้อยหากเสียงซ่ารบกวน\n'
          '- ปรับ output gain ลงเมื่อเพิ่มย่านความถี่หลายจุด';
    } else {
      advice =
          '- ปรับทีละย่านครั้งละ 1–2 dB และฟังเทียบก่อน/หลัง\n'
          '- ลดความถี่ที่รบกวนก่อนเพิ่มย่านที่ต้องการ\n'
          '- ใช้ Studio Flat เป็นจุดเริ่มต้นเพื่อเทียบเสียง';
    }
    setState(() {
      response =
          '''# คำแนะนำสำหรับ: $query

$advice

> คำแนะนำนี้เป็นแนวทางเริ่มต้น ไม่ใช่ผลจาก AI model ที่เชื่อมต่ออยู่ ปรับตามหูฟัง ลำโพง และเพลงที่ใช้งานจริง
''';
    });
    _controller.clear();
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
                onPressed: _submit,
                child: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
