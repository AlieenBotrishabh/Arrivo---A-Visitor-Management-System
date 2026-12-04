// Data from the API. Field names match the JSON from backend/app/main.py.

DateTime? _date(dynamic value) => value == null ? null : DateTime.parse(value as String);

/// Roles that can host visitors.
const hostRoles = ['EMPLOYEE', 'MANAGER'];

/// A staff member who can sign in.
class User {
  const User({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.phone = '',
    this.department = '',
    this.backupUserId,
    this.isActive = true,
  });

  final int id;
  final String fullName;
  final String email;
  final String role; // ADMIN, RECEPTIONIST, SECURITY, EMPLOYEE or MANAGER
  final String phone;
  final String department;
  final int? backupUserId;
  final bool isActive;

  String get firstName => fullName.split(' ').first;

  /// Employees and managers can host visitors.
  bool get isHost => hostRoles.contains(role);

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'],
        fullName: json['full_name'],
        email: json['email'],
        role: json['role'],
        phone: json['phone'] ?? '',
        department: json['department'] ?? '',
        backupUserId: json['backup_user_id'],
        isActive: json['is_active'] ?? true,
      );
}

/// Created when the host doesn't reply in time.
class Escalation {
  const Escalation({required this.id, required this.contact, required this.resolved});

  final int id;
  final String contact; // backup host's name and phone
  final bool resolved;

  factory Escalation.fromJson(Map<String, dynamic> json) => Escalation(
        id: json['id'],
        contact: json['alternate_contact'] ?? "the host's team",
        resolved: json['resolved_at'] != null,
      );
}

/// Government ID and photo checked at reception (only the last 4 ID characters are kept).
class Verification {
  const Verification({
    required this.idType,
    required this.idLabel,
    required this.idNumber,
    required this.photoUrl,
    required this.verifiedAt,
    this.idPhotoUrl,
    this.verifiedBy,
  });

  final String idType; // AADHAAR, PAN, PASSPORT, ...
  final String idLabel; // e.g. "Aadhaar"
  final String idNumber; // masked, e.g. "•••• 0124"
  final String photoUrl; // /api/visits/{id}/photo (needs the sign-in token)
  final String? idPhotoUrl;
  final DateTime verifiedAt;
  final String? verifiedBy;

  factory Verification.fromJson(Map<String, dynamic> json) => Verification(
        idType: json['id_type'],
        idLabel: json['id_label'],
        idNumber: json['id_number'],
        photoUrl: json['photo_url'],
        idPhotoUrl: json['id_photo_url'],
        verifiedAt: _date(json['verified_at'])!,
        verifiedBy: json['verified_by'],
      );
}

/// One visit, with its visitor, host and all timestamps.
class Visit {
  const Visit({
    required this.id,
    required this.hostId,
    required this.visitType,
    required this.purpose,
    required this.status,
    required this.expectedArrival,
    required this.visitorName,
    required this.visitorCompany,
    required this.visitorPhone,
    required this.host,
    this.meetingRoom,
    this.inviteToken,
    this.qrToken,
    this.rejectionReason,
    this.hostNote,
    this.arrivedAt,
    this.ackDeadline,
    this.acknowledgedAt,
    this.escalation,
    this.waitSeconds,
    this.meetingSeconds,
    this.verification,
  });

  final int id;
  final int hostId;
  final String visitType; // INVITED or WALK_IN
  final String purpose;
  final String status;
  final DateTime expectedArrival;
  final String visitorName;
  final String visitorCompany;
  final String visitorPhone;
  final User host;
  final String? meetingRoom;
  final String? inviteToken;
  final String? qrToken;
  final String? rejectionReason;
  final String? hostNote; // e.g. "Host on the way"
  final DateTime? arrivedAt;
  final DateTime? ackDeadline; // host must reply before this
  final DateTime? acknowledgedAt;
  final Escalation? escalation;
  final int? waitSeconds;
  final int? meetingSeconds;
  final Verification? verification; // set at check-in

  bool get isWithHost => status == 'WITH_HOST';

  /// Checked in and the host hasn't replied yet.
  bool get waitingForReply => !isWithHost && acknowledgedAt == null && ackDeadline != null;

  factory Visit.fromJson(Map<String, dynamic> json) {
    final visitor = json['visitor'] as Map<String, dynamic>;
    return Visit(
      id: json['id'],
      hostId: json['host_id'],
      visitType: json['visit_type'],
      purpose: json['purpose'],
      status: json['status'],
      expectedArrival: _date(json['expected_arrival'])!,
      visitorName: visitor['full_name'] ?? '',
      visitorCompany: visitor['company'] ?? '',
      visitorPhone: visitor['phone'] ?? '',
      host: User.fromJson(json['host']),
      meetingRoom: json['meeting_room'],
      inviteToken: json['invite_token'],
      qrToken: json['qr_token'],
      rejectionReason: json['rejection_reason'],
      hostNote: json['host_note'],
      arrivedAt: _date(json['arrived_at']),
      ackDeadline: _date(json['ack_deadline']),
      acknowledgedAt: _date(json['acknowledged_at']),
      escalation: json['escalation'] == null ? null : Escalation.fromJson(json['escalation']),
      waitSeconds: json['wait_seconds'],
      meetingSeconds: json['meeting_seconds'],
      verification: json['verification'] == null ? null : Verification.fromJson(json['verification']),
    );
  }
}

/// An in-app notification (shown under the bell).
class AppNotification {
  const AppNotification({
    required this.type,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  final String type; // ARRIVAL, APPROVAL_REQUEST, ESCALATION or STATUS
  final String message;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        type: json['type'],
        message: json['message'],
        isRead: json['is_read'],
        createdAt: _date(json['created_at'])!,
      );
}

List<Visit> visitsFrom(dynamic list) => [for (final item in list as List) Visit.fromJson(item)];

List<User> usersFrom(dynamic list) => [for (final item in list as List) User.fromJson(item)];
