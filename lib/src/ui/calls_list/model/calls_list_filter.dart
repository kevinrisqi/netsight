import 'package:equatable/equatable.dart';
import 'package:netsight/src/model/netsight_http_call.dart';

/// HTTP methods available in the calls list filter.
enum CallsListMethod {
  get,
  post,
  put,
  patch,
  delete,
  head,
  options,
  other,
}

/// Status groups available in the calls list filter.
enum CallsListStatusGroup {
  pending,
  information,
  success,
  redirection,
  clientError,
  serverError,
  error,
}

/// Immutable filter applied to the calls list on top of the search query.
class CallsListFilter extends Equatable {
  const CallsListFilter({
    this.selectedMethods = const <CallsListMethod>{},
    this.selectedStatusGroups = const <CallsListStatusGroup>{},
    this.onlyDuplicates = false,
  });

  final Set<CallsListMethod> selectedMethods;
  final Set<CallsListStatusGroup> selectedStatusGroups;
  final bool onlyDuplicates;

  /// Whether any filter criterion is active.
  bool get isActive =>
      selectedMethods.isNotEmpty ||
      selectedStatusGroups.isNotEmpty ||
      onlyDuplicates;

  /// Whether [call] satisfies every active filter criterion.
  bool matches(NetSightHttpCall call) {
    if (selectedMethods.isNotEmpty &&
        !selectedMethods.contains(methodOf(call.method))) {
      return false;
    }
    if (selectedStatusGroups.isNotEmpty &&
        !selectedStatusGroups.contains(statusGroupOf(call))) {
      return false;
    }
    if (onlyDuplicates && !call.isDuplicate) {
      return false;
    }
    return true;
  }

  /// Returns the filter method matching [method], falling back to [other].
  static CallsListMethod methodOf(String method) => switch (
    method.trim().toUpperCase()
  ) {
    'GET' => CallsListMethod.get,
    'POST' => CallsListMethod.post,
    'PUT' => CallsListMethod.put,
    'PATCH' => CallsListMethod.patch,
    'DELETE' => CallsListMethod.delete,
    'HEAD' => CallsListMethod.head,
    'OPTIONS' => CallsListMethod.options,
    _ => CallsListMethod.other,
  };

  /// Returns the status group of [call].
  static CallsListStatusGroup statusGroupOf(NetSightHttpCall call) {
    if (call.error != null) return CallsListStatusGroup.error;
    final int? status = call.response?.status;
    if (call.loading || status == null) return CallsListStatusGroup.pending;
    return switch (status) {
      >= 100 && < 200 => CallsListStatusGroup.information,
      >= 200 && < 300 => CallsListStatusGroup.success,
      >= 300 && < 400 => CallsListStatusGroup.redirection,
      >= 400 && < 500 => CallsListStatusGroup.clientError,
      >= 500 && < 600 => CallsListStatusGroup.serverError,
      _ => CallsListStatusGroup.error,
    };
  }

  @override
  List<Object?> get props => [
    selectedMethods,
    selectedStatusGroups,
    onlyDuplicates,
  ];
}
