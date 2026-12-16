import '../models/branch_stats.dart';
import '../models/staff_detail.dart';
import '../models/staff_summary.dart';
import 'api_client.dart';

class ManagerService {
  final ApiClient _api = ApiClient();

  Future<List<StaffSummary>> fetchStaff() async {
    final res = await _api.staffList();
    return ((res['staff'] as List?) ?? [])
        .map((s) => StaffSummary.fromJson(s as Map<String, dynamic>))
        .toList();
  }

  Future<StaffDetail> fetchStaffDetail(int userId) async {
    final res = await _api.staffDetail(userId);
    return StaffDetail.fromJson(res);
  }

  Future<BranchStats> fetchBranchStats() async {
    final res = await _api.branchStatsToday();
    return BranchStats.fromJson(res['branch'] as Map<String, dynamic>);
  }
}