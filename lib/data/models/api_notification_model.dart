class ApiNotification {
  final int id;
  final String title;
  final String body;
  final int? authorId;
  final DateTime? createdAt;

  ApiNotification({
    required this.id,
    required this.title,
    required this.body,
    this.authorId,
    this.createdAt,
  });

  factory ApiNotification.fromJson(Map<String, dynamic> json) {
    int parsedId = 0;
    if (json['id'] is int) {
      parsedId = json['id'] as int;
    } else if (json['id'] != null) {
      parsedId = int.tryParse(json['id'].toString()) ?? 0;
    }

    int? parsedAuthorId;
    if (json['authorId'] is int) {
      parsedAuthorId = json['authorId'] as int;
    } else if (json['authorId'] != null) {
      parsedAuthorId = int.tryParse(json['authorId'].toString());
    }

    DateTime? parsedDate;
    if (json['createdAt'] != null) {
      parsedDate = DateTime.tryParse(json['createdAt'].toString());
    }

    return ApiNotification(
      id: parsedId,
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      authorId: parsedAuthorId,
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'authorId': authorId,
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}
