class Constants {
  static const Duration showLastStateMessageDuration = Duration(seconds: 5); // seconds

  /// How long a confirmation snack bar stays, e.g. "Cluster proteins accepted" (W7).
  /// Error snack bars stay until they are closed
  static const Duration snackBarDuration = Duration(seconds: 10);

  static const int maxDoublePrecision = 3; // max 2 digits after comma

  static const int discreteColumnThreshold = 10; // handle columns with more than 10 discrete values as numerical

  static const int discreteSelectionThreshold = 5;

  static const int dropdownSearchThreshold = 10; // dropdowns with more entries get a search field

  static const String localHostServerURL = 'http://localhost:9540';

  static const String officialServerURL = 'https://biocentral.rostlab.org';

  static const Duration autoSaveDebounceTime = Duration(seconds: 2);
}
