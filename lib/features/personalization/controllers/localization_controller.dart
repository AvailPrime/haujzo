import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import '../../../data/services/exchange_rate_service.dart';

class LocalizationController extends GetxController {
  static LocalizationController get instance => Get.isRegistered<LocalizationController>()
      ? Get.find<LocalizationController>()
      : Get.put(LocalizationController(), permanent: true);

  static const String defaultCurrencyCode = 'GHS';
  // Use universal 'GH¢' (U+00A2) which reliably renders across 100% of Android / iOS devices
  static const String defaultCurrencySymbol = 'GH¢';
  static const String _kSelectedCurrencyKey = 'selectedCurrency';
  static const String _kSelectedCurrencySymbolKey = 'selectedCurrencySymbol';
  static const String _kHasUserSelectedCurrencyKey = 'hasUserSelectedCurrency';

  final _storage = GetStorage();
  final _exchangeRateService = ExchangeRateService();

  // Selected Currency & Symbol State (Defaults to Ghanaian Cedi before user changes it)
  final RxString selectedCurrency = defaultCurrencyCode.obs;
  final RxString selectedCurrencySymbol = defaultCurrencySymbol.obs;
  final RxDouble currentExchangeRate = 15.5.obs;
  final RxBool isLoadingRates = false.obs;

  // Comprehensive Global & African Supported Currency List (110 ISO 4217 Currencies)
  final List<Map<String, String>> supportedCurrenciesList = const [
    // Featured / Primary Logistics Corridors
    {'name': 'GHS', 'symbol': 'GH¢', 'label': 'Ghanaian Cedi (GHS)'},
    {'name': 'USD', 'symbol': '\$', 'label': 'United States Dollar (USD)'},
    {'name': 'NGN', 'symbol': '₦', 'label': 'Nigerian Naira (NGN)'},
    {'name': 'EUR', 'symbol': '€', 'label': 'Eurozone Euro (EUR)'},
    {'name': 'GBP', 'symbol': '£', 'label': 'British Pound Sterling (GBP)'},
    {'name': 'KES', 'symbol': 'KSh', 'label': 'Kenyan Shilling (KES)'},
    {'name': 'ZAR', 'symbol': 'R', 'label': 'South African Rand (ZAR)'},
    {'name': 'CAD', 'symbol': 'CA\$', 'label': 'Canadian Dollar (CAD)'},

    // Africa
    {'name': 'XOF', 'symbol': 'CFA', 'label': 'West African CFA Franc (XOF)'},
    {'name': 'XAF', 'symbol': 'FCFA', 'label': 'Central African CFA Franc (XAF)'},
    {'name': 'EGP', 'symbol': 'E£', 'label': 'Egyptian Pound (EGP)'},
    {'name': 'MAD', 'symbol': 'MAD', 'label': 'Moroccan Dirham (MAD)'},
    {'name': 'TZS', 'symbol': 'TSh', 'label': 'Tanzanian Shilling (TZS)'},
    {'name': 'UGX', 'symbol': 'USh', 'label': 'Ugandan Shilling (UGX)'},
    {'name': 'RWF', 'symbol': 'FRw', 'label': 'Rwandan Franc (RWF)'},
    {'name': 'ETB', 'symbol': 'Br', 'label': 'Ethiopian Birr (ETB)'},
    {'name': 'ZMW', 'symbol': 'ZK', 'label': 'Zambian Kwacha (ZMW)'},
    {'name': 'BWP', 'symbol': 'P', 'label': 'Botswana Pula (BWP)'},
    {'name': 'NAD', 'symbol': 'N\$', 'label': 'Namibian Dollar (NAD)'},
    {'name': 'MZN', 'symbol': 'MT', 'label': 'Mozambican Metical (MZN)'},
    {'name': 'AOA', 'symbol': 'Kz', 'label': 'Angolan Kwanza (AOA)'},
    {'name': 'DZD', 'symbol': 'DA', 'label': 'Algerian Dinar (DZD)'},
    {'name': 'TND', 'symbol': 'DT', 'label': 'Tunisian Dinar (TND)'},
    {'name': 'LYD', 'symbol': 'LD', 'label': 'Libyan Dinar (LYD)'},
    {'name': 'MUR', 'symbol': 'Rs', 'label': 'Mauritian Rupee (MUR)'},
    {'name': 'SCR', 'symbol': 'SR', 'label': 'Seychellois Rupee (SCR)'},
    {'name': 'MWK', 'symbol': 'MK', 'label': 'Malawian Kwacha (MWK)'},
    {'name': 'GMD', 'symbol': 'D', 'label': 'Gambian Dalasi (GMD)'},
    {'name': 'SLE', 'symbol': 'Le', 'label': 'Sierra Leonean Leone (SLE)'},
    {'name': 'LRD', 'symbol': 'L\$', 'label': 'Liberian Dollar (LRD)'},
    {'name': 'GNF', 'symbol': 'FG', 'label': 'Guinean Franc (GNF)'},
    {'name': 'CVE', 'symbol': 'Esc', 'label': 'Cape Verdean Escudo (CVE)'},
    {'name': 'CDF', 'symbol': 'FC', 'label': 'Congolese Franc (CDF)'},
    {'name': 'BIF', 'symbol': 'FBu', 'label': 'Burundian Franc (BIF)'},
    {'name': 'DJF', 'symbol': 'Fdj', 'label': 'Djiboutian Franc (DJF)'},
    {'name': 'KMF', 'symbol': 'CF', 'label': 'Comorian Franc (KMF)'},
    {'name': 'MGA', 'symbol': 'Ar', 'label': 'Malagasy Ariary (MGA)'},
    {'name': 'MRU', 'symbol': 'UM', 'label': 'Mauritanian Ouguiya (MRU)'},
    {'name': 'LSL', 'symbol': 'L', 'label': 'Lesotho Loti (LSL)'},
    {'name': 'SZL', 'symbol': 'E', 'label': 'Swazi Lilangeni (SZL)'},
    {'name': 'SDG', 'symbol': 'SDG', 'label': 'Sudanese Pound (SDG)'},
    {'name': 'SOS', 'symbol': 'Sh', 'label': 'Somali Shilling (SOS)'},
    {'name': 'STN', 'symbol': 'Db', 'label': 'Sao Tome & Principe Dobra (STN)'},

    // Middle East
    {'name': 'AED', 'symbol': 'AED', 'label': 'UAE Dirham (AED)'},
    {'name': 'SAR', 'symbol': 'SAR', 'label': 'Saudi Riyal (SAR)'},
    {'name': 'QAR', 'symbol': 'QR', 'label': 'Qatari Riyal (QAR)'},
    {'name': 'KWD', 'symbol': 'KD', 'label': 'Kuwaiti Dinar (KWD)'},
    {'name': 'BHD', 'symbol': 'BD', 'label': 'Bahraini Dinar (BHD)'},
    {'name': 'OMR', 'symbol': 'OMR', 'label': 'Omani Rial (OMR)'},
    {'name': 'JOD', 'symbol': 'JD', 'label': 'Jordanian Dinar (JOD)'},
    {'name': 'ILS', 'symbol': '₪', 'label': 'Israeli New Shekel (ILS)'},
    {'name': 'TRY', 'symbol': '₺', 'label': 'Turkish Lira (TRY)'},
    {'name': 'IQD', 'symbol': 'IQD', 'label': 'Iraqi Dinar (IQD)'},
    {'name': 'LBP', 'symbol': 'L£', 'label': 'Lebanese Pound (LBP)'},

    // Europe
    {'name': 'CHF', 'symbol': 'CHF', 'label': 'Swiss Franc (CHF)'},
    {'name': 'SEK', 'symbol': 'kr', 'label': 'Swedish Krona (SEK)'},
    {'name': 'NOK', 'symbol': 'kr', 'label': 'Norwegian Krone (NOK)'},
    {'name': 'DKK', 'symbol': 'kr', 'label': 'Danish Krone (DKK)'},
    {'name': 'PLN', 'symbol': 'zl', 'label': 'Polish Zloty (PLN)'},
    {'name': 'CZK', 'symbol': 'Kc', 'label': 'Czech Koruna (CZK)'},
    {'name': 'HUF', 'symbol': 'Ft', 'label': 'Hungarian Forint (HUF)'},
    {'name': 'RON', 'symbol': 'lei', 'label': 'Romanian Leu (RON)'},
    {'name': 'BGN', 'symbol': 'lv', 'label': 'Bulgarian Lev (BGN)'},
    {'name': 'RSD', 'symbol': 'RSD', 'label': 'Serbian Dinar (RSD)'},
    {'name': 'UAH', 'symbol': 'UAH', 'label': 'Ukrainian Hryvnia (UAH)'},
    {'name': 'ISK', 'symbol': 'kr', 'label': 'Icelandic Krona (ISK)'},
    {'name': 'ALL', 'symbol': 'L', 'label': 'Albanian Lek (ALL)'},
    {'name': 'BAM', 'symbol': 'KM', 'label': 'Bosnia-Herzegovina Mark (BAM)'},
    {'name': 'MKD', 'symbol': 'den', 'label': 'Macedonian Denar (MKD)'},
    {'name': 'MDL', 'symbol': 'MDL', 'label': 'Moldovan Leu (MDL)'},
    {'name': 'GEL', 'symbol': 'GEL', 'label': 'Georgian Lari (GEL)'},

    // Asia & Oceania
    {'name': 'CNY', 'symbol': '¥', 'label': 'Chinese Yuan Renminbi (CNY)'},
    {'name': 'JPY', 'symbol': '¥', 'label': 'Japanese Yen (JPY)'},
    {'name': 'INR', 'symbol': '₹', 'label': 'Indian Rupee (INR)'},
    {'name': 'AUD', 'symbol': 'A\$', 'label': 'Australian Dollar (AUD)'},
    {'name': 'NZD', 'symbol': 'NZ\$', 'label': 'New Zealand Dollar (NZD)'},
    {'name': 'SGD', 'symbol': 'S\$', 'label': 'Singapore Dollar (SGD)'},
    {'name': 'HKD', 'symbol': 'HK\$', 'label': 'Hong Kong Dollar (HKD)'},
    {'name': 'KRW', 'symbol': '₩', 'label': 'South Korean Won (KRW)'},
    {'name': 'TWD', 'symbol': 'NT\$', 'label': 'New Taiwan Dollar (TWD)'},
    {'name': 'MYR', 'symbol': 'RM', 'label': 'Malaysian Ringgit (MYR)'},
    {'name': 'THB', 'symbol': '฿', 'label': 'Thai Baht (THB)'},
    {'name': 'IDR', 'symbol': 'Rp', 'label': 'Indonesian Rupiah (IDR)'},
    {'name': 'PHP', 'symbol': '₱', 'label': 'Philippine Peso (PHP)'},
    {'name': 'VND', 'symbol': '₫', 'label': 'Vietnamese Dong (VND)'},
    {'name': 'PKR', 'symbol': 'Rs', 'label': 'Pakistani Rupee (PKR)'},
    {'name': 'BDT', 'symbol': 'Tk', 'label': 'Bangladeshi Taka (BDT)'},
    {'name': 'LKR', 'symbol': 'Rs', 'label': 'Sri Lankan Rupee (LKR)'},
    {'name': 'NPR', 'symbol': 'Rs', 'label': 'Nepalese Rupee (NPR)'},
    {'name': 'KHR', 'symbol': 'KHR', 'label': 'Cambodian Riel (KHR)'},
    {'name': 'MMK', 'symbol': 'K', 'label': 'Myanmar Kyat (MMK)'},
    {'name': 'KZT', 'symbol': 'KZT', 'label': 'Kazakhstani Tenge (KZT)'},
    {'name': 'UZS', 'symbol': 'UZS', 'label': 'Uzbekistani Som (UZS)'},
    {'name': 'AZN', 'symbol': 'AZN', 'label': 'Azerbaijani Manat (AZN)'},
    {'name': 'AMD', 'symbol': 'AMD', 'label': 'Armenian Dram (AMD)'},
    {'name': 'BND', 'symbol': 'B\$', 'label': 'Brunei Dollar (BND)'},
    {'name': 'FJD', 'symbol': 'FJ\$', 'label': 'Fijian Dollar (FJD)'},
    {'name': 'PGK', 'symbol': 'K', 'label': 'Papua New Guinean Kina (PGK)'},

    // Americas & Caribbean
    {'name': 'MXN', 'symbol': 'MX\$', 'label': 'Mexican Peso (MXN)'},
    {'name': 'BRL', 'symbol': 'R\$', 'label': 'Brazilian Real (BRL)'},
    {'name': 'ARS', 'symbol': 'AR\$', 'label': 'Argentine Peso (ARS)'},
    {'name': 'CLP', 'symbol': 'CL\$', 'label': 'Chilean Peso (CLP)'},
    {'name': 'COP', 'symbol': 'CO\$', 'label': 'Colombian Peso (COP)'},
    {'name': 'PEN', 'symbol': 'S/', 'label': 'Peruvian Sol (PEN)'},
    {'name': 'UYU', 'symbol': '\$U', 'label': 'Uruguayan Peso (UYU)'},
    {'name': 'PYG', 'symbol': 'Gs', 'label': 'Paraguayan Guarani (PYG)'},
    {'name': 'BOB', 'symbol': 'Bs', 'label': 'Bolivian Boliviano (BOB)'},
    {'name': 'CRC', 'symbol': 'CRC', 'label': 'Costa Rican Colon (CRC)'},
    {'name': 'DOP', 'symbol': 'RD\$', 'label': 'Dominican Peso (DOP)'},
    {'name': 'GTQ', 'symbol': 'Q', 'label': 'Guatemalan Quetzal (GTQ)'},
    {'name': 'HNL', 'symbol': 'L', 'label': 'Honduran Lempira (HNL)'},
    {'name': 'NIO', 'symbol': 'C\$', 'label': 'Nicaraguan Cordoba (NIO)'},
    {'name': 'PAB', 'symbol': 'B/.', 'label': 'Panamanian Balboa (PAB)'},
    {'name': 'JMD', 'symbol': 'J\$', 'label': 'Jamaican Dollar (JMD)'},
    {'name': 'TTD', 'symbol': 'TT\$', 'label': 'Trinidad & Tobago Dollar (TTD)'},
    {'name': 'BBD', 'symbol': 'Bds\$', 'label': 'Barbadian Dollar (BBD)'},
    {'name': 'BSD', 'symbol': 'B\$', 'label': 'Bahamian Dollar (BSD)'},
    {'name': 'XCD', 'symbol': 'EC\$', 'label': 'East Caribbean Dollar (XCD)'},
  ];

  late final Map<String, Map<String, String>> _supportedCurrenciesMap = {
    for (final item in supportedCurrenciesList) item['name']!: item,
  };

  Map<String, Map<String, String>> get supportedCurrencies => _supportedCurrenciesMap;

  String get selectedCurrencyLabel =>
      supportedCurrencies[selectedCurrency.value]?['label'] ?? 'Ghanaian Cedi (GHS)';

  // Fallback Offline Rates relative to 1 USD (overridden automatically by live API rates)
  final Map<String, double> _fallbackRates = const {
    'USD': 1.0,
    'GHS': 15.5,
    'NGN': 1550.0,
    'EUR': 0.92,
    'GBP': 0.79,
    'KES': 129.0,
    'ZAR': 18.5,
    'CAD': 1.38,
    'XOF': 605.0,
    'XAF': 605.0,
    'EGP': 49.0,
    'MAD': 10.0,
    'TZS': 2650.0,
    'UGX': 3700.0,
    'RWF': 1350.0,
    'ETB': 120.0,
    'ZMW': 27.0,
    'BWP': 13.6,
    'NAD': 18.5,
    'MZN': 63.9,
    'AOA': 910.0,
    'DZD': 134.0,
    'TND': 3.12,
    'LYD': 4.85,
    'MUR': 46.5,
    'SCR': 14.0,
    'MWK': 1735.0,
    'GMD': 70.0,
    'SLE': 22.6,
    'LRD': 195.0,
    'GNF': 8600.0,
    'CVE': 102.0,
    'CDF': 2850.0,
    'BIF': 2900.0,
    'DJF': 177.7,
    'KMF': 455.0,
    'MGA': 4600.0,
    'MRU': 39.7,
    'LSL': 18.5,
    'SZL': 18.5,
    'SDG': 601.0,
    'SOS': 571.0,
    'STN': 22.7,
    'AED': 3.67,
    'SAR': 3.75,
    'QAR': 3.64,
    'KWD': 0.31,
    'BHD': 0.38,
    'OMR': 0.385,
    'JOD': 0.71,
    'ILS': 3.70,
    'TRY': 34.5,
    'IQD': 1310.0,
    'LBP': 89500.0,
    'CHF': 0.88,
    'SEK': 10.7,
    'NOK': 11.0,
    'DKK': 6.90,
    'PLN': 4.02,
    'CZK': 23.5,
    'HUF': 375.0,
    'RON': 4.60,
    'BGN': 1.80,
    'RSD': 108.0,
    'UAH': 41.2,
    'ISK': 138.0,
    'ALL': 92.0,
    'BAM': 1.80,
    'MKD': 56.8,
    'MDL': 17.8,
    'GEL': 2.72,
    'CNY': 7.22,
    'JPY': 152.0,
    'INR': 84.2,
    'AUD': 1.52,
    'NZD': 1.66,
    'SGD': 1.33,
    'HKD': 7.78,
    'KRW': 1380.0,
    'TWD': 32.2,
    'MYR': 4.40,
    'THB': 34.0,
    'IDR': 15700.0,
    'PHP': 58.2,
    'VND': 25300.0,
    'PKR': 278.0,
    'BDT': 119.5,
    'LKR': 293.0,
    'NPR': 134.5,
    'KHR': 4060.0,
    'MMK': 2100.0,
    'KZT': 488.0,
    'UZS': 12800.0,
    'AZN': 1.70,
    'AMD': 388.0,
    'BND': 1.33,
    'FJD': 2.25,
    'PGK': 3.95,
    'MXN': 19.8,
    'BRL': 5.75,
    'ARS': 990.0,
    'CLP': 950.0,
    'COP': 4350.0,
    'PEN': 3.76,
    'UYU': 41.8,
    'PYG': 7800.0,
    'BOB': 6.91,
    'CRC': 515.0,
    'DOP': 60.2,
    'GTQ': 7.73,
    'HNL': 25.1,
    'NIO': 36.8,
    'PAB': 1.0,
    'JMD': 158.0,
    'TTD': 6.78,
    'BBD': 2.0,
    'BSD': 1.0,
    'XCD': 2.70,
  };

  @override
  void onInit() {
    super.onInit();
    _loadStoredCurrency();
    refreshRates();
  }

  void _loadStoredCurrency() {
    final hasUserSelected = _storage.read<bool>(_kHasUserSelectedCurrencyKey) == true;
    final storedCode = _storage.read<String>(_kSelectedCurrencyKey);

    // Always default to Ghanaian Cedi (GHS) unless the user has explicitly selected a currency
    final String resolvedCode = (hasUserSelected &&
            storedCode != null &&
            supportedCurrencies.containsKey(storedCode))
        ? storedCode
        : defaultCurrencyCode;

    var sym = supportedCurrencies[resolvedCode]?['symbol'] ?? defaultCurrencySymbol;
    // Migrate old Unicode U+20B5 which causes tofu box 'GH▯' on many Android monospace fonts
    if (sym == 'GH₵') sym = defaultCurrencySymbol;

    selectedCurrency.value = resolvedCode;
    selectedCurrencySymbol.value = sym;
    currentExchangeRate.value = getEffectiveRate(resolvedCode);
  }

  /// Resolve effective rate for currency code
  double getEffectiveRate(String currency) {
    if (currency == 'USD') return 1.0;

    final cached = _storage.read<Map<String, dynamic>>('cachedRates');
    if (cached != null && cached.containsKey(currency)) {
      final rate = (cached[currency] as num?)?.toDouble() ?? 0.0;
      if (rate > 0) return rate;
    }

    if (_fallbackRates.containsKey(currency)) {
      return _fallbackRates[currency]!;
    }

    return 15.5;
  }

  /// Refresh Live Exchange Rates from API using API Key
  Future<void> refreshRates() async {
    try {
      isLoadingRates.value = true;
      final rates = await _exchangeRateService.getLatestRates(baseCurrency: 'USD');
      if (rates != null && rates.isNotEmpty) {
        await _storage.write('cachedRates', rates);
        final newRate = rates[selectedCurrency.value] ?? getEffectiveRate(selectedCurrency.value);
        currentExchangeRate.value = newRate;
      }
    } catch (_) {
    } finally {
      isLoadingRates.value = false;
    }
  }

  /// Update Active Currency (persists explicit user selection)
  Future<void> updateCurrency(String currencyCode, [String? symbol]) async {
    final validCode =
        supportedCurrencies.containsKey(currencyCode) ? currencyCode : defaultCurrencyCode;
    var sym = symbol ?? (supportedCurrencies[validCode]?['symbol'] ?? defaultCurrencySymbol);
    if (sym == 'GH₵') sym = defaultCurrencySymbol;

    selectedCurrency.value = validCode;
    selectedCurrencySymbol.value = sym;
    currentExchangeRate.value = getEffectiveRate(validCode);

    await _storage.write(_kSelectedCurrencyKey, validCode);
    await _storage.write(_kSelectedCurrencySymbolKey, sym);
    await _storage.write(_kHasUserSelectedCurrencyKey, true);
  }

  /// Helper to change currency by code
  void changeCurrency(String currencyCode) {
    final option = supportedCurrencies[currencyCode];
    final sym = option?['symbol'] ?? defaultCurrencySymbol;
    updateCurrency(currencyCode, sym);
  }

  /// Convert amount from active local currency back to base USD (for saving to Firebase)
  double convertToUSD(double localAmount) {
    final rate = getEffectiveRate(selectedCurrency.value);
    if (rate <= 0) return localAmount;
    return localAmount / rate;
  }

  /// Convert base USD amount from Firebase specifically to active local currency
  double getConvertedPrice(double usdAmount) {
    if (selectedCurrency.value == 'USD') return usdAmount;
    final rate = currentExchangeRate.value > 0
        ? currentExchangeRate.value
        : getEffectiveRate(selectedCurrency.value);
    return usdAmount * rate;
  }

  /// Format base USD amount into active local currency text with symbol and thousands grouping
  String getFormattedPrice(double usdAmount) {
    final converted = getConvertedPrice(usdAmount);
    final formatter = NumberFormat('#,##0.00', 'en_US');
    return '${selectedCurrencySymbol.value} ${formatter.format(converted)}';
  }

  /// Format base USD amount into a specific currency code (defaults to GHS)
  String formatPriceForCurrency(double usdAmount, String currencyCode) {
    final code = supportedCurrencies.containsKey(currencyCode)
        ? currencyCode
        : defaultCurrencyCode;
    final rate = code == selectedCurrency.value && currentExchangeRate.value > 0
        ? currentExchangeRate.value
        : getEffectiveRate(code);
    final converted = code == 'USD' ? usdAmount : usdAmount * rate;
    final formatter = NumberFormat('#,##0.00', 'en_US');
    return '$code ${formatter.format(converted)}';
  }
}
