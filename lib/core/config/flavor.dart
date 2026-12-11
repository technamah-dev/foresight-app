/// Build flavour. `name` equals the native flavour passed with `--flavor`.
enum Flavor {
  dev,
  staging,
  prod;

  bool get isProd => this == Flavor.prod;
}
