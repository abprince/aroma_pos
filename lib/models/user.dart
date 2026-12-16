class User {
  final int id;
  final String username;
  final String fullName;
  final String role;
  final String roleCategory;
  final String? email;
  final int posEnabled;
  final int branchId;
  final String branchName;
  final String? avatarUrl;

  User({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    this.roleCategory = 'staff',
    this.email,
    required this.posEnabled,
    required this.branchId,
    required this.branchName,
    this.avatarUrl,
  });

  bool get isManager => roleCategory == 'management';

  factory User.fromJson(Map<String, dynamic> j) {
    final idRaw = j['user_id'] ?? j['id'] ?? 0;
    return User(
      id: _toInt(idRaw),
      username: j['username']?.toString() ?? '',
      fullName: j['full_name']?.toString() ?? '',
      role: j['role']?.toString() ?? '',
      roleCategory: j['role_category']?.toString() ?? 'staff',
      email: j['email']?.toString(),
      posEnabled: _toInt(j['pos_enabled'] ?? 0),
      branchId: _toInt(j['branch_id'] ?? 0),
      branchName: j['branch_name']?.toString() ?? '',
      avatarUrl: j['avatar_url']?.toString(),
    );
  }

  User copyWith({String? avatarUrl}) => User(
    id: id,
    username: username,
    fullName: fullName,
    role: role,
    roleCategory: roleCategory,
    email: email,
    posEnabled: posEnabled,
    branchId: branchId,
    branchName: branchName,
    avatarUrl: avatarUrl ?? this.avatarUrl,
  );

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }
}