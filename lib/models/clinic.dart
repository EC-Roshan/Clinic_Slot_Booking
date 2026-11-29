class Clinic {
  final String id;
  final String name;
  final String location;
  final String timezone;

  const Clinic({
    required this.id,
    required this.name,
    required this.location,
    this.timezone = 'Asia/Kolkata',
  });

  factory Clinic.fromJson(Map<String, dynamic> json) {
    return Clinic(
      id: json['id'] as String,
      name: json['name'] as String,
      location: json['location'] as String,
      timezone: json['timezone'] as String? ?? 'Asia/Kolkata',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'location': location,
    'timezone': timezone,
  };
}

class PatientUser {
  final String id;
  final String fullName;
  final String email;
  final String? phone;

  const PatientUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
  });

  factory PatientUser.fromJson(Map<String, dynamic> json) {
    return PatientUser(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'phone': phone,
  };
}
