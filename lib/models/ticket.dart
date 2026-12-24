class Ticket {
  final String id;
  final String bookingId;
  final String tierId;
  final String code;
  final String status;
  final String? tierName;

  Ticket({
    required this.id,
    required this.bookingId,
    required this.tierId,
    required this.code,
    required this.status,
    this.tierName,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'booking_id': bookingId,
        'tier_id': tierId,
        'code': code,
        'status': status,
        'tier_name': tierName,
      };

  factory Ticket.fromMap(Map<String, dynamic> m) => Ticket(
        id: m['id'].toString(),
        bookingId: m['booking_id'].toString(),
        tierId: m['tier_id'].toString(),
        code: m['code'] ?? '',
        status: m['status'] ?? 'valid',
        tierName: m['tier_name']?.toString(),
      );
}
