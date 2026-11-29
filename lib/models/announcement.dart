typedef JsonMap = Map<String, dynamic>;

class Announcement {
  final int id;
  final String title;
  final String content;
  final String category;
  final String authorName;
  final String authorRole;
  final String? eventDate;
  final String createdAt;
  final int rsvpCount;
  final bool isAttending;

  const Announcement({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.authorName,
    required this.authorRole,
    this.eventDate,
    required this.createdAt,
    this.rsvpCount = 0,
    this.isAttending = false,
  });

  factory Announcement.fromJson(JsonMap json, {String? currentUserEmail}) {
    final rawId = json['id'] ?? json['notice_id'] ?? 0;
    final parsedId =
        rawId is int ? rawId : int.tryParse(rawId.toString()) ?? 0;

    final rawRsvp =
        json['rsvp_count'] ?? json['rsvps'] ?? json['attendees_count'] ?? 0;
    final parsedRsvp =
        rawRsvp is int ? rawRsvp : int.tryParse(rawRsvp.toString()) ?? 0;

    bool attending = json['is_attending'] == true || json['rsvped'] == true;
    final attendeesList = json['attendees'] ?? json['rsvp_emails'];
    if (!attending &&
        currentUserEmail != null &&
        currentUserEmail.isNotEmpty &&
        attendeesList is List) {
      final lowerEmail = currentUserEmail.trim().toLowerCase();
      attending = attendeesList
          .any((e) => e.toString().trim().toLowerCase() == lowerEmail);
    }

    return Announcement(
      id: parsedId,
      title: (json['title'] ?? 'Department Notice').toString(),
      content: (json['content'] ?? json['body'] ?? json['description'] ?? '')
          .toString(),
      category: (json['category'] ?? 'General').toString(),
      authorName:
          (json['author_name'] ?? json['posted_by'] ?? 'ELEESA Secretariat')
              .toString(),
      authorRole: (json['author_role'] ?? 'executive').toString(),
      eventDate: json['event_date']?.toString(),
      createdAt: (json['created_at'] ?? json['date'] ?? '').toString(),
      rsvpCount: parsedRsvp,
      isAttending: attending,
    );
  }

  Announcement copyWith({
    int? rsvpCount,
    bool? isAttending,
  }) {
    return Announcement(
      id: id,
      title: title,
      content: content,
      category: category,
      authorName: authorName,
      authorRole: authorRole,
      eventDate: eventDate,
      createdAt: createdAt,
      rsvpCount: rsvpCount ?? this.rsvpCount,
      isAttending: isAttending ?? this.isAttending,
    );
  }
}