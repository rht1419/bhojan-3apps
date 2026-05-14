import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class BhojanSkeletonBlock extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const BhojanSkeletonBlock({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<BhojanSkeletonBlock> createState() => _BhojanSkeletonBlockState();
}

class _BhojanSkeletonBlockState extends State<BhojanSkeletonBlock>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Color?> _colorTween;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _colorTween = ColorTween(
      begin: AppColors.neutral,
      end: Colors.grey.shade300,
    ).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _colorTween,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: _colorTween.value,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}




