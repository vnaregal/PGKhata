import 'app/flavor.dart';
import 'bootstrap.dart';
import 'firebase_options_dev.dart';

void main() => bootstrap(Flavor.dev, DefaultFirebaseOptions.currentPlatform);
