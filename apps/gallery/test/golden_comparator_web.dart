import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

// Stands in for golden_comparator.dart, which needs dart:io, so that the
// golden tests compile for Chrome. They don't run there.

/// Never called: the golden tests run on the VM only.
GoldenFileComparator tolerantComparator(GoldenFileComparator current) =>
    throw UnsupportedError('Goldens are compared on the VM only');

/// Never called: the golden tests run on the VM only.
Future<String?> difference(Uint8List actual, Uint8List expected) =>
    throw UnsupportedError('Goldens are compared on the VM only');
