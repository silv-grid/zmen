import '../../../data/models/risk_level.dart';
import 'facility.dart';

/// Filter chips on the facilities screen.
/// Contract: docs/contracts/hospitals.md §5.
enum FacilityFilter { allNearby, urology, generalHospital, fertility }

/// What the latest screening says, used only to pick the default chip.
class ScreeningContext {
  const ScreeningContext({
    required this.risk,
    required this.phAbnormal,
    required this.concentrationAbnormal,
  });

  final RiskLevel risk;
  final bool phAbnormal;
  final bool concentrationAbnormal;
}

/// Default chip for a screening result. Never hides facilities: the user can
/// always switch to All Nearby.
FacilityFilter defaultFilterFor(ScreeningContext? context) {
  if (context == null) return FacilityFilter.allNearby;
  return switch (context.risk) {
    RiskLevel.unknown => FacilityFilter.allNearby,
    RiskLevel.high => FacilityFilter.urology,
    RiskLevel.low =>
      context.concentrationAbnormal
          ? FacilityFilter.fertility
          : context.phAbnormal
          ? FacilityFilter.urology
          : FacilityFilter.allNearby,
  };
}

/// Whether [f] belongs under the [filter] chip.
bool matches(Facility f, FacilityFilter filter) => switch (filter) {
  FacilityFilter.allNearby => true,
  FacilityFilter.urology =>
    f.specialties.contains(Specialty.urology) ||
        f.specialties.contains(Specialty.andrology),
  FacilityFilter.generalHospital => f.type == FacilityType.hospital,
  FacilityFilter.fertility =>
    f.specialties.contains(Specialty.fertility) ||
        f.specialties.contains(Specialty.andrology),
};
