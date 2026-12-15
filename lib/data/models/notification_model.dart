class AppNotification {
  final int id;
  final String title;
  final String body;
  final int? authorId;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.authorId,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] is int ? json['id'] as int : int.parse(json['id'].toString()),
      title: json['title'] as String? ?? 'Notification',
      body: json['body'] as String? ?? json['content'] as String? ?? '',
      authorId: json['authorId'] is int ? json['authorId'] as int : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'authorId': authorId,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
