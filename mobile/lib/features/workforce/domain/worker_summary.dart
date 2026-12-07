import '../../../core/localization/employee_identity.dart';

class WorkerSummary {
  const WorkerSummary({
    required this.id,
    required this.fullName,
    required this.city,
    required this.brigadeName,
    this.identityDetails = const {},
    this.workStatus,
    this.employeeId,
    this.phone,
    this.passportNumber,
    this.objectName,
    this.photoUrl,
    this.isSelf = false,
  });

  factory WorkerSummary.fromJson(Map<String, dynamic> json) {
    final assignment = json['assignment'] as Map<String, dynamic>?;
    return WorkerSummary(
      identityDetails: {
        for (final key in employeeIdentityLabels.keys)
          if (json[key] != null) key: json[key],
      },
      workStatus: json['work_status'] as String?,
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      city: json['city'] as String?,
      brigadeName:
          (assignment?['brigade_name'] ?? json['brigade_name']) as String?,
      employeeId: json['employee_id'] as String?,
      phone: json['phone'] as String?,
      passportNumber: json['passport_number'] as String?,
      objectName: assignment?['object_name'] as String?,
      photoUrl: json['photo_url'] as String?,
      isSelf: json['is_self'] as bool? ?? false,
    );
  }

  final Map<String, dynamic> identityDetails;
  final String? workStatus;
  final String id;
  final String fullName;
  final String? city;
  final String? brigadeName;
  final String? employeeId;
  final String? phone;
  final String? passportNumber;
  final String? objectName;
  final String? photoUrl;
  final bool isSelf;
}

class WorkObjectSummary {
  const WorkObjectSummary({
    required this.id,
    required this.name,
    required this.address,
    required this.status,
  });

  factory WorkObjectSummary.fromJson(Map<String, dynamic> json) {
    return WorkObjectSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String,
      status: json['status'] as String,
    );
  }

  final String id;
  final String name;
  final String address;
  final String status;
}
