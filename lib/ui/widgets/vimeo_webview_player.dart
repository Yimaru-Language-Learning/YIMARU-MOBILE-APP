import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class VimeoWebViewPlayer extends StatefulWidget {
  const VimeoWebViewPlayer({
    super.key,
    required this.videoUrl,
  });

  final String videoUrl;

  @override
  State<VimeoWebViewPlayer> createState() => _VimeoWebViewPlayerState();
}

class _VimeoWebViewPlayerState extends State<VimeoWebViewPlayer> {
  bool _isLoading = true;

  String _toEmbedUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return rawUrl;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    String? videoId;
    String? hash = uri.queryParameters['h'];

    for (var i = 0; i < segments.length; i++) {
      if (RegExp(r'^\d+$').hasMatch(segments[i])) {
        videoId = segments[i];
        if (hash == null && i + 1 < segments.length) {
          hash = segments[i + 1];
        }
        break;
      }
    }

    if (videoId == null) return rawUrl;

    final query = <String, String>{
      if (hash != null && hash.isNotEmpty) 'h': hash,
      'playsinline': '1',
      'autoplay': '0',
      'title': '0',
      'byline': '0',
      'portrait': '0',
      'dnt': '1',
    };

    return Uri.https('player.vimeo.com', '/video/$videoId', query).toString();
  }

  @override
  Widget build(BuildContext context) {
    final embedUrl = _toEmbedUrl(widget.videoUrl);

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        children: [
          InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(embedUrl)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              mediaPlaybackRequiresUserGesture: false,
              allowsInlineMediaPlayback: true,
              transparentBackground: true,
            ),
            onLoadStop: (_, __) {
              if (mounted) {
                setState(() {
                  _isLoading = false;
                });
              }
            },
          ),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
        ],
      ),
    );
  }
}
