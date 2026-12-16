import '../models/user.dart';

/// Central place for role-based decisions.
/// NEVER hardcode role names elsewhere — always go through here.
class RoleUtils {
  static bool isManager(User? user) => user?.roleCategory == 'management';

  static bool isStaff(User? user) => (user?.roleCategory ?? 'staff') == 'staff';

  /// Human-friendly label for a role name.
  /// Falls back to the role name itself if unknown.
  static String displayName(String roleName) {
    switch (roleName) {
      case 'Owner':      return 'Owner';
      case 'Admin':      return 'Admin';
      case 'Supervisor': return 'Supervisor';
      case 'Branch':     return 'Branch Manager';
      case 'Cashier':    return 'Cashier';
      case 'Waiter':     return 'Waiter';
      case 'Cook':       return 'Cook';
      case 'Barista':    return 'Barista';
      case 'Cleaner':    return 'Cleaner';
      default:           return roleName;
    }
  }
}