import '../../data/services/maps/google_maps_config_service.dart';

/// Lists of constants used in APIs
class APIConstants {
  static const String availsecretAPIKey = "cwt_live_b2da6ds3df3e785v8ddc59198f7615ba";

  /// Dynamically loaded from Firestore (`app_settings/google_map_api`, field `key`)
  /// via [GoogleMapsConfigService] — never hardcoded in source code.
  static String get googleMapsAPIKey => GoogleMapsConfigService.instance.apiKey;

  static const String exchangeRateAPIKey = "a0924fba368cc2e80dc4d25f";
  
  // Pricing Constants
  static const double baseFare = 50.0;
  static const double ratePerKm = 5.0;
  static const double ratePerKg = 0.5;
  
  // Truck Type Specific Multipliers (Optional)
  static const double miniTruckMultiplier = 1.0;
  static const double boxTruckMultiplier = 1.5;
  static const double flatbedMultiplier = 2.0;
  static const double trailerMultiplier = 3.0;
}
