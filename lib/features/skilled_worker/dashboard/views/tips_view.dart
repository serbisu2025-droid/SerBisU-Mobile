import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

// Parse hex color strings like #RRGGBB or #AARRGGBB into a Color
Color _parseColor(dynamic value) {
  try {
    String hex = (value ?? '').toString().trim();
    if (hex.isEmpty) return const Color(0xFF1A1A1A);
    if (!hex.startsWith('#')) hex = '#$hex';
    if (hex.length == 7) {
      // #RRGGBB -> add full alpha
      final intVal = int.parse('FF${hex.substring(1)}', radix: 16);
      return Color(intVal);
    }
    if (hex.length == 9) {
      // #AARRGGBB
      final intVal = int.parse(hex.substring(1), radix: 16);
      return Color(intVal);
    }
    return const Color(0xFF1A1A1A);
  } catch (_) {
    return const Color(0xFF1A1A1A);
  }
}

class WorkerTipsScreen extends StatelessWidget {
  const WorkerTipsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af),
                Color(0xFF3b82f6),
              ],
            ),
          ),
        ),
        title: Text(
          'Tips & Resources',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 18,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('tips')
            .where('target', isEqualTo: 'worker')
            .where('active', isEqualTo: true)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Failed to load tips',
                style: GoogleFonts.poppins(color: Colors.grey[600]),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lightbulb_outline,
                        size: 48, color: Colors.grey[400]),
                    const SizedBox(height: 12),
                    Text(
                      'No tips available yet',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Check back later for helpful resources.',
                      style: GoogleFonts.poppins(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>? ?? {};
              final title = (data['title'] ?? 'Untitled').toString();
              final content = (data['content'] ?? '').toString();
              final chip = (data['category'] ?? '').toString();
              final style = (data['style'] ?? {}) as Map<String, dynamic>;
              final variant = (style['variant'] ?? 'card').toString();
              final emoji = (style['emoji'] ?? '').toString();
              final imageUrl = (style['imageUrl'] ?? '').toString();
              final useGradient = style['useGradient'] == true;
              final gradientFrom =
                  _parseColor(style['gradientFrom'] ?? '#1e40af');
              final gradientTo = _parseColor(style['gradientTo'] ?? '#3b82f6');
              final bgColor = _parseColor(style['bgColor'] ?? '#ffffff');
              final textColor = _parseColor(style['textColor'] ?? '#1a1a1a');
              final accentColor =
                  _parseColor(style['accentColor'] ?? '#003b73');
              final chipColor = _parseColor(style['chipColor'] ?? '#003b73');

              final cardDecoration = BoxDecoration(
                color: useGradient ? null : bgColor,
                gradient: useGradient
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          gradientFrom.withValues(alpha: 0.06),
                          gradientTo.withValues(alpha: 0.08)
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: accentColor.withValues(alpha: 0.06)),
              );

              final headerIcon = Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: emoji.isNotEmpty
                    ? Text(emoji, style: GoogleFonts.poppins(fontSize: 16))
                    : Icon(Icons.tips_and_updates_outlined,
                        color: accentColor, size: 18),
              );

              final chipWidget = chip.isNotEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: chipColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        chip,
                        style:
                            GoogleFonts.poppins(fontSize: 11, color: chipColor),
                      ),
                    )
                  : const SizedBox.shrink();

              final titleWidget = Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              );

              final contentWidget = Text(
                content,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: textColor.withValues(alpha: 0.85),
                ),
              );

              final imageWidget = imageUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        imageUrl,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, _, __) =>
                            const SizedBox.shrink(),
                      ),
                    )
                  : const SizedBox.shrink();

              // Layout by variant
              Widget cardChild = Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (imageUrl.isNotEmpty) ...[
                      imageWidget,
                      const SizedBox(height: 12),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        headerIcon,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleWidget,
                              if (chip.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                chipWidget,
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    contentWidget,
                  ],
                ),
              );

              if (variant == 'banner') {
                cardChild = Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          headerIcon,
                          const SizedBox(width: 12),
                          Expanded(child: titleWidget),
                          if (chip.isNotEmpty) chipWidget,
                        ],
                      ),
                      const SizedBox(height: 8),
                      contentWidget,
                      if (imageUrl.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        imageWidget,
                      ],
                    ],
                  ),
                );
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: cardDecoration,
                child: cardChild,
              );
            },
          );
        },
      ),
    );
  }
}
