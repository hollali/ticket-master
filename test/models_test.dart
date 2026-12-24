import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_master/models/event.dart';
import 'package:ticket_master/models/ticket_tier.dart';
import 'package:ticket_master/models/booking.dart';
import 'package:ticket_master/models/ticket.dart';

void main() {
  group('Event.fromMap', () {
    test('parses snake_case rows from Supabase', () {
      final e = Event.fromMap('1', {
        'title': 'Concert',
        'description': 'Live music',
        'category': 'concert',
        'venue_name': 'Arena',
        'venue_city': 'Berlin',
        'start_time': '2026-05-01T20:00:00Z',
        'end_time': '2026-05-01T23:00:00Z',
        'status': 'published',
      });

      expect(e.id, '1');
      expect(e.title, 'Concert');
      expect(e.venueName, 'Arena');
      expect(e.venueCity, 'Berlin');
      expect(e.startTime.toUtc(), DateTime.utc(2026, 5, 1, 20));
      expect(e.endTime!.toUtc(), DateTime.utc(2026, 5, 1, 23));
    });

    test('falls back to camelCase keys and tolerates missing values', () {
      final e = Event.fromMap('2', {
        'title': 'Game',
        'venueName': 'Stadium',
        'startTime': '2026-06-02T18:30:00Z',
      });

      expect(e.venueName, 'Stadium');
      expect(e.startTime.toUtc(), DateTime.utc(2026, 6, 2, 18, 30));
      expect(e.endTime, isNull);
      expect(e.status, 'published');
    });

    test('does not throw on an invalid date', () {
      final e = Event.fromMap('3', {'title': 'Bad date', 'start_time': 'not-a-date'});
      expect(e.startTime, isA<DateTime>());
    });
  });

  group('TicketTier.fromMap', () {    test('converts numeric values and defaults', () {
      final t = TicketTier.fromMap('t1', {
        'event_id': 'e1',
        'name': 'VIP',
        'price': 49.99,
        'quantity': 100,
        'available': 42,
      });

      expect(t.eventId, 'e1');
      expect(t.name, 'VIP');
      expect(t.price, 49.99);
      expect(t.available, 42);
    });

    test('handles nulls safely', () {
      final t = TicketTier.fromMap('t2', {});
      expect(t.price, 0);
      expect(t.available, 0);
      expect(t.eventId, '');
    });
  });

  group('offline cache serialization', () {
    test('Booking survives a toMap/fromMap round-trip', () {
      final b = Booking(
        id: 'b1',
        userId: 'u1',
        eventId: 'e1',
        status: 'confirmed',
        totalAmount: 125.5,
        createdAt: DateTime.utc(2026, 3, 4, 5, 6),
        eventTitle: 'Show',
        eventStart: DateTime.utc(2026, 4, 1, 20),
      );
      final copy = Booking.fromMap(b.toMap());
      expect(copy.id, b.id);
      expect(copy.totalAmount, b.totalAmount);
      expect(copy.createdAt, b.createdAt);
      expect(copy.eventTitle, b.eventTitle);
      expect(copy.eventStart, b.eventStart);
    });

    test('Ticket survives a toMap/fromMap round-trip', () {
      final t = Ticket(id: 't1', bookingId: 'b1', tierId: 'tier1', code: 'ABCD1234', status: 'valid', tierName: 'VIP');
      final copy = Ticket.fromMap(t.toMap());
      expect(copy.id, t.id);
      expect(copy.code, t.code);
      expect(copy.status, t.status);
      expect(copy.tierName, t.tierName);
    });
  });
}
