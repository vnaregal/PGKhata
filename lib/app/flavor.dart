enum Flavor {
  dev,
  prod;

  bool get isProd => this == Flavor.prod;
  String get label => isProd ? '' : 'DEV';
}
