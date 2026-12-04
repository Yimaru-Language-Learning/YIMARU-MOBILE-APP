class ActiveAd {
  final int id;
  final String title;
  final String body;
  final String imageUrl;
  final String ctaText;
  final String targetUrl;
  final String frequency;
  final String exposureId;
  final String sessionId;

  const ActiveAd({
    required this.id,
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.ctaText,
    required this.targetUrl,
    required this.frequency,
    required this.exposureId,
    required this.sessionId,
  });

  factory ActiveAd.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! num || id <= 0) {
      throw const FormatException('Ad response has an invalid id');
    }

    return ActiveAd(
      id: id.toInt(),
      title: _requiredString(json, 'title'),
      body: _requiredString(json, 'body'),
      imageUrl: _requiredString(json, 'image_url'),
      ctaText: _requiredString(json, 'cta_text'),
      targetUrl: _requiredString(json, 'target_url'),
      frequency: _requiredString(json, 'frequency'),
      exposureId: _requiredString(json, 'exposure_id'),
      sessionId: _requiredString(json, 'session_id'),
    );
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Ad response has an invalid $key');
    }
    return value;
  }
}
