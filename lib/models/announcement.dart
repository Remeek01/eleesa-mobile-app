class Announcement {
  final int noticeId;
  final String title;
  final String category;
  final String eventDate;
  final String venue;
  final String body;
  final String postedBy;
  final int rsvpCount;
  final DateTime? createdAt;

  const Announcement({
    required this.noticeId,
    required this.title,
    required this.category,
    required this.eventDate,
    required this.venue,
    required this.body,
    required this.postedBy,
    required this.rsvpCount,
    this.createdAt,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      noticeId: int.tryParse(json['notice_id'].toString()) ?? 0,
      title: (json['title'] ?? '').toString(),
      category: (json['category'] ?? 'Department Notice').toString(),
      eventDate: (json['event_date'] ?? '').toString(),
      venue: (json['venue'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      postedBy: (json['posted_by'] ?? '').toString(),
      rsvpCount: int.tryParse((json['rsvp_count'] ?? 0).toString()) ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'category': category,
      'event_date': eventDate,
      'venue': venue,
      'body': body,
      'posted_by': postedBy,
    };
  }
}