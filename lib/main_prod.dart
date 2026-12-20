import 'app/flavor.dart';
import 'bootstrap.dart';
import 'firebase_options_prod.dart';

void main() => bootstrap(Flavor.prod, DefaultFirebaseOptions.currentPlatform);
