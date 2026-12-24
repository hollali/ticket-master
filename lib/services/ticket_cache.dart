import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/booking.dart';
import '../models/ticket.dart';

/// Persists the last successfully loaded bookings/tickets so My Tickets and
/// the QR codes still work with no connectivity.
class TicketCache {
  static String _bookingsKey(String userId) => 'bookings:$userId';
  static String _ticketsKey(String bookingId) => 'tickets:$bookingId';

  Future<void> saveBookings(String userId, List<Booking> bookings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bookingsKey(userId), jsonEncode(bookings.map((b) => b.toMap()).toList()));
    } catch (_) {
      // Cache is best-effort.
    }
  }

  Future<List<Booking>> loadBookings(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decode(prefs.getString(_bookingsKey(userId)), Booking.fromMap);
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTickets(String bookingId, List<Ticket> tickets) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_ticketsKey(bookingId), jsonEncode(tickets.map((t) => t.toMap()).toList()));
    } catch (_) {
      // Cache is best-effort.
    }
  }

  Future<List<Ticket>> loadTickets(String bookingId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decode(prefs.getString(_ticketsKey(bookingId)), Ticket.fromMap);
    } catch (_) {
      return [];
    }
  }

  List<T> _decode<T>(String? raw, T Function(Map<String, dynamic>) fromMap) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final data = jsonDecode(raw) as List;
      return data.map((e) => fromMap((e as Map).cast<String, dynamic>())).toList();
    } catch (_) {
      return [];
    }
  }
}
