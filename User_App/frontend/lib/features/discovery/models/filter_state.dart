/// Filter state for discovery results (U-22).
class FilterState {
  final String? foodType;
  final bool isOpenOnly;
  final String? sortBy;

  const FilterState({
    this.foodType,
    this.isOpenOnly = false,
    this.sortBy,
  });

  FilterState copyWith({
    String? Function()? foodType,
    bool? isOpenOnly,
    String? Function()? sortBy,
  }) {
    return FilterState(
      foodType: foodType != null ? foodType() : this.foodType,
      isOpenOnly: isOpenOnly ?? this.isOpenOnly,
      sortBy: sortBy != null ? sortBy() : this.sortBy,
    );
  }

  bool get hasActiveFilters => foodType != null || isOpenOnly || sortBy != null;

  static const FilterState empty = FilterState();
}
