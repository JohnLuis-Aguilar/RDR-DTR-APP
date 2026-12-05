import 'profile.dart';

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.userId,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.note,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNote,
    this.profile,
  });

  final String id;
  final String userId;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final String? note;
  final String status;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final DateTime createdAt;
  final Profile? profile;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isActive => status == 'pending' || status == 'approved';

  int get dayCount => endDate.difference(startDate).inDays + 1;

  String get reasonLabel => reasonLabelFor(reason);

  String get statusLabel {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  static const List<String> reasonValues = [
    'sick',
    'vacation',
    'emergency',
    'personal',
    'unpaid',
    'bereavement',
    'other',
  ];

  static String reasonLabelFor(String reason) {
    switch (reason) {
      case 'sick':
        return 'Sick leave';
      case 'vacation':
        return 'Vacation';
      case 'emergency':
        return 'Emergency';
      case 'personal':
        return 'Personal';
      case 'unpaid':
        return 'Unpaid leave';
      case 'bereavement':
        return 'Bereavement';
      case 'other':
        return 'Other';
      default:
        return reason;
    }
  }

  factory LeaveRequest.fromMap(Map<String, dynamic> map) {
    final profileData = map['profiles'];
    final reviewedAt = map['reviewed_at'] as String?;
    return LeaveRequest(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: DateTime.parse(map['end_date'] as String),
      reason: (map['reason'] as String?) ?? 'other',
      note: map['note'] as String?,
      status: (map['status'] as String?) ?? 'pending',
      reviewedBy: map['reviewed_by'] as String?,
      reviewedAt: reviewedAt == null ? null : DateTime.parse(reviewedAt),
      reviewNote: map['review_note'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      profile: profileData is Map<String, dynamic>
          ? Profile.fromMap(profileData)
          : null,
    );
  }
}
