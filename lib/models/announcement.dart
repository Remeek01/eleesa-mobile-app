class Announcement {
  final int id;
  final String title;
  final String content;
  final String category;
  final String authorName;
  final String authorRole;
  final String? authorEmail;
  final String? eventDate;
  final String? targetAudience;
  final String? imageUrl;
  final int rsvpCount;
  final bool isAttending;
  final String? createdAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.authorName,
    this.authorRole = 'executive',
    this.authorEmail,
    this.eventDate,
    this.targetAudience,
    this.imageUrl,
    this.rsvpCount = 0,
    this.isAttending = false,
    this.createdAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final parsedId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '0') ?? 0;

    final rawCount =
        json['rsvp_count'] ?? json['rsvps'] ?? json['attendees_count'] ?? 0;
    final parsedCount = rawCount is int
        ? rawCount
        : int.tryParse(rawCount?.toString() ?? '0') ?? 0;

    final rawAttending = json['is_attending'] ?? json['rsvped'] ?? false;
    final parsedAttending = rawAttending is bool
        ? rawAttending
        : rawAttending.toString().toLowerCase() == 'true';

    return Announcement(
      id: parsedId,
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      category: (json['category'] ?? 'Academic').toString(),
      authorName: (json['author_name'] ?? 'ELEESA Admin').toString(),
      authorRole: (json['author_role'] ?? 'executive').toString(),
      authorEmail: json['author_email']?.toString(),
      eventDate: json['event_date']?.toString(),
      targetAudience: json['target_audience']?.toString(),
      imageUrl: json['image_url']?.toString(),
      rsvpCount: parsedCount,
      isAttending: parsedAttending,
      createdAt: json['created_at']?.toString(),
    );
  }

  Announcement copyWith({
    int? id,
    String? title,
    String? content,
    String? category,
    String? authorName,
    String? authorRole,
    String? authorEmail,
    String? eventDate,
    String? targetAudience,
    String? imageUrl,
    int? rsvpCount,
    bool? isAttending,
    String? createdAt,
  }) {
    return Announcement(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      category: category ?? this.category,
      authorName: authorName ?? this.authorName,
      authorRole: authorRole ?? this.authorRole,
      authorEmail: authorEmail ?? this.authorEmail,
      eventDate: eventDate ?? this.eventDate,
      targetAudience: targetAudience ?? this.targetAudience,
      imageUrl: imageUrl ?? this.imageUrl,
      rsvpCount: rsvpCount ?? this.rsvpCount,
      isAttending: isAttending ?? this.isAttending,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}