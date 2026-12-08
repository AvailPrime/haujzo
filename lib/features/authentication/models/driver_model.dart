import 'package:cloud_firestore/cloud_firestore.dart';

class DriverModel {
  final String id;
  String firstName;
  String lastName;
  String email;
  String phoneNumber;
  String profilePicture;
  String vehicleType; // motor, car, van, truck, container, flatbed, tipper
  String vehicleModel;
  String licensePlate;
  String status; // online, offline, busy
  GeoPoint? currentLocation;
  double? heading;
  double rating;
  int completedTrips;
  String companyId;
  String companyName;
  String truckId;
  String accountType;

  DriverModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phoneNumber,
    this.profilePicture = '',
    this.vehicleType = 'truck',
    this.vehicleModel = '',
    this.licensePlate = '',
    this.status = 'offline',
    this.currentLocation,
    this.heading,
    this.rating = 5.0,
    this.completedTrips = 0,
    this.companyId = '',
    this.companyName = '',
    this.truckId = '',
    this.accountType = 'individual',
  });

  String get fullName => '$firstName $lastName'.trim();

  static DriverModel empty() => DriverModel(
    id: '',
    firstName: '',
    lastName: '',
    email: '',
    phoneNumber: '',
  );

  Map<String, dynamic> toJson() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'phoneNumber': phoneNumber,
      'profilePicture': profilePicture,
      'vehicleType': vehicleType,
      'vehicleModel': vehicleModel,
      'licensePlate': licensePlate,
      'status': status,
      'currentLocation': currentLocation,
      if (heading != null) 'heading': heading,
      'rating': rating,
      'completedTrips': completedTrips,
      'role': 'driver',
    };
  }

  static GeoPoint? _parseValidGeoPoint(dynamic raw) {
    if (raw is GeoPoint) {
      if (raw.latitude == 0.0 && raw.longitude == 0.0) return null;
      return raw;
    }
    if (raw is Map) {
      final lat = (raw['lat'] ?? raw['latitude']) as num?;
      final lng = (raw['lng'] ?? raw['longitude']) as num?;
      if (lat != null && lng != null) {
        final dLat = lat.toDouble();
        final dLng = lng.toDouble();
        if (dLat == 0.0 && dLng == 0.0) return null;
        return GeoPoint(dLat, dLng);
      }
    }
    return null;
  }

  factory DriverModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> document) {
    if (document.data() != null) {
      final data = document.data()!;
      String first = (data['firstName'] ?? '').toString().trim();
      String last = (data['lastName'] ?? '').toString().trim();
      if (first.isEmpty && last.isEmpty) {
        final fallbackName = (data['driverName'] ?? data['truckName'] ?? data['companyName'] ?? '').toString().trim();
        if (fallbackName.isNotEmpty) {
          final parts = fallbackName.split(' ');
          first = parts.first;
          last = parts.length > 1 ? parts.sublist(1).join(' ') : '';
        }
      }
      final rawStatus = (data['status'] ?? 'offline').toString().toLowerCase().trim();
      final effectiveStatus = (data['isOnline'] == false) ? 'offline' : rawStatus;
      final rawHeading = data['heading'] ?? data['bearing'];
      final parsedHeading = rawHeading is num ? rawHeading.toDouble() : null;

      return DriverModel(
        id: document.id,
        firstName: first,
        lastName: last,
        email: (data['email'] ?? '').toString(),
        phoneNumber: (data['phoneNumber'] ?? '').toString(),
        profilePicture: (data['profilePicture'] ?? '').toString(),
        vehicleType: (data['vehicleType'] ?? 'truck').toString(),
        vehicleModel: (data['vehicleModel'] ?? data['truckName'] ?? '').toString(),
        licensePlate: (data['licensePlate'] ?? '').toString(),
        status: effectiveStatus,
        currentLocation: _parseValidGeoPoint(data['currentLocation']),
        heading: parsedHeading,
        rating: (data['rating'] ?? 5.0).toDouble(),
        completedTrips: (data['completedTrips'] ?? 0).toInt(),
        companyId: (data['companyId'] ?? '').toString(),
        companyName: (data['companyName'] ?? '').toString(),
        truckId: (data['truckId'] ?? '').toString(),
        accountType: (data['accountType'] ?? 'individual').toString(),
      );
    } else {
      return DriverModel.empty();
    }
  }
}
