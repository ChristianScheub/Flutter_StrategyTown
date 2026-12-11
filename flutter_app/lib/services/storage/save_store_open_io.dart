import 'save_store.dart';

Future<SaveStore> openSaveStore() async => const PrefsSaveStore();
