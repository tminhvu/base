// lib/domain/record_id.dart

import 'package:uuid/uuid.dart';

/// A new id for something the user made: unlike any other, on this phone or on
/// another one. The app makes it, so a request sent again is known as the same
/// one: keep it for the retry.
String newRecordId() => const Uuid().v4();
