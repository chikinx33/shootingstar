
import 'package:flutter_test/flutter_test.dart';
import 'package:shootingstar/data/aircraft_assembly.dart';

void main() {
  testWidgets('assembly parts survive hull swaps and keep mount rules', (
    t,
  ) async {
    var base = AircraftAssembly.demo();
    expect(base.parts, hasLength(9));
    for (final hull in [0, 1, 2]) {
      final candidate = base.withHull(hull);
      expect(candidate.parts, base.parts);
    }
    expect(aircraftPart('bomb').targets, {AircraftTarget.ground});
    expect(aircraftPart('cannon').targets, {AircraftTarget.air});
    for (final id in ['repair', 'capacitor', 'ward']) {
      expect(aircraftPart(id).attacks, isFalse);
    }
    expect(() => base.equip(AircraftMount.main, 'bomb'), throwsArgumentError);
    expect(
      () => base.equip(AircraftMount.supportRight, 'repair'),
      throwsArgumentError,
    );
  });
}
