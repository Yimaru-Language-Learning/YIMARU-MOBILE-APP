import 'package:flutter/material.dart';
import 'package:yimaru_app/models/active_ad.dart';
import 'package:yimaru_app/ui/common/app_colors.dart';

class AdBanner extends StatefulWidget {
  const AdBanner({
    super.key,
    required this.ad,
    required this.onImpression,
    required this.onTapCta,
    required this.onDismiss,
  });

  final ActiveAd ad;
  final VoidCallback onImpression;
  final VoidCallback onTapCta;
  final VoidCallback onDismiss;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onImpression();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral14.withValues(alpha: 0.1),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              widget.ad.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: AppColors.magenta38.withValues(alpha: 0.12),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  widget.ad.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.neutral14,
                  ),
                ),
              ),
            ),
            // Top-right X close button
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: widget.onDismiss,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: kcWhite,
                  ),
                ),
              ),
            ),
            // Bottom-right CTA button overlaid on the background
            Positioned(
              bottom: 8,
              right: 10,
              left: 10,
              child: Align(
                alignment: Alignment.bottomRight,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: ElevatedButton(
                    onPressed: widget.onTapCta,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.magenta38,
                      foregroundColor: kcWhite,
                      elevation: 2,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      widget.ad.ctaText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
