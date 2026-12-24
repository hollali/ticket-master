class Booking {
  final String id;
  final String userId;
  final String eventId;
  final String status;
  final double totalAmount;
  final DateTime createdAt;
  final String? eventTitle;
  final DateTime? eventStart;

  Booking({
    required this.id,
    required this.userId,
    required this.eventId,
    required this.status,
    required this.totalAmount,
    required this.createdAt,
    this.eventTitle,
    this.eventStart,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'event_id': eventId,
        'status': status,
        'total_amount': totalAmount,
        'created_at': createdAt.toIso8601String(),
        'event_title': eventTitle,
        'event_start': eventStart?.toIso8601String(),
      };

  factory Booking.fromMap(Map<String, dynamic> m) => Booking(
        id: m['id'].toString(),
        userId: m['user_id'].toString(),
        eventId: m['event_id'].toString(),
        status: m['status'] ?? 'pending',
        totalAmount: (m['total_amount'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
        eventTitle: m['event_title']?.toString(),
        eventStart: m['event_start'] == null ? null : DateTime.tryParse(m['event_start'].toString()),
      );
}
