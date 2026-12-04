class BusinessProfile {
  const BusinessProfile({
    required this.id,
    required this.shopName,
    required this.ownerName,
    required this.phone,
    this.address,
    this.gstin,
    this.upiId,
    this.logoPath,
    this.invoiceFooter,
    this.invoiceTerms,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String shopName;
  final String ownerName;
  final String phone;
  final String? address;
  final String? gstin;
  final String? upiId;
  final String? logoPath;
  final String? invoiceFooter;
  final String? invoiceTerms;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory BusinessProfile.fromServer(Map<String, dynamic> json) =>
      BusinessProfile(
        id: json['id'] as String,
        shopName: json['shopName'] as String,
        ownerName: json['ownerName'] as String,
        phone: json['phone'] as String,
        address: json['address'] as String?,
        gstin: json['gstin'] as String?,
        upiId: json['upiId'] as String?,
        logoPath: json['logoPath'] as String?,
        invoiceFooter: json['invoiceFooter'] as String?,
        invoiceTerms: json['invoiceTerms'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  Map<String, dynamic> toServerInput() => {
    'shopName': shopName,
    'ownerName': ownerName,
    'phone': phone,
    'address': address,
    'gstin': gstin,
    'upiId': upiId,
    'invoiceFooter': invoiceFooter,
    'invoiceTerms': invoiceTerms,
  };

  Map<String, dynamic> toExportJson() => {
    'shopName': shopName,
    'ownerName': ownerName,
    'phone': phone,
    'address': address,
    'gstin': gstin,
    'upiId': upiId,
    'invoiceFooter': invoiceFooter,
    'invoiceTerms': invoiceTerms,
  };
}
